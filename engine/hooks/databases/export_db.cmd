@echo off
REM # export_db.cmd
REM ## Overview
REM Manifest-driven application state exporter for LibScript on Windows. Exports PostgreSQL dumps, DuckDB/SQLite files, and environment configuration files declared in `libscript.json` into a staging directory.
REM ## Usage
REM call engine\hooks\databases\export_db.cmd <libscript.json> <stage_dir>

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
if "!STAGE_DIR!"=="" set "STAGE_DIR=!_LS_TMP!\libscript_export_stage"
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
if not exist "!APP_STAGE!\postgres" mkdir "!APP_STAGE!\postgres"
if not exist "!APP_STAGE!\duckdb" mkdir "!APP_STAGE!\duckdb"
if not exist "!APP_STAGE!\config" mkdir "!APP_STAGE!\config"

if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" --hydrate "!JSON_FILE!"
)

set "_JQ_DBS_FILE=!_LS_TMP!\libscript_exp_dbs_!RANDOM!_!RANDOM!.jq"
set "_JQ_ENG_FILE=!_LS_TMP!\libscript_exp_eng_!RANDOM!_!RANDOM!.jq"
set "_JQ_VARS_FILE=!_LS_TMP!\libscript_exp_vars_!RANDOM!_!RANDOM!.jq"
call :_write_jq_helpers "!_JQ_DBS_FILE!" "!_JQ_ENG_FILE!" "!_JQ_VARS_FILE!"

for /f "usebackq delims=" %%i in (`jq -c -f "!_JQ_DBS_FILE!" "!JSON_FILE!" 2^>nul`) do (
    set "db_entry=%%i"
    call :export_one_db
)
del /f /q "!_JQ_DBS_FILE!" "!_JQ_ENG_FILE!" "!_JQ_VARS_FILE!" >nul 2>&1

if exist "!MANIFEST_DIR!\.env" copy /y "!MANIFEST_DIR!\.env" "!APP_STAGE!\config\env" >nul
if exist "!MANIFEST_DIR!\.env.secrets" copy /y "!MANIFEST_DIR!\.env.secrets" "!APP_STAGE!\config\env.secrets" >nul
if exist "!MANIFEST_DIR!\.env.libscript" copy /y "!MANIFEST_DIR!\.env.libscript" "!APP_STAGE!\config\env.libscript" >nul

set "_exp_cert_store=%CERT_STORE_DIR%"
if "!_exp_cert_store!"=="" (
    set "_exp_def_mount=%DATA_DISK_MOUNT%"
    if "!_exp_def_mount!"=="" set "_exp_def_mount=%DATA_MOUNT_DIR%"
    if "!_exp_def_mount!"=="" set "_exp_def_mount=/mnt/data"
    set "_exp_cert_store=!_exp_def_mount!/certs"
)
for /f "delims=" %%C in ('jq -r ".ingress.cert_store_dir // empty" "!JSON_FILE!" 2^>nul') do if not "%%C"=="" set "_exp_cert_store=%%C"
if exist "!_exp_cert_store!\live" (
    if not exist "!APP_STAGE!\certs\live" mkdir "!APP_STAGE!\certs\live"
    xcopy /E /I /Y "!_exp_cert_store!\live" "!APP_STAGE!\certs\live" >nul 2>&1
)

echo [INFO] Exported state for '!APP_NAME!' into '!APP_STAGE!'.
exit /b 0

