@echo off
REM # provision_db.cmd
REM ## Overview
REM Declarative database and cache provisioning engine for LibScript manifests on Windows. Initializes Postgres, MySQL/MariaDB, SQLite, DuckDB, and Valkey/Redis users/databases and exports connection URLs.
REM ## Usage
REM Run `provision_db.cmd <libscript.json>` to provision declared databases and emit `.env.libscript`.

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
if "!SERVICE_EXTRA_PATH!"=="" set "SERVICE_EXTRA_PATH="
if "!LIBSCRIPT_FORCE_SEED!"=="" set "LIBSCRIPT_FORCE_SEED="
if "!DATA_DISK_MOUNT!"=="" set "DATA_DISK_MOUNT="
if "!DATA_MOUNT_DIR!"=="" set "DATA_MOUNT_DIR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1

set "JSON_FILE=%~1"
if "!JSON_FILE!"=="" set "JSON_FILE=libscript.json"
if not exist "!JSON_FILE!" exit /b 0

where jq >nul 2>nul
if errorlevel 1 exit /b 0

for %%P in ("!JSON_FILE!") do set "MANIFEST_DIR=%%~dpP"
if defined MANIFEST_DIR (
    if "!MANIFEST_DIR:~-1!"=="\" set "MANIFEST_DIR=!MANIFEST_DIR:~0,-1!"
)
set "ENV_OUT=!MANIFEST_DIR!\.env.libscript"

if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" --hydrate "!JSON_FILE!"
)

for %%E in ("!MANIFEST_DIR!\.env" "!MANIFEST_DIR!\.env.secrets" "!MANIFEST_DIR!\.env.libscript") do (
    if exist "%%~fE" (
        for /f "usebackq tokens=1* delims==" %%A in ("%%~fE") do (
            set "_env_k=%%A"
            if defined _env_k if not "!_env_k:~0,1!"=="#" (
                REM wincheck disable=CMD2013
                set "%%A=%%~B"
            )
        )
    )
)
if defined SERVICE_PATH set "PATH=!SERVICE_PATH!;!PATH!"
if not "!SERVICE_EXTRA_PATH!"=="" set "PATH=!SERVICE_EXTRA_PATH!;!PATH!"
call :dedup_prov_path

set "_JQ_DBS_FILE=!_LS_TMP!\libscript_pdb_dbs_!RANDOM!_!RANDOM!.jq"
set "_JQ_ENG_FILE=!_LS_TMP!\libscript_pdb_eng_!RANDOM!_!RANDOM!.jq"
set "_JQ_LEG_FILE=!_LS_TMP!\libscript_pdb_leg_!RANDOM!_!RANDOM!.jq"
set "_JQ_VARS_FILE=!_LS_TMP!\libscript_pdb_vars_!RANDOM!_!RANDOM!.jq"
set "_JQ_MIN_ROWS_FILE=!_LS_TMP!\libscript_pdb_min_rows_!RANDOM!_!RANDOM!.jq"
call :_write_jq_helpers "!_JQ_DBS_FILE!" "!_JQ_ENG_FILE!" "!_JQ_LEG_FILE!" "!_JQ_VARS_FILE!" "!_JQ_MIN_ROWS_FILE!"

set "PROV_FAILED=0"
for /f "usebackq delims=" %%i in (`jq -c -f "!_JQ_DBS_FILE!" "!JSON_FILE!" 2^>nul`) do (
    if "!PROV_FAILED!"=="0" (
        set "db_entry=%%i"
        call :process_db_entry
        if errorlevel 1 set "PROV_FAILED=1"
    )
)
del /f /q "!_JQ_DBS_FILE!" "!_JQ_ENG_FILE!" "!_JQ_LEG_FILE!" "!_JQ_VARS_FILE!" "!_JQ_MIN_ROWS_FILE!" >nul 2>&1
if "!PROV_FAILED!"=="1" exit /b 1
exit /b 0

