@echo off
REM # health_db.cmd
REM ## Overview
REM Declarative database content and connectivity health verifier for LibScript manifests on Windows. Validates PostgreSQL, DuckDB, SQLite, and Valkey/Redis connectivity, table counts, required tables, row counts, and custom health commands.
REM ## Usage
REM Run `health_db.cmd <libscript.json>` to verify declared databases are reachable and populated.

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        echo [STOP] processing "!THIS_FILE!" >&2
        exit /b 0
    )
)
set "STACK=%STACK%:!THIS_FILE!:"

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

if not defined LIBSCRIPT_ROOT_DIR (
    set "d=!SCRIPT_DIR!"
    call :find_root
)
goto :root_found

REM ## find_root
REM Ascends the directory tree looking for ROOT or libscript.cmd.
:find_root
if exist "!d!\libscript.cmd" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
if exist "!d!\ROOT" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
if "!DATA_DISK_MOUNT!"=="" set "DATA_DISK_MOUNT="
if "!DATA_MOUNT_DIR!"=="" set "DATA_MOUNT_DIR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1

set "JSON_FILE=libscript.json"
set "REMEDIATE_DB=0"
for %%A in (%*) do (
    if /i "%%~A"=="--remediate" (
        set "REMEDIATE_DB=1"
    ) else if not "%%~A"=="" (
        set "_ha=%%~A"
        if defined _ha (
            if not "!_ha:~0,1!"=="-" set "JSON_FILE=%%~A"
        )
    )
)
if not exist "!JSON_FILE!" exit /b 0

where jq >nul 2>nul
if errorlevel 1 exit /b 0

for %%P in ("!JSON_FILE!") do set "MANIFEST_DIR=%%~dpP"
if defined MANIFEST_DIR (
    if "!MANIFEST_DIR:~-1!"=="\" set "MANIFEST_DIR=!MANIFEST_DIR:~0,-1!"
)

if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" --hydrate "!JSON_FILE!"
)

if exist "!MANIFEST_DIR!\.env" (
    for /f "usebackq tokens=1* delims==" %%A in ("!MANIFEST_DIR!\.env") do (
        set "_env_k=%%A"
        if defined _env_k if not "!_env_k:~0,1!"=="#" (
            REM wincheck disable=CMD2013
            set "%%A=%%B"
        )
    )
)

if exist "!MANIFEST_DIR!\.env.libscript" (
    for /f "usebackq tokens=1* delims==" %%A in ("!MANIFEST_DIR!\.env.libscript") do (
        set "_env_k=%%A"
        if defined _env_k if not "!_env_k:~0,1!"=="#" (
            REM wincheck disable=CMD2013
            set "%%A=%%B"
        )
    )
)

set "HEALTH_DB_FAILED=0"
set "_JQ_DBS_FILE=!_LS_TMP!\libscript_hdb_dbs_!RANDOM!_!RANDOM!.jq"
set "_JQ_ENG_FILE=!_LS_TMP!\libscript_hdb_eng_!RANDOM!_!RANDOM!.jq"
set "_JQ_VARS_FILE=!_LS_TMP!\libscript_hdb_vars_!RANDOM!_!RANDOM!.jq"
set "_JQ_MIN_ROWS_FILE=!_LS_TMP!\libscript_hdb_min_rows_!RANDOM!_!RANDOM!.jq"
set "_JQ_MIN_TABLES_FILE=!_LS_TMP!\libscript_hdb_min_tables_!RANDOM!_!RANDOM!.jq"
call :_write_jq_helpers "!_JQ_DBS_FILE!" "!_JQ_ENG_FILE!" "!_JQ_VARS_FILE!" "!_JQ_MIN_ROWS_FILE!" "!_JQ_MIN_TABLES_FILE!"