REM ## _write_jq_helpers
REM Writes temporary jq filter files for manifest database extraction and variable expansion.
:_write_jq_helpers
> "%~1" echo ((.databases // .infrastructure.databases) ^| if type == "object" then to_entries ^| map(.value + {name: (.value.name // .value.db_name // .key)}) elif type == "array" then map(. + {name: (.name // .db_name // .id)}) else [] end)[]?
> "%~2" echo (.engine // .type // "postgres") ^| ascii_downcase
> "%~3" echo reduce range(3) as $_ ($s; gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*):-(?<d>[^}]*)\\}"; if (env[.k] // "") == "" then .d else env[.k] end) ^| gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*)\\}"; env[.k] // ""))
exit /b 0

REM ## export_one_db
REM Exports a single PostgreSQL, DuckDB, or SQLite database entry into the staging directory.
:export_one_db
set "_eng=postgres"
set "_name=app_db"
set "_user=postgres"
set "_host=127.0.0.1"
set "_port=5432"
set "_pass="
set "_pass_env="
set "_path="
set "_DB_ENT_TMP=!_LS_TMP!\libscript_exp_ent_!RANDOM!_!RANDOM!.json"
> "!_DB_ENT_TMP!" echo.!db_entry!

for /f "usebackq delims=" %%e in (`jq -r -f "!_JQ_ENG_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "_eng=%%e"
for /f "usebackq delims=" %%n in (`jq -r --arg d "app_db" ".name // .db_name // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_name=%%n"
for /f "usebackq delims=" %%u in (`jq -r --arg d "postgres" ".user // .username // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_user=%%u"
for /f "usebackq delims=" %%h in (`jq -r --arg d "127.0.0.1" ".host // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_host=%%h"
for /f "usebackq delims=" %%P in (`jq -r --arg d "5432" ".port // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_port=%%P"
for /f "usebackq delims=" %%p in (`jq -r ".password // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "_pass=%%p"
for /f "usebackq delims=" %%k in (`jq -r ".password_env // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "_pass_env=%%k"
for /f "usebackq delims=" %%f in (`jq -r ".path // .file // .db_path // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "_path=%%f"

if "!_pass!"=="" (
    if not "!_pass_env!"=="" (
        call set "_pass=%%!_pass_env!%%"
    )
)
if "!_pass!"=="" set "_pass=postgres"

if /i "!_eng!"=="postgres" (
    call :exp_pg
) else if /i "!_eng!"=="postgresql" (
    call :exp_pg
) else if /i "!_eng!"=="duckdb" (
    call :exp_file
) else if /i "!_eng!"=="sqlite" (
    call :exp_file
) else if /i "!_eng!"=="sqlite3" (
    call :exp_file
)
del /f /q "!_DB_ENT_TMP!" >nul 2>&1
exit /b 0

REM ## exp_pg
REM Dumps a PostgreSQL database into the staging postgres directory using pg_dump.
:exp_pg
where pg_dump >nul 2>&1
if errorlevel 1 exit /b 0
REM wincheck disable=CMD2013
set "PGPASSWORD=!_pass!"
echo [INFO] Exporting PostgreSQL database '!_name!' to '!APP_STAGE!\postgres\!_name!.sql'...
pg_dump -h "!_host!" -p "!_port!" -U "!_user!" --clean --if-exists --no-owner --no-privileges -f "!APP_STAGE!\postgres\!_name!.sql" "!_name!" 2>nul
if errorlevel 1 (
    for /f "usebackq delims=" %%L in (`jq -r ".legacy_names[]? // empty" "!_DB_ENT_TMP!" 2^>nul`) do (
        if not exist "!APP_STAGE!\postgres\!_name!.sql" (
            pg_dump -h "!_host!" -p "!_port!" -U "!_user!" --clean --if-exists --no-owner --no-privileges -f "!APP_STAGE!\postgres\!_name!.sql" "%%L" 2>nul
        )
    )
)
REM wincheck disable=CMD2013
set "PGPASSWORD="
exit /b 0

REM ## exp_file
REM Copies a DuckDB or SQLite database file into the staging duckdb directory.
:exp_file
if "!_path!"=="" (
    set "_exp_def_m=%DATA_DISK_MOUNT%"
    if "!_exp_def_m!"=="" set "_exp_def_m=%DATA_MOUNT_DIR%"
    if "!_exp_def_m!"=="" set "_exp_def_m=/mnt/data"
    if exist "!_exp_def_m!\!_name!.!_eng!" (
        set "_path=!_exp_def_m!\!_name!.!_eng!"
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
if not exist "!_path!" (
    for /f "usebackq delims=" %%F in (`jq -r ".fallback_paths[]? // empty" "!_DB_ENT_TMP!" 2^>nul`) do (
        if not exist "!_path!" (
            set "_fb=%%F"
            set "_fb_w="
            if defined _fb set "_fb_w=!_fb:/=\!"
            if defined _fb_w (
                if not "!_fb_w:~1,1!"==":" set "_fb_w=!MANIFEST_DIR!\!_fb_w!"
                if exist "!_fb_w!" set "_path=!_fb_w!"
            )
        )
    )
)
if exist "!_path!" (
    for %%B in ("!_path!") do set "_base_fn=%%~nxB"
    echo [INFO] Exporting !_eng! file '!_path!'...
    copy /y "!_path!" "!APP_STAGE!\duckdb\!_base_fn!" >nul
    if exist "!_path!.wal" (
        copy /y "!_path!.wal" "!APP_STAGE!\duckdb\!_base_fn!.wal" >nul
        where duckdb >nul 2>nul
        if not errorlevel 1 (
            duckdb "!APP_STAGE!\duckdb\!_base_fn!" -c "CHECKPOINT;" >nul 2>&1
        )
    )
)
exit /b 0