REM ## _write_jq_helpers
REM Writes temporary jq filter files for database provisioning and manifest variable expansion.
:_write_jq_helpers
> "%~1" echo ((.databases // .infrastructure.databases) ^| if type == "object" then to_entries ^| map(.value + {name: (.value.name // .value.db_name // .key)}) elif type == "array" then map(. + {name: (.name // .db_name // .id)}) else [] end)[]?
> "%~2" echo (.engine // .type // "postgres") ^| ascii_downcase
> "%~3" echo (.legacy_names // []) ^| join(",")
> "%~4" echo reduce range(6) as $_ ($s; gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*):-(?<d>[^{}]*)\\}"; if (.k ^| startswith("_")) and ((env[.k] // "") == "") then "${" + .k + ":-" + .d + "}" elif (env[.k] // "") == "" then .d else env[.k] end) ^| gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*)\\}"; if (.k ^| startswith("_")) and ((env[.k] // "") == "") then "${" + .k + "}" else (env[.k] // "") end))
> "%~5" echo if (.min_rows ^| type) == "number" then .min_rows elif (.min_rows ^| type) == "object" then (.min_rows[$tbl] // 1) else 1 end
exit /b 0

REM ## dedup_prov_path
REM Deduplicates semicolon-separated entries in PATH and updates SERVICE_PATH.
:dedup_prov_path
set "_DPP_OUT="
set "_DPP_TMP=!_LS_TMP!\libscript_dpp_!RANDOM!_!RANDOM!.txt"
if defined PATH (
    for %%P in ("!PATH:;=" "!") do (
        set "_DPP_SEG=%%~P"
        if not "!_DPP_SEG!"=="" (
            > "!_DPP_TMP!" echo.;!_DPP_OUT!;
            findstr /I /C:";!_DPP_SEG!;" "!_DPP_TMP!" >nul 2>&1
            if errorlevel 1 (
                if defined _DPP_OUT (
                    set "_DPP_OUT=!_DPP_OUT!;!_DPP_SEG!"
                ) else (
                    set "_DPP_OUT=!_DPP_SEG!"
                )
            )
        )
    )
)
if exist "!_DPP_TMP!" del /f /q "!_DPP_TMP!" >nul 2>&1
if defined _DPP_OUT (
    set "PATH=!_DPP_OUT!"
    set "SERVICE_PATH=!_DPP_OUT!"
)
exit /b 0

REM ## process_db_entry
REM Provisions a single database definition and writes its connection variables.
:process_db_entry
set "engine=postgres"
set "db_name=app_db"
set "legacy_names="
set "db_user=postgres"
set "db_pass="
set "pass_env="
set "db_host=127.0.0.1"
set "db_port="
set "db_index=0"
set "url_env=DATABASE_URL"
set "sync_url_env="
set "async_url_env="
set "db_env="
set "db_path="
set "seed_file="
set "seed_dir="
set "migration_dir="
set "seed_cmd="
set "_DB_ENT_TMP=!_LS_TMP!\libscript_pdb_ent_!RANDOM!_!RANDOM!.json"
> "!_DB_ENT_TMP!" echo.!db_entry!

for /f "usebackq delims=" %%e in (`jq -r -f "!_JQ_ENG_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "engine=%%e"
for /f "usebackq delims=" %%n in (`jq -r --arg d "app_db" ".name // .db_name // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "db_name=%%n"
for /f "usebackq delims=" %%l in (`jq -r -f "!_JQ_LEG_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "legacy_names=%%l"
for /f "usebackq delims=" %%u in (`jq -r --arg d "postgres" ".user // .username // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "db_user=%%u"
for /f "usebackq delims=" %%p in (`jq -r ".password // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "db_pass=%%p"
for /f "usebackq delims=" %%k in (`jq -r ".password_env // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "pass_env=%%k"
for /f "usebackq delims=" %%h in (`jq -r --arg d "127.0.0.1" ".host // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "db_host=%%h"
for /f "usebackq delims=" %%P in (`jq -r ".port // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "db_port=%%P"
for /f "usebackq delims=" %%x in (`jq -r ".db_index // .database // 0" "!_DB_ENT_TMP!" 2^>nul`) do set "db_index=%%x"
for /f "usebackq delims=" %%v in (`jq -r --arg d "DATABASE_URL" ".url_env // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "url_env=%%v"
for /f "usebackq delims=" %%y in (`jq -r ".sync_url_env // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "sync_url_env=%%y"
for /f "usebackq delims=" %%a in (`jq -r ".async_url_env // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "async_url_env=%%a"
for /f "usebackq delims=" %%b in (`jq -r ".db_env // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "db_env=%%b"
for /f "usebackq delims=" %%f in (`jq -r ".path // .file // .db_path // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "db_path=%%f"
for /f "usebackq delims=" %%s in (`jq -r ".seed_file // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "seed_file=%%s"
for /f "usebackq delims=" %%d in (`jq -r ".seed_dir // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "seed_dir=%%d"
for /f "usebackq delims=" %%m in (`jq -r ".migration_dir // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "migration_dir=%%m"
for /f "usebackq delims=" %%c in (`jq -r ".seed_command // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "seed_cmd=%%c"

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
if not "!seed_cmd!"=="" (
    set "_EV_IN=!seed_cmd!"
    call :expand_vars
    set "seed_cmd=!_EV_OUT!"
)

set "_PDE_RC=0"
if /i "!engine!"=="postgres" (
    call :prov_pg
    set "_PDE_RC=!ERRORLEVEL!"
) else if /i "!engine!"=="postgresql" (
    call :prov_pg
    set "_PDE_RC=!ERRORLEVEL!"
) else if /i "!engine!"=="mysql" (
    call :prov_mysql
    set "_PDE_RC=!ERRORLEVEL!"
) else if /i "!engine!"=="mariadb" (
    call :prov_mysql
    set "_PDE_RC=!ERRORLEVEL!"
) else if /i "!engine!"=="sqlite" (
    call :prov_sqlite
    set "_PDE_RC=!ERRORLEVEL!"
) else if /i "!engine!"=="sqlite3" (
    call :prov_sqlite
    set "_PDE_RC=!ERRORLEVEL!"
) else if /i "!engine!"=="duckdb" (
    call :prov_duckdb
    set "_PDE_RC=!ERRORLEVEL!"
) else if /i "!engine!"=="valkey" (
    call :prov_redis
    set "_PDE_RC=!ERRORLEVEL!"
) else if /i "!engine!"=="redis" (
    call :prov_redis
    set "_PDE_RC=!ERRORLEVEL!"
)
del /f /q "!_DB_ENT_TMP!" >nul 2>&1
exit /b !_PDE_RC!

REM ## expand_vars
REM Expands ${VAR:-default} and ${VAR} references in _EV_IN into _EV_OUT using jq and env while preserving local $_vars.
:expand_vars
set "_EV_OUT=!_EV_IN!"
if "!_EV_IN!"=="" exit /b 0
for /f "usebackq delims=" %%x in (`jq -rn --arg s "!_EV_IN!" -f "!_JQ_VARS_FILE!" 2^>nul`) do set "_EV_OUT=%%x"
exit /b 0

REM ## prov_pg
REM Provisions a PostgreSQL database with reuse-else-create semantics and writes connection URLs.
:prov_pg
if "!db_port!"=="" set "db_port=5432"
echo [INFO] [DB:POSTGRES] Provisioning PostgreSQL database '!db_name!' ^(user: !db_user!, host: !db_host!:!db_port!^)...
set "_pg_ready=0"
where pg_isready >nul 2>nul
if not errorlevel 1 (
    pg_isready -h "!db_host!" -p "!db_port!" -q >nul 2>&1
    if not errorlevel 1 set "_pg_ready=1"
)
if "!_pg_ready!"=="1" (
    echo [INFO] [DB:POSTGRES] [CONFIRM] PostgreSQL server is active on !db_host!:!db_port!.
) else if exist "!LIBSCRIPT_ROOT_DIR!\_lib\databases\postgres\cli.cmd" (
    echo [INFO] [DB:POSTGRES] [CREATE] Starting PostgreSQL server on !db_host!:!db_port!...
    call "!LIBSCRIPT_ROOT_DIR!\_lib\databases\postgres\cli.cmd" start >nul 2>&1
)
call :set_env_var "!url_env!" "postgresql://!db_user!:!db_pass!@!db_host!:!db_port!/!db_name!"
if not "!sync_url_env!"=="" call :set_env_var "!sync_url_env!" "postgresql://!db_user!:!db_pass!@!db_host!:!db_port!/!db_name!"
if not "!async_url_env!"=="" call :set_env_var "!async_url_env!" "postgresql+asyncpg://!db_user!:!db_pass!@!db_host!:!db_port!/!db_name!"
if not "!db_env!"=="" call :set_env_var "!db_env!" "!db_name!"
where psql >nul 2>nul
if not errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_schema.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_schema.cmd" --engine postgres --host "!db_host!" --port "!db_port!" --admin-user postgres --admin-pass "!db_pass!" --schema "!db_name!" --legacy-names "!legacy_names!" --user "!db_user!" --password "!db_pass!"
    )
    if not "!migration_dir!"=="" (
        set "md_win="
        if defined migration_dir set "md_win=!migration_dir:/=\!"
        if defined md_win (
            if not "!md_win:~1,1!"==":" set "md_win=!MANIFEST_DIR!\!md_win!"
            if exist "!md_win!" (
                REM wincheck disable=CMD2013
                set "PGPASSWORD=!db_pass!"
                for %%M in ("!md_win!\*.sql") do (
                    psql -h "!db_host!" -p "!db_port!" -U "!db_user!" -d "!db_name!" -f "%%~fM" >nul 2>&1
                )
                REM wincheck disable=CMD2013
                set "PGPASSWORD="
            )
        )
    )
    if not "!seed_file!"=="" (
        set "sf_win="
        if defined seed_file set "sf_win=!seed_file:/=\!"
        if defined sf_win (
            if not "!sf_win:~1,1!"==":" set "sf_win=!MANIFEST_DIR!\!sf_win!"
        )
        REM wincheck disable=CMD2013
        set "PGPASSWORD=!db_pass!"
        if defined sf_win if exist "!sf_win!" (
            set "_DB_STATE_DIR=%USERPROFILE%\.libscript_db_state"
            if not exist "!_DB_STATE_DIR!" mkdir "!_DB_STATE_DIR!" >nul 2>&1
            set "_SF_SIG="
            for %%Z in ("!sf_win!") do set "_SF_SIG=%%~nxZ_%%~zZ_%%~tZ"
            if defined _SF_SIG set "_SF_SIG=!_SF_SIG: =_!"
            set "_SF_CACHED="
            if exist "!_DB_STATE_DIR!\pg_!db_name!_seed.sha256" set /p _SF_CACHED=<"!_DB_STATE_DIR!\pg_!db_name!_seed.sha256"
            set "_SKIP_PG_SEED_FILE=0"
            if not "!LIBSCRIPT_FORCE_SEED!"=="1" if not "!_SF_CACHED!"=="" if "!_SF_CACHED!"=="!_SF_SIG!" set "_SKIP_PG_SEED_FILE=1"
            if "!_SKIP_PG_SEED_FILE!"=="1" (
                echo [INFO] [REUSE] PostgreSQL seed_file '!sf_win!' unchanged for '!db_name!'; skipping.
            ) else (
                psql -h "!db_host!" -p "!db_port!" -U "!db_user!" -d "!db_name!" -f "!sf_win!" >nul 2>&1
                > "!_DB_STATE_DIR!\pg_!db_name!_seed.sha256" echo.!_SF_SIG!
            )
        )
        REM wincheck disable=CMD2013
        set "PGPASSWORD="
    )
)
if not "!seed_cmd!"=="" (
    call :check_pg_populated
    if not errorlevel 1 (
        echo [INFO] [REUSE] PostgreSQL database '!db_name!' already has required tables and minimum rows; skipping full re-seed.
        call :set_env_var "LIBSCRIPT_DB_POSTGRES_POPULATED" "1"
    ) else (
        echo [INFO] [UPSERT:POSTGRES] Running PostgreSQL seed_command for '!db_name!': !seed_cmd!
        pushd "!MANIFEST_DIR!"
        cmd.exe /c "!seed_cmd!"
        set "rc=!errorlevel!"
        popd
        if not "!rc!"=="0" exit /b !rc!
        call :set_env_var "LIBSCRIPT_DB_POSTGRES_POPULATED" "1"
    )
)
exit /b 0

REM ## check_pg_populated
REM Checks whether all min_tables, required_tables, and min_rows in a PostgreSQL database are satisfied on Windows.
:check_pg_populated
if "!LIBSCRIPT_FORCE_SEED!"=="1" exit /b 1
where psql >nul 2>nul
if errorlevel 1 exit /b 1
set "_cpp_has_req=0"
set "_cpp_min_tbl="
REM wincheck disable=CMD2013
set "PGPASSWORD=!db_pass!"
for /f "usebackq delims=" %%m in (`jq -r ".min_tables // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "_cpp_min_tbl=%%m"
if not "!_cpp_min_tbl!"=="" (
    set "_cpp_has_req=1"
    set "_cpp_cnt=0"
    set "_PG_Q_TMP=!_LS_TMP!\libscript_pdb_pg_q_!RANDOM!_!RANDOM!.sql"
    > "!_PG_Q_TMP!" echo SELECT count^(*^) FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE';
    for /f "usebackq delims= " %%c in (`psql -h "!db_host!" -p "!db_port!" -U "!db_user!" -d "!db_name!" -At -f "!_PG_Q_TMP!" 2^>nul`) do set "_cpp_cnt=%%c"
    del /f /q "!_PG_Q_TMP!" >nul 2>&1
    if "!_cpp_cnt!" lss "!_cpp_min_tbl!" (
        REM wincheck disable=CMD2013
        set "PGPASSWORD="
        exit /b 1
    )
)
for /f "usebackq delims=" %%t in (`jq -r ".required_tables[]?" "!_DB_ENT_TMP!" 2^>nul`) do (
    set "_cpp_has_req=1"
    set "_cpp_tbl=%%t"
    set "_cpp_min_r=1"
    for /f "usebackq delims=" %%r in (`jq -r --arg tbl "!_cpp_tbl!" -f "!_JQ_MIN_ROWS_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "_cpp_min_r=%%r"
    set "_cpp_rc=-1"
    set "_PG_Q_TMP=!_LS_TMP!\libscript_pdb_pg_tbl_!RANDOM!_!RANDOM!.sql"
    > "!_PG_Q_TMP!" echo SELECT count^(*^) FROM "!_cpp_tbl!";
    for /f "usebackq delims= " %%c in (`psql -h "!db_host!" -p "!db_port!" -U "!db_user!" -d "!db_name!" -At -f "!_PG_Q_TMP!" 2^>nul`) do set "_cpp_rc=%%c"
    del /f /q "!_PG_Q_TMP!" >nul 2>&1
    if "!_cpp_rc!" lss "!_cpp_min_r!" (
        REM wincheck disable=CMD2013
        set "PGPASSWORD="
        exit /b 1
    )
    echo [INFO] [DB:POSTGRES] [CONFIRM] Table '!db_name!.!_cpp_tbl!' verified ^(!_cpp_rc! rows^).
)
REM wincheck disable=CMD2013
set "PGPASSWORD="
if "!_cpp_has_req!"=="0" exit /b 1
exit /b 0

REM ## prov_mysql
REM Provisions a MySQL or MariaDB database and writes DATABASE_URL.
:prov_mysql
if "!db_port!"=="" set "db_port=3306"
echo [INFO] [DB:MYSQL] Provisioning MySQL/MariaDB database '!db_name!' ^(user: !db_user!, host: !db_host!:!db_port!^)...
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\databases\mariadb\cli.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\_lib\databases\mariadb\cli.cmd" start >nul 2>&1
)
where mysql >nul 2>nul
if not errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_schema.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_schema.cmd" --engine mysql --host "!db_host!" --port "!db_port!" --admin-user root --schema "!db_name!" --user "!db_user!" --password "!db_pass!"
    )
)
call :set_env_var "!url_env!" "mysql://!db_user!:!db_pass!@!db_host!:!db_port!/!db_name!"
if not "!seed_cmd!"=="" (
    echo [INFO] [UPSERT:MYSQL] Running MySQL/MariaDB seed_command for '!db_name!': !seed_cmd!
    pushd "!MANIFEST_DIR!"
    cmd.exe /c "!seed_cmd!"
    set "rc=!errorlevel!"
    popd
    if not "!rc!"=="0" exit /b !rc!
)
exit /b 0

REM ## prov_sqlite
REM Provisions a SQLite database file and writes SQLITE_PATH.
:prov_sqlite
if "!db_path!"=="" (
    set "db_path=!MANIFEST_DIR!\data\!db_name!.sqlite"
) else (
    set "db_path_win="
    if defined db_path set "db_path_win=!db_path:/=\!"
    if defined db_path_win (
        if not "!db_path_win:~1,1!"==":" set "db_path=!MANIFEST_DIR!\!db_path_win!"
    )
)
for %%D in ("!db_path!") do set "db_dir=%%~dpD"
if not exist "!db_dir!" mkdir "!db_dir!"
echo [INFO] [DB:SQLITE] Provisioning SQLite database at '!db_path!'...
where sqlite3 >nul 2>nul
if not errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_schema.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_schema.cmd" --engine sqlite --schema "!db_path!" --user "!db_user!" --password "!db_pass!"
    )
)
set "_db_path_fwd="
if defined db_path set "_db_path_fwd=!db_path:\=/!"
call :set_env_var "!url_env!" "sqlite:///!_db_path_fwd!"
call :set_env_var "SQLITE_PATH" "!db_path!"
if not "!seed_cmd!"=="" (
    echo [INFO] [UPSERT:SQLITE] Running SQLite seed_command for '!db_name!': !seed_cmd!
    pushd "!MANIFEST_DIR!"
    cmd.exe /c "!seed_cmd!"
    set "rc=!errorlevel!"
    popd
    if not "!rc!"=="0" exit /b !rc!
)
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
        set "_DUCK_PY_TMP=!_LS_TMP!\libscript_pdb_duck_py_!RANDOM!_!RANDOM!.py"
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

REM ## prov_duckdb
REM Provisions a DuckDB database file, imports seed SQL/CSV/Parquet, and writes DUCKDB_PATH.
:prov_duckdb
set "db_read_only=0"
for /f "usebackq delims=" %%o in (`jq -r --arg t "1" --arg f "0" "if .read_only == true or .readonly == true then $t else $f end" "!_DB_ENT_TMP!" 2^>nul`) do set "db_read_only=%%o"
if "!db_path!"=="" (
    set "_pdb_def_mount=%DATA_DISK_MOUNT%"
    if "!_pdb_def_mount!"=="" set "_pdb_def_mount=%DATA_MOUNT_DIR%"
    if "!_pdb_def_mount!"=="" set "_pdb_def_mount=/mnt/data"
    if exist "!_pdb_def_mount!" (
        set "db_path=!_pdb_def_mount!\!db_name!.duckdb"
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
for %%D in ("!db_path!") do set "db_dir=%%~dpD"
if not "!db_read_only!"=="1" (
    if not exist "!db_dir!" mkdir "!db_dir!"
)
set "path_env=DUCKDB_PATH"
for /f "usebackq delims=" %%k in (`jq -r --arg d "DUCKDB_PATH" ".path_env // .env_var // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "path_env=%%k"
call :set_env_var "!path_env!" "!db_path!"
if not "!path_env!"=="DUCKDB_PATH" if not "!db_read_only!"=="1" (
    call :set_env_var "DUCKDB_PATH" "!db_path!"
)
if not "!url_env!"=="DATABASE_URL" (
    set "_db_path_fwd="
    if defined db_path set "_db_path_fwd=!db_path:\=/!"
    call :set_env_var "!url_env!" "duckdb:///!_db_path_fwd!"
)
if "!db_read_only!"=="1" (
    if exist "!db_path!" (
        set "_DUCK_Q_TMP=!_LS_TMP!\libscript_pdb_dq_!RANDOM!_!RANDOM!.sql"
        > "!_DUCK_Q_TMP!" echo SELECT COUNT^(*^) FROM information_schema.tables WHERE table_schema NOT IN ^('information_schema', 'pg_catalog'^);
        call :query_duckdb_scalar "!db_path!" "!_DUCK_Q_TMP!" "scalar"
        del /f /q "!_DUCK_Q_TMP!" >nul 2>&1
        set "_duck_tcnt=!QDS_OUT!"
        for %%Z in ("!db_path!") do set "_duck_sz=%%~zZ"
        echo [INFO] [DB:DUCKDB] [CONFIRM] Read-only DuckDB database exists at '!db_path!' ^(!_duck_sz! bytes, !_duck_tcnt! table^(s^)^).
        call :check_duckdb_populated
    ) else (
        echo [WARN] [DB:DUCKDB] Read-only DuckDB database '!db_path!' is not present yet; skipping write provisioning.
    )
    exit /b 0
)
where duckdb >nul 2>nul
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\databases\duckdb\env.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\_lib\databases\duckdb\env.cmd"
    )
)
if not exist "!db_path!" (
    echo [INFO] [DB:DUCKDB] [CREATE] Initializing new DuckDB database at '!db_path!'...
    where duckdb >nul 2>nul
    if not errorlevel 1 (
        duckdb "!db_path!" -c "SELECT 1;" >nul 2>&1
    )
) else (
    set "_DUCK_Q_TMP=!_LS_TMP!\libscript_pdb_dq_!RANDOM!_!RANDOM!.sql"
    > "!_DUCK_Q_TMP!" echo SELECT COUNT^(*^) FROM information_schema.tables WHERE table_schema NOT IN ^('information_schema', 'pg_catalog'^);
    call :query_duckdb_scalar "!db_path!" "!_DUCK_Q_TMP!" "scalar"
    del /f /q "!_DUCK_Q_TMP!" >nul 2>&1
    set "_duck_tcnt=!QDS_OUT!"
    for %%Z in ("!db_path!") do set "_duck_sz=%%~zZ"
    echo [INFO] [DB:DUCKDB] [CONFIRM] DuckDB database exists at '!db_path!' ^(!_duck_sz! bytes, !_duck_tcnt! table^(s^)^).
)
if not "!seed_file!"=="" (
    set "sf_win="
    if defined seed_file set "sf_win=!seed_file:/=\!"
    if defined sf_win (
        if not "!sf_win:~1,1!"==":" set "sf_win=!MANIFEST_DIR!\!sf_win!"
        if exist "!sf_win!" call :exec_duckdb_sql "!db_path!" "!sf_win!"
    )
)
if not "!seed_dir!"=="" (
    set "sd_win="
    if defined seed_dir set "sd_win=!seed_dir:/=\!"
    if defined sd_win (
        if not "!sd_win:~1,1!"==":" set "sd_win=!MANIFEST_DIR!\!sd_win!"
        if exist "!sd_win!" (
            for %%S in ("!sd_win!\*.sql") do call :exec_duckdb_sql "!db_path!" "%%~fS"
            for %%C in ("!sd_win!\*.csv") do call :import_duckdb_file "!db_path!" "%%~fC" "%%~nC"
            for %%Q in ("!sd_win!\*.parquet") do call :import_duckdb_file "!db_path!" "%%~fQ" "%%~nQ"
        )
    )
)
if not "!seed_cmd!"=="" (
    call :check_duckdb_populated
    if not errorlevel 1 (
        echo [INFO] [REUSE] DuckDB database '!db_path!' already has required tables and minimum rows; skipping full re-seed.
        call :set_env_var "LIBSCRIPT_DB_DUCKDB_POPULATED" "1"
    ) else (
        call :quiesce_duckdb_lock_holders "!db_path!"
        echo [INFO] [UPSERT:DUCKDB] Running DuckDB seed_command for '!db_name!': !seed_cmd!
        pushd "!MANIFEST_DIR!"
        cmd.exe /c "!seed_cmd!"
        set "rc=!errorlevel!"
        popd
        if not "!rc!"=="0" exit /b !rc!
        call :set_env_var "LIBSCRIPT_DB_DUCKDB_POPULATED" "1"
    )
)
exit /b 0

REM ## quiesce_duckdb_lock_holders
REM Stops manifest services holding a conflicting lock on the target DuckDB file on Windows.
:quiesce_duckdb_lock_holders
set "_qdl_file=%~1"
if not exist "!_qdl_file!" exit /b 0
set "_qdl_locked=0"
set "_QDL_TMP=!_LS_TMP!\libscript_qdl_!RANDOM!_!RANDOM!.txt"
where duckdb >nul 2>nul
if not errorlevel 1 (
    duckdb "!_qdl_file!" -c "SELECT 1;" > "!_QDL_TMP!" 2>&1
    findstr /I /C:"Conflicting lock" /C:"Could not set lock" /C:"used by another process" "!_QDL_TMP!" >nul 2>&1
    if not errorlevel 1 set "_qdl_locked=1"
)
if "!_qdl_locked!"=="0" (
    call :find_manifest_duckdb_python
    if not errorlevel 1 if not "!DUCKDB_PY_BIN!"=="" (
        "!DUCKDB_PY_BIN!" -c "import sys,duckdb; con=duckdb.connect(sys.argv[1],read_only=False); con.close()" "!_qdl_file!" > "!_QDL_TMP!" 2>&1
        findstr /I /C:"Conflicting lock" /C:"Could not set lock" /C:"used by another process" "!_QDL_TMP!" >nul 2>&1
        if not errorlevel 1 set "_qdl_locked=1"
    )
)
if exist "!_QDL_TMP!" del /f /q "!_QDL_TMP!" >nul 2>&1
if not "!_qdl_locked!"=="1" exit /b 0
echo [INFO] [DB:DUCKDB] Releasing active service locks on '!_qdl_file!'...
if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" stop "!JSON_FILE!" >nul 2>&1
)
exit /b 0

REM ## check_duckdb_populated
REM Checks whether all min_tables, required_tables, and min_rows in a DuckDB database file are satisfied on Windows.
:check_duckdb_populated
if "!LIBSCRIPT_FORCE_SEED!"=="1" if not "!db_read_only!"=="1" exit /b 1
if not exist "!db_path!" exit /b 1
set "_cdp_has_req=0"
set "_cdp_min_tbl="
for /f "usebackq delims=" %%m in (`jq -r ".min_tables // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "_cdp_min_tbl=%%m"
if not "!_cdp_min_tbl!"=="" (
    set "_cdp_has_req=1"
    set "_DUCK_Q_TMP=!_LS_TMP!\libscript_pdb_dq_!RANDOM!_!RANDOM!.sql"
    > "!_DUCK_Q_TMP!" echo SELECT COUNT^(*^) FROM information_schema.tables WHERE table_schema NOT IN ^('information_schema', 'pg_catalog'^);
    call :query_duckdb_scalar "!db_path!" "!_DUCK_Q_TMP!" "scalar"
    del /f /q "!_DUCK_Q_TMP!" >nul 2>&1
    set "_cdp_cnt=!QDS_OUT!"
    if "!_cdp_cnt!" lss "!_cdp_min_tbl!" exit /b 1
)
for /f "usebackq delims=" %%t in (`jq -r ".required_tables[]?" "!_DB_ENT_TMP!" 2^>nul`) do (
    set "_cdp_has_req=1"
    set "_cdp_tbl=%%t"
    set "_cdp_min_r=1"
    for /f "usebackq delims=" %%r in (`jq -r --arg tbl "!_cdp_tbl!" -f "!_JQ_MIN_ROWS_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "_cdp_min_r=%%r"
    set "_DUCK_Q_TMP=!_LS_TMP!\libscript_pdb_d_tbl_!RANDOM!_!RANDOM!.sql"
    > "!_DUCK_Q_TMP!" echo SELECT COUNT^(*^) FROM "!_cdp_tbl!";
    call :query_duckdb_scalar "!db_path!" "!_DUCK_Q_TMP!" "scalar"
    del /f /q "!_DUCK_Q_TMP!" >nul 2>&1
    set "_cdp_rc=!QDS_OUT!"
    if "!_cdp_rc!" lss "!_cdp_min_r!" exit /b 1
    echo [INFO] [DB:DUCKDB] [CONFIRM] Table '!db_name!.!_cdp_tbl!' verified ^(!_cdp_rc! rows^).
)
if "!_cdp_has_req!"=="0" exit /b 1
exit /b 0

REM ## exec_duckdb_sql
REM Executes a SQL script file against the target DuckDB database.
:exec_duckdb_sql
where duckdb >nul 2>nul
if not errorlevel 1 (
    duckdb "%~1" < "%~2" >nul 2>&1
)
exit /b 0

REM ## import_duckdb_file
REM Imports a CSV or Parquet file into DuckDB as a table named after the file stem.
:import_duckdb_file
set "_idf_file=%~2"
set "_idf_fwd="
if defined _idf_file set "_idf_fwd=!_idf_file:\=/!"
where duckdb >nul 2>nul
if not errorlevel 1 (
    set "_IDF_SQL_TMP=!_LS_TMP!\libscript_pdb_idf_!RANDOM!_!RANDOM!.sql"
    > "!_IDF_SQL_TMP!" echo CREATE TABLE IF NOT EXISTS "%~3" AS SELECT * FROM '!_idf_fwd!';
    duckdb "%~1" -f "!_IDF_SQL_TMP!" >nul 2>&1
    del /f /q "!_IDF_SQL_TMP!" >nul 2>&1
)
exit /b 0

REM ## prov_redis
REM Starts Valkey/Redis service if available and writes REDIS_URL / VALKEY_URL with reuse-else-create semantics.
:prov_redis
if "!db_port!"=="" set "db_port=6379"
if "!db_index!"=="" set "db_index=0"
if "!db_index!"=="null" set "db_index=0"
echo [INFO] [DB:VALKEY] Provisioning Valkey/Redis cache endpoint ^(!db_host!:!db_port!/!db_index!^)...
set "_valkey_ready=0"
for %%C in (valkey-cli redis-cli) do (
    where %%C >nul 2>nul
    if not errorlevel 1 (
        for /f "delims=" %%r in ('%%C -h "!db_host!" -p "!db_port!" -n "!db_index!" ping 2^>nul') do (
            if /i "%%r"=="PONG" set "_valkey_ready=1"
        )
    )
)
if "!_valkey_ready!"=="1" (
    echo [INFO] [DB:VALKEY] [CONFIRM] Valkey/Redis endpoint active at !db_host!:!db_port! ^(db !db_index!^).
) else (
    echo [INFO] [DB:VALKEY] [CREATE] Starting Valkey/Redis on !db_host!:!db_port!...
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\caches\valkey\cli.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\caches\valkey\cli.cmd" start >nul 2>&1
    )
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\caches\redis\cli.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\caches\redis\cli.cmd" start >nul 2>&1
    )
)
call :set_env_var "REDIS_URL" "redis://!db_host!:!db_port!/!db_index!"
call :set_env_var "VALKEY_URL" "redis://!db_host!:!db_port!/!db_index!"
if not "!url_env!"=="" if not "!url_env!"=="DATABASE_URL" (
    call :set_env_var "!url_env!" "redis://!db_host!:!db_port!/!db_index!"
)
exit /b 0

REM ## set_env_var
REM Idempotently updates or appends a key-value pair in .env.libscript.
:set_env_var
if "%~1"=="" exit /b 0
if exist "!ENV_OUT!" (
    findstr /v /b /c:"%~1=" "!ENV_OUT!" > "!ENV_OUT!.tmp" 2>nul
    move /y "!ENV_OUT!.tmp" "!ENV_OUT!" >nul 2>&1 || exit /b 1
)
echo %~1=%~2>> "!ENV_OUT!"
exit /b 0