for /f "usebackq delims=" %%i in (`jq -c -f "!_JQ_DBS_FILE!" "!JSON_FILE!" 2^>nul`) do (
    set "db_entry=%%i"
    call :check_db_entry
)
del /f /q "!_JQ_DBS_FILE!" "!_JQ_ENG_FILE!" "!_JQ_VARS_FILE!" "!_JQ_MIN_ROWS_FILE!" "!_JQ_MIN_TABLES_FILE!" >nul 2>&1

if "!HEALTH_DB_FAILED!"=="1" (
    if "!REMEDIATE_DB!"=="1" if not "!_HDB_REMEDIATING!"=="1" (
        echo [INFO] Database health check failed; stopping active services and attempting auto-remediation via provision_db.cmd...
        if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" (
            set "STACK="
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" stop "!JSON_FILE!" >nul 2>&1
        )
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_FORCE_SEED=1"
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_db.cmd" "!JSON_FILE!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_FORCE_SEED="
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\run_hooks.cmd" "!JSON_FILE!" "db_migrate"
        if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" (
            set "STACK="
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" start "!JSON_FILE!" >nul 2>&1
        )
        set "_HDB_REMEDIATING=1"
        set "STACK="
        call "!THIS_FILE!" "!JSON_FILE!"
        exit /b !ERRORLEVEL!
    )
    exit /b 1
)
exit /b 0

