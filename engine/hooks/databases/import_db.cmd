@echo off
REM # import_db.cmd
REM ## Overview
REM Manifest-driven application state importer for LibScript on Windows. Stops declared services, restores PostgreSQL dumps, DuckDB/SQLite files, and `.env` files from a staging directory, and restarts services.
REM ## Usage
REM call engine\hooks\databases\import_db.cmd <libscript.json> <stage_dir>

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
if "!CERT_STORE_DIR!"=="" set "CERT_STORE_DIR="
if "!DATA_DISK_MOUNT!"=="" set "DATA_DISK_MOUNT="
if "!DATA_MOUNT_DIR!"=="" set "DATA_MOUNT_DIR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1

set "JSON_FILE=%~1"
if "!JSON_FILE!"=="" set "JSON_FILE=libscript.json"
set "STAGE_DIR=%~2"
if "!STAGE_DIR!"=="" set "STAGE_DIR=!_LS_TMP!\libscript_import_stage"
if not exist "!JSON_FILE!" exit /b 0

where jq >nul 2>&1
if errorlevel 1 exit /b 0

for %%P in ("!JSON_FILE!") do set "MANIFEST_DIR=%%~dpP"
if defined MANIFEST_DIR (
    if "!MANIFEST_DIR:~-1!"=="\" set "MANIFEST_DIR=!MANIFEST_DIR:~0,-1!"
)

set "APP_NAME="
for /f "delims=" %%n in ('jq -r ".name // empty" "!JSON_FILE!" 2^>nul') do set "APP_NAME=%%n"
if "!APP_NAME!"=="" (
    for %%D in ("!MANIFEST_DIR!") do set "APP_NAME=%%~nxD"
)

set "APP_STAGE=!STAGE_DIR!\!APP_NAME!"
if not exist "!APP_STAGE!" set "APP_STAGE=!STAGE_DIR!"

call "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" stop "!JSON_FILE!" >nul 2>&1

if exist "!APP_STAGE!\config\env" copy /y "!APP_STAGE!\config\env" "!MANIFEST_DIR!\.env" >nul
if exist "!APP_STAGE!\config\env.secrets" copy /y "!APP_STAGE!\config\env.secrets" "!MANIFEST_DIR!\.env.secrets" >nul
if exist "!APP_STAGE!\config\env.libscript" copy /y "!APP_STAGE!\config\env.libscript" "!MANIFEST_DIR!\.env.libscript" >nul

if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" --hydrate "!JSON_FILE!"
)

set "_JQ_DBS_FILE=!_LS_TMP!\libscript_imp_dbs_!RANDOM!_!RANDOM!.jq"
set "_JQ_ENG_FILE=!_LS_TMP!\libscript_imp_eng_!RANDOM!_!RANDOM!.jq"
set "_JQ_VARS_FILE=!_LS_TMP!\libscript_imp_vars_!RANDOM!_!RANDOM!.jq"
call :_write_jq_helpers "!_JQ_DBS_FILE!" "!_JQ_ENG_FILE!" "!_JQ_VARS_FILE!"

for /f "usebackq delims=" %%i in (`jq -c -f "!_JQ_DBS_FILE!" "!JSON_FILE!" 2^>nul`) do (
    set "db_entry=%%i"
    call :import_one_db
)
del /f /q "!_JQ_DBS_FILE!" "!_JQ_ENG_FILE!" "!_JQ_VARS_FILE!" >nul 2>&1

set "_imp_cert_store=%CERT_STORE_DIR%"
if "!_imp_cert_store!"=="" (
    set "_imp_def_mount=%DATA_DISK_MOUNT%"
    if "!_imp_def_mount!"=="" set "_imp_def_mount=%DATA_MOUNT_DIR%"
    if "!_imp_def_mount!"=="" set "_imp_def_mount=/mnt/data"
    set "_imp_cert_store=!_imp_def_mount!/certs"
)
for /f "delims=" %%C in ('jq -r ".ingress.cert_store_dir // empty" "!JSON_FILE!" 2^>nul') do if not "%%C"=="" set "_imp_cert_store=%%C"
if exist "!APP_STAGE!\certs\live" (
    if not exist "!_imp_cert_store!\live" mkdir "!_imp_cert_store!\live"
    xcopy /E /I /Y "!APP_STAGE!\certs\live" "!_imp_cert_store!\live" >nul 2>&1
    for /d %%D in ("!_imp_cert_store!\live\*") do (
        attrib +R "%%~fD\fullchain.pem" >nul 2>&1
        attrib +R "%%~fD\privkey.pem" >nul 2>&1
    )
)

call "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" start "!JSON_FILE!"
echo [INFO] Imported state for '!APP_NAME!' from '!APP_STAGE!'.
exit /b 0

REM ## _write_jq_helpers
REM Writes temporary jq filter files for manifest database extraction and variable expansion.
:_write_jq_helpers
> "%~1" echo ((.databases // .infrastructure.databases) ^| if type == "object" then to_entries ^| map(.value + {name: (.value.name // .value.db_name // .key)}) elif type == "array" then map(. + {name: (.name // .db_name // .id)}) else [] end)[]?
> "%~2" echo (.engine // .type // "postgres") ^| ascii_downcase
> "%~3" echo reduce range(3) as $_ ($s; gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*):-(?<d>[^}]*)\\}"; if (env[.k] // "") == "" then .d else env[.k] end) ^| gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*)\\}"; env[.k] // ""))
exit /b 0

REM ## import_one_db
REM Restores a single PostgreSQL, DuckDB, or SQLite database entry from the staging directory.
:import_one_db
set "_eng=postgres"
set "_name=app_db"
set "_user=postgres"
set "_host=127.0.0.1"
set "_port=5432"
set "_pass="
set "_pass_env="
set "_path="
set "_DB_ENT_TMP=!_LS_TMP!\libscript_imp_ent_!RANDOM!_!RANDOM!.json"
> "!_DB_ENT_TMP!" echo.!db_entry!

for /f "usebackq delims=" %%e in (`jq -r -f "!_JQ_ENG_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "_eng=%%e"
for /f "usebackq delims=" %%n in (`jq -r --arg d "app_db" ".name // .db_name // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_name=%%n"
for /f "usebackq delims=" %%u in (`jq -r --arg d "postgres" ".user // .username // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_user=%%u"
for /f "usebackq delims=" %%h in (`jq -r --arg d "127.0.0.1" ".host // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_host=%%h"
for /f "usebackq delims=" %%P in (`jq -r --arg d "5432" ".port // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_port=%%P"
for /f "usebackq delims=" %%p in (`jq -r ".password // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "_pass=%%p"
for /f "usebackq delims=" %%k in (`jq -r ".password_env // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "_pass_env=%%k"
for /f "usebackq delims=" %%f in (`jq -r ".path // .file // .db_path // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "_path=%%f"
del /f /q "!_DB_ENT_TMP!" >nul 2>&1

if "!_pass!"=="" (
    if not "!_pass_env!"=="" (
        call set "_pass=%%!_pass_env!%%"
    )
)
if "!_pass!"=="" set "_pass=postgres"

if /i "!_eng!"=="postgres" (
    call :imp_pg
) else if /i "!_eng!"=="postgresql" (
    call :imp_pg
) else if /i "!_eng!"=="duckdb" (
    call :imp_file
) else if /i "!_eng!"=="sqlite" (
    call :imp_file
) else if /i "!_eng!"=="sqlite3" (
    call :imp_file
)
exit /b 0

REM ## imp_pg
REM Restores a PostgreSQL SQL dump into the target database on Windows.
:imp_pg
where psql >nul 2>&1
if errorlevel 1 exit /b 0
set "_sql_src="
if exist "!APP_STAGE!\postgres\!_name!.sql" set "_sql_src=!APP_STAGE!\postgres\!_name!.sql"
if "!_sql_src!"=="" if exist "!STAGE_DIR!\postgres\!_name!.sql" set "_sql_src=!STAGE_DIR!\postgres\!_name!.sql"
if "!_sql_src!"=="" exit /b 0
if exist "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_schema.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_schema.cmd" --engine postgres --host "!_host!" --port "!_port!" --admin-user postgres --admin-pass "!_pass!" --schema "!_name!" --user "!_user!" --password "!_pass!" >nul 2>&1
)
REM wincheck disable=CMD2013
set "PGPASSWORD=!_pass!"
echo [INFO] Importing PostgreSQL dump '!_sql_src!' into '!_name!'...
psql -h "!_host!" -p "!_port!" -U "!_user!" -d "!_name!" -f "!_sql_src!" >nul 2>&1
REM wincheck disable=CMD2013
set "PGPASSWORD="
exit /b 0

REM ## imp_file
REM Restores a DuckDB or SQLite database file from the staging directory to its configured path.
:imp_file
if "!_path!"=="" (
    set "_imp_def_m=%DATA_DISK_MOUNT%"
    if "!_imp_def_m!"=="" set "_imp_def_m=%DATA_MOUNT_DIR%"
    if "!_imp_def_m!"=="" set "_imp_def_m=/mnt/data"
    if exist "!_imp_def_m!" (
        set "_path=!_imp_def_m!\!_name!.!_eng!"
    ) else (
        set "_path=!MANIFEST_DIR!\data\!_name!.!_eng!"
    )
) else (
    for /f "usebackq delims=" %%x in (`jq -rn --arg s "!_path!" -f "!_JQ_VARS_FILE!" 2^>nul`) do set "_path=%%x"
    set "_path_win="
    if defined _path set "_path_win=!_path:/=\!"
    if defined _path_win (
        if not "!_path_win:~1,1!"==":" set "_path=!MANIFEST_DIR!\!_path_win!"
    )
)
for %%B in ("!_path!") do (
    set "_base_fn=%%~nxB"
    set "_parent_d=%%~dpB"
)
set "_src_f="
if exist "!APP_STAGE!\duckdb\!_base_fn!" set "_src_f=!APP_STAGE!\duckdb\!_base_fn!"
if "!_src_f!"=="" if exist "!STAGE_DIR!\duckdb\!_base_fn!" set "_src_f=!STAGE_DIR!\duckdb\!_base_fn!"
if not "!_src_f!"=="" (
    if not exist "!_parent_d!" mkdir "!_parent_d!"
    if exist "!_path!.wal" del /f /q "!_path!.wal" >nul 2>&1
    echo [INFO] Importing !_eng! file '!_src_f!' -^> '!_path!'...
    copy /y "!_src_f!" "!_path!" >nul
)
exit /b 0