REM ## _write_jq_helpers
REM Writes temporary jq filter files for database health checks and variable expansion.
:_write_jq_helpers
> "%~1" echo ((.databases // .infrastructure.databases) ^| if type == "object" then to_entries ^| map(.value + {name: (.value.name // .value.db_name // .key)}) elif type == "array" then map(. + {name: (.name // .db_name // .id)}) else [] end)[]?
> "%~2" echo (.engine // .type // "postgres") ^| ascii_downcase
> "%~3" echo reduce range(6) as $_ ($s; gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*):-(?<d>[^{}]*)\\}"; if (.k ^| startswith("_")) and ((env[.k] // "") == "") then "${" + .k + ":-" + .d + "}" elif (env[.k] // "") == "" then .d else env[.k] end) ^| gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*)\\}"; if (.k ^| startswith("_")) and ((env[.k] // "") == "") then "${" + .k + "}" else (env[.k] // "") end))
> "%~4" echo if (.min_rows ^| type) == "number" then .min_rows elif (.min_rows ^| type) == "object" then (.min_rows[$tbl] // 1) else 1 end
> "%~5" echo if .min_tables == null then (if .require_populated == true then 1 else empty end) else .min_tables end
exit /b 0

REM ## check_db_entry
REM Validates a single database entry against connectivity, table, row, and command requirements.
:check_db_entry
set "_db_entry_failed=0"
set "engine=postgres"
set "db_name=app_db"
set "db_user=postgres"
set "db_pass="
set "pass_env="
set "db_host=127.0.0.1"
set "db_port="
set "db_index=0"
set "db_path="
set "db_read_only=0"
set "min_tables="
set "health_cmd="
set "_DB_ENT_TMP=!_LS_TMP!\libscript_hdb_ent_!RANDOM!_!RANDOM!.json"
> "!_DB_ENT_TMP!" echo.!db_entry!

for /f "usebackq delims=" %%e in (`jq -r -f "!_JQ_ENG_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "engine=%%e"
for /f "usebackq delims=" %%n in (`jq -r --arg d "app_db" ".name // .db_name // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "db_name=%%n"
for /f "usebackq delims=" %%u in (`jq -r --arg d "postgres" ".user // .username // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "db_user=%%u"
for /f "usebackq delims=" %%p in (`jq -r ".password // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "db_pass=%%p"
for /f "usebackq delims=" %%k in (`jq -r ".password_env // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "pass_env=%%k"
for /f "usebackq delims=" %%h in (`jq -r --arg d "127.0.0.1" ".host // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "db_host=%%h"
for /f "usebackq delims=" %%P in (`jq -r ".port // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "db_port=%%P"
for /f "usebackq delims=" %%x in (`jq -r ".db_index // .database // 0" "!_DB_ENT_TMP!" 2^>nul`) do set "db_index=%%x"
for /f "usebackq delims=" %%f in (`jq -r ".path // .file // .db_path // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "db_path=%%f"
for /f "usebackq delims=" %%o in (`jq -r --arg t "1" --arg f "0" "if .read_only == true or .readonly == true then $t else $f end" "!_DB_ENT_TMP!" 2^>nul`) do set "db_read_only=%%o"
for /f "usebackq delims=" %%m in (`jq -r -f "!_JQ_MIN_TABLES_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "min_tables=%%m"
for /f "usebackq delims=" %%c in (`jq -r ".health_command // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "health_cmd=%%c"

if "!db_pass!"=="" (
    if not "!pass_env!"=="" (
        call set "db_pass=%%!pass_env!%%"
    )
)
if "!db_pass!"=="" set "db_pass=postgres"
if not "!db_path!"=="" (
    set "_EV_IN=!db_path!"
    call :expand_vars
    set "db_path=!_EV_OUT!"
)
if not "!health_cmd!"=="" (
    set "_EV_IN=!health_cmd!"
    call :expand_vars
    set "health_cmd=!_EV_OUT!"
)

if /i "!engine!"=="postgres" call :check_pg
if /i "!engine!"=="postgresql" call :check_pg
if /i "!engine!"=="duckdb" call :check_duckdb
if /i "!engine!"=="sqlite" call :check_sqlite
if /i "!engine!"=="sqlite3" call :check_sqlite
if /i "!engine!"=="valkey" call :check_redis
if /i "!engine!"=="redis" call :check_redis

if not "!health_cmd!"=="" (
    pushd "!MANIFEST_DIR!"
    cmd.exe /c "!health_cmd!"
    if errorlevel 1 (
        echo [ERROR] Database health_command failed for '!db_name!': !health_cmd! >&2
        set "HEALTH_DB_FAILED=1"
    )
    popd
)
del /f /q "!_DB_ENT_TMP!" >nul 2>&1
exit /b 0

REM ## expand_vars
REM Expands ${VAR:-default} and ${VAR} references in _EV_IN into _EV_OUT using jq and env while preserving local $_vars.
:expand_vars
set "_EV_OUT=!_EV_IN!"
if "!_EV_IN!"=="" exit /b 0
for /f "usebackq delims=" %%x in (`jq -rn --arg s "!_EV_IN!" -f "!_JQ_VARS_FILE!" 2^>nul`) do set "_EV_OUT=%%x"
exit /b 0

REM ## find_manifest_duckdb_python
REM Searches manifest virtualenvs, LIBSCRIPT_HOME, and PATH for a Python interpreter with duckdb installed.
:find_manifest_duckdb_python
set "DUCKDB_PY_BIN="
for %%P in ("!MANIFEST_DIR!\.venv\Scripts\python.exe" "!MANIFEST_DIR!\.venv\bin\python") do (
    if exist "%%~fP" (
        "%%~fP" -c "import duckdb" >nul 2>&1
        if not errorlevel 1 (
            set "DUCKDB_PY_BIN=%%~fP"
            exit /b 0
        )
    )
)
for /d %%D in ("!MANIFEST_DIR!\*") do (
    if exist "%%~fD\.venv\Scripts\python.exe" (
        "%%~fD\.venv\Scripts\python.exe" -c "import duckdb" >nul 2>&1
        if not errorlevel 1 (
            set "DUCKDB_PY_BIN=%%~fD\.venv\Scripts\python.exe"
            exit /b 0
        )
    )
)
for %%P in (python python3) do (
    where %%P >nul 2>&1
    if not errorlevel 1 (
        %%P -c "import duckdb" >nul 2>&1
        if not errorlevel 1 (
            set "DUCKDB_PY_BIN=%%P"
            exit /b 0
        )
    )
)
exit /b 1

REM ## query_duckdb_scalar
REM Executes a scalar SQL query file against a DuckDB database file using the duckdb CLI with Python duckdb fallback.
:query_duckdb_scalar
set "_qds_path=%~1"
set "_qds_sql_file=%~2"
set "_qds_mode=%~3"
if "!_qds_mode!"=="" set "_qds_mode=scalar"
set "QDS_OUT="
where duckdb >nul 2>nul
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\databases\duckdb\env.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\_lib\databases\duckdb\env.cmd"
    )
)
where duckdb >nul 2>nul
if not errorlevel 1 (
    if /i "!_qds_mode!"=="len" (
        set /a _qds_len=0
        for /f "usebackq delims=" %%L in (`duckdb "!_qds_path!" -readonly -csv -noheader -f "!_qds_sql_file!" 2^>nul`) do set /a _qds_len+=1
        set "QDS_OUT=!_qds_len!"
    ) else (
        for /f "usebackq delims=" %%L in (`duckdb "!_qds_path!" -readonly -csv -noheader -f "!_qds_sql_file!" 2^>nul`) do if "!QDS_OUT!"=="" set "QDS_OUT=%%L"
    )
)
if "!QDS_OUT!"=="" set "QDS_OUT=0"
if "!QDS_OUT!"=="0" if exist "!_qds_path!" (
    call :find_manifest_duckdb_python
    if not errorlevel 1 if not "!DUCKDB_PY_BIN!"=="" (
        set "_DUCK_PY_TMP=!_LS_TMP!\libscript_duck_py_!RANDOM!_!RANDOM!.py"
        call :_write_duckdb_py "!_DUCK_PY_TMP!"
        for /f "usebackq delims=" %%R in (`"!DUCKDB_PY_BIN!" "!_DUCK_PY_TMP!" "!_qds_path!" "!_qds_sql_file!" "!_qds_mode!" 2^>nul`) do set "QDS_OUT=%%R"
        del /f /q "!_DUCK_PY_TMP!" >nul 2>&1
    )
)
if "!QDS_OUT!"=="" set "QDS_OUT=0"
exit /b 0

REM ## _write_duckdb_py
REM Writes the Python fallback helper for executing a DuckDB SQL file in read-only mode.
:_write_duckdb_py
> "%~1" echo import sys, duckdb
>> "%~1" echo with open(sys.argv[2], encoding="utf-8") as fh:
>> "%~1" echo     sql = fh.read()
>> "%~1" echo con = duckdb.connect(sys.argv[1], read_only=True)
>> "%~1" echo rows = con.execute(sql).fetchall()
>> "%~1" echo con.close()
>> "%~1" echo print(len(rows) if sys.argv[3] == "len" else (rows[0][0] if rows and rows[0] else 0))
exit /b 0

REM ## check_pg
REM Validates PostgreSQL database connectivity, minimum tables, and required table row counts.
:check_pg
if "!db_port!"=="" set "db_port=5432"
where psql >nul 2>nul
if errorlevel 1 exit /b 0
REM wincheck disable=CMD2013
set "PGPASSWORD=!db_pass!"
psql -h "!db_host!" -p "!db_port!" -U "!db_user!" -d "!db_name!" -tc "SELECT 1;" >nul 2>&1
if errorlevel 1 (
    echo [ERROR] PostgreSQL health check failed: cannot connect to '!db_name!' on !db_host!:!db_port! >&2
    set "_db_entry_failed=1"
    set "HEALTH_DB_FAILED=1"
    REM wincheck disable=CMD2013
    set "PGPASSWORD="
    exit /b 0
)
set "pg_tbl_count=0"
set "_PG_Q_TMP=!_LS_TMP!\libscript_pg_q_!RANDOM!_!RANDOM!.sql"
> "!_PG_Q_TMP!" echo SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE';
for /f "usebackq delims= " %%t in (`psql -h "!db_host!" -p "!db_port!" -U "!db_user!" -d "!db_name!" -At -f "!_PG_Q_TMP!" 2^>nul`) do set "pg_tbl_count=%%t"
del /f /q "!_PG_Q_TMP!" >nul 2>&1
if not "!min_tables!"=="" (
    REM wincheck disable=CMD2003
    if !pg_tbl_count! lss !min_tables! (
        echo [ERROR] PostgreSQL database '!db_name!' has !pg_tbl_count! tables ^(expected ^>= !min_tables!^) >&2
        set "_db_entry_failed=1"
        set "HEALTH_DB_FAILED=1"
    )
)
for /f "usebackq delims=" %%t in (`jq -r ".required_tables[]?" "!_DB_ENT_TMP!" 2^>nul`) do (
    set "req_tbl=%%t"
    call :check_pg_table
)
REM wincheck disable=CMD2013
set "PGPASSWORD="
if "!_db_entry_failed!"=="0" (
    echo [INFO] [DB:POSTGRES] [CONFIRM] Database '!db_name!' healthy ^(!pg_tbl_count! table^(s^)^).
) else (
    echo [ERROR] [DB:POSTGRES] Database '!db_name!' failed health verification ^(!pg_tbl_count! table^(s^)^). >&2
)
exit /b 0

REM ## check_pg_table
REM Checks that a single required PostgreSQL table exists and satisfies minimum row count.
:check_pg_table
set "min_rows_req=1"
for /f "usebackq delims=" %%r in (`jq -r --arg tbl "!req_tbl!" -f "!_JQ_MIN_ROWS_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "min_rows_req=%%r"
set "pg_row_count=-1"
set "_PG_Q_TMP=!_LS_TMP!\libscript_pg_tbl_!RANDOM!_!RANDOM!.sql"
> "!_PG_Q_TMP!" echo SELECT count(*) FROM "!req_tbl!";
for /f "usebackq delims= " %%c in (`psql -h "!db_host!" -p "!db_port!" -U "!db_user!" -d "!db_name!" -At -f "!_PG_Q_TMP!" 2^>nul`) do set "pg_row_count=%%c"
del /f /q "!_PG_Q_TMP!" >nul 2>&1
REM wincheck disable=CMD2003
if !pg_row_count! lss !min_rows_req! (
    echo [ERROR] PostgreSQL database '!db_name!' required table '!req_tbl!' has insufficient rows ^(!pg_row_count! ^< !min_rows_req!^) >&2
    set "_db_entry_failed=1"
    set "HEALTH_DB_FAILED=1"
) else (
    echo [INFO] [DB:POSTGRES] [CONFIRM] Table '!db_name!.!req_tbl!' verified ^(!pg_row_count! rows^).
)
exit /b 0

REM ## check_duckdb
REM Validates DuckDB database file existence, non-empty size, minimum tables, and required table row counts.
:check_duckdb
if "!db_path!"=="" (
    set "_hdb_def_mount=%DATA_DISK_MOUNT%"
    if "!_hdb_def_mount!"=="" set "_hdb_def_mount=%DATA_MOUNT_DIR%"
    if "!_hdb_def_mount!"=="" set "_hdb_def_mount=/mnt/data"
    if exist "!_hdb_def_mount!\!db_name!.duckdb" (
        set "db_path=!_hdb_def_mount!\!db_name!.duckdb"
    ) else (
        set "db_path=!MANIFEST_DIR!\data\!db_name!.duckdb"
    )
) else (
    set "db_path_win="
    if defined db_path set "db_path_win=!db_path:/=\!"
    if defined db_path_win (
        if not "!db_path_win:~1,1!"==":" set "db_path=!MANIFEST_DIR!\!db_path_win!"
    )
)
if not exist "!db_path!" (
    echo [ERROR] DuckDB database file '!db_path!' does not exist ^(read_only=!db_read_only!^). >&2
    set "_db_entry_failed=1"
    set "HEALTH_DB_FAILED=1"
    exit /b 0
)
for %%F in ("!db_path!") do set "duck_size=%%~zF"
if "!duck_size!"=="0" (
    echo [ERROR] DuckDB database file '!db_path!' is empty ^(read_only=!db_read_only!^). >&2
    set "_db_entry_failed=1"
    set "HEALTH_DB_FAILED=1"
    exit /b 0
)
set "_DUCK_Q_TMP=!_LS_TMP!\libscript_duck_q_!RANDOM!_!RANDOM!.sql"
> "!_DUCK_Q_TMP!" echo SELECT COUNT(*) FROM information_schema.tables WHERE table_schema NOT IN ('information_schema', 'pg_catalog');
call :query_duckdb_scalar "!db_path!" "!_DUCK_Q_TMP!" "scalar"
del /f /q "!_DUCK_Q_TMP!" >nul 2>&1
set "duck_tbl_count=!QDS_OUT!"
if not "!min_tables!"=="" (
    REM wincheck disable=CMD2003
    if !duck_tbl_count! lss !min_tables! (
        echo [ERROR] DuckDB database '!db_path!' has !duck_tbl_count! tables ^(expected ^>= !min_tables!^) >&2
        set "_db_entry_failed=1"
        set "HEALTH_DB_FAILED=1"
    )
)
for /f "usebackq delims=" %%t in (`jq -r ".required_tables[]?" "!_DB_ENT_TMP!" 2^>nul`) do (
    set "req_tbl=%%t"
    call :check_duckdb_table
)
if "!_db_entry_failed!"=="0" (
    echo [INFO] [DB:DUCKDB] [CONFIRM] DuckDB '!db_path!' healthy ^(!duck_tbl_count! table^(s^)^).
) else (
    echo [ERROR] [DB:DUCKDB] DuckDB '!db_path!' failed health verification ^(!duck_tbl_count! table^(s^)^). >&2
)
exit /b 0

REM ## check_duckdb_table
REM Checks that a single required DuckDB table exists and satisfies minimum row count.
:check_duckdb_table
set "min_rows_req=1"
for /f "usebackq delims=" %%r in (`jq -r --arg tbl "!req_tbl!" -f "!_JQ_MIN_ROWS_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "min_rows_req=%%r"
set "_DUCK_Q_TMP=!_LS_TMP!\libscript_duck_tbl_!RANDOM!_!RANDOM!.sql"
> "!_DUCK_Q_TMP!" echo SELECT COUNT(*) FROM "!req_tbl!";
call :query_duckdb_scalar "!db_path!" "!_DUCK_Q_TMP!" "scalar"
del /f /q "!_DUCK_Q_TMP!" >nul 2>&1
set "duck_row_count=!QDS_OUT!"
REM wincheck disable=CMD2003
if !duck_row_count! lss !min_rows_req! (
    echo [ERROR] DuckDB database '!db_path!' required table '!req_tbl!' has insufficient rows ^(!duck_row_count! ^< !min_rows_req!^) >&2
    set "_db_entry_failed=1"
    set "HEALTH_DB_FAILED=1"
) else (
    echo [INFO] [DB:DUCKDB] [CONFIRM] Table '!db_name!.!req_tbl!' verified ^(!duck_row_count! rows^).
)
exit /b 0

REM ## check_sqlite
REM Validates SQLite database file existence, minimum tables, and required table row counts.
:check_sqlite
if "!db_path!"=="" (
    set "db_path=!MANIFEST_DIR!\data\!db_name!.sqlite"
) else (
    set "db_path_win="
    if defined db_path set "db_path_win=!db_path:/=\!"
    if defined db_path_win (
        if not "!db_path_win:~1,1!"==":" set "db_path=!MANIFEST_DIR!\!db_path_win!"
    )
)
if not exist "!db_path!" (
    echo [ERROR] SQLite database file '!db_path!' does not exist. >&2
    set "_db_entry_failed=1"
    set "HEALTH_DB_FAILED=1"
    exit /b 0
)
where sqlite3 >nul 2>nul
if errorlevel 1 exit /b 0
set "sqlite_tbl_count=0"
set "_SQLITE_Q_TMP=!_LS_TMP!\libscript_sq_q_!RANDOM!_!RANDOM!.sql"
> "!_SQLITE_Q_TMP!" echo SELECT count(*) FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%%';
for /f "usebackq delims= " %%t in (`sqlite3 -batch -list -noheader "!db_path!" ^< "!_SQLITE_Q_TMP!" 2^>nul`) do set "sqlite_tbl_count=%%t"
del /f /q "!_SQLITE_Q_TMP!" >nul 2>&1
if not "!min_tables!"=="" (
    REM wincheck disable=CMD2003
    if !sqlite_tbl_count! lss !min_tables! (
        echo [ERROR] SQLite database '!db_path!' has !sqlite_tbl_count! tables ^(expected ^>= !min_tables!^) >&2
        set "_db_entry_failed=1"
        set "HEALTH_DB_FAILED=1"
    )
)
for /f "usebackq delims=" %%t in (`jq -r ".required_tables[]?" "!_DB_ENT_TMP!" 2^>nul`) do (
    set "req_tbl=%%t"
    call :check_sqlite_table
)
if "!_db_entry_failed!"=="0" (
    echo [INFO] [DB:SQLITE] [CONFIRM] SQLite '!db_path!' healthy ^(!sqlite_tbl_count! table^(s^)^).
) else (
    echo [ERROR] [DB:SQLITE] SQLite '!db_path!' failed health verification ^(!sqlite_tbl_count! table^(s^)^). >&2
)
exit /b 0

REM ## check_sqlite_table
REM Checks that a single required SQLite table exists and satisfies minimum row count.
:check_sqlite_table
set "min_rows_req=1"
for /f "usebackq delims=" %%r in (`jq -r --arg tbl "!req_tbl!" -f "!_JQ_MIN_ROWS_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "min_rows_req=%%r"
set "sqlite_row_count=-1"
set "_SQLITE_Q_TMP=!_LS_TMP!\libscript_sq_tbl_!RANDOM!_!RANDOM!.sql"
> "!_SQLITE_Q_TMP!" echo SELECT count(*) FROM "!req_tbl!";
for /f "usebackq delims= " %%c in (`sqlite3 -batch -list -noheader "!db_path!" ^< "!_SQLITE_Q_TMP!" 2^>nul`) do set "sqlite_row_count=%%c"
del /f /q "!_SQLITE_Q_TMP!" >nul 2>&1
REM wincheck disable=CMD2003
if !sqlite_row_count! lss !min_rows_req! (
    echo [ERROR] SQLite database '!db_path!' required table '!req_tbl!' has insufficient rows ^(!sqlite_row_count! ^< !min_rows_req!^) >&2
    set "_db_entry_failed=1"
    set "HEALTH_DB_FAILED=1"
) else (
    echo [INFO] [DB:SQLITE] [CONFIRM] Table '!db_name!.!req_tbl!' verified ^(!sqlite_row_count! rows^).
)
exit /b 0

REM ## check_redis
REM Validates Valkey/Redis server connectivity on the configured host, port, and database index.
:check_redis
if "!db_port!"=="" set "db_port=6379"
if "!db_index!"=="" set "db_index=0"
if "!db_index!"=="null" set "db_index=0"
set "_vk_has_cli=0"
set "_vk_ok=0"
for %%C in (valkey-cli redis-cli) do (
    where %%C >nul 2>nul
    if not errorlevel 1 (
        set "_vk_has_cli=1"
        for /f "delims=" %%r in ('%%C -h "!db_host!" -p "!db_port!" -n "!db_index!" ping 2^>nul') do (
            if /i "%%r"=="PONG" set "_vk_ok=1"
        )
    )
)
if "!_vk_ok!"=="1" (
    echo [INFO] [DB:VALKEY] [CONFIRM] Valkey/Redis endpoint !db_host!:!db_port! ^(db !db_index!^) healthy.
) else if "!_vk_has_cli!"=="1" (
    echo [ERROR] Valkey/Redis health check failed: no PONG response on !db_host!:!db_port! ^(db !db_index!^). >&2
    set "HEALTH_DB_FAILED=1"
)
exit /b 0
