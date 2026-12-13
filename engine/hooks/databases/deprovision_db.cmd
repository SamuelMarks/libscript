@echo off
REM # deprovision_db.cmd
REM ## Overview
REM Manifest-driven database deprovisioning engine for LibScript on Windows. Parses `.databases` and `.infrastructure.databases` from `libscript.json` and delegates schema/file removal to `engine\hooks\databases\deprovision_schema.cmd`.
REM ## Usage
REM call engine\hooks\databases\deprovision_db.cmd [libscript.json]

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

set "JSON_FILE=%~1"
if "!JSON_FILE!"=="" set "JSON_FILE=libscript.json"
if not exist "!JSON_FILE!" exit /b 0

for %%F in ("!JSON_FILE!") do set "MANIFEST_DIR=%%~dpF"
if defined MANIFEST_DIR (
    if "!MANIFEST_DIR:~-1!"=="\" set "MANIFEST_DIR=!MANIFEST_DIR:~0,-1!"
)

set "_JQ_DBS_FILE=!_LS_TMP!\libscript_deprov_dbs_!RANDOM!_!RANDOM!.jq"
set "_JQ_ENG_FILE=!_LS_TMP!\libscript_deprov_eng_!RANDOM!_!RANDOM!.jq"
call :_write_jq_dbs "!_JQ_DBS_FILE!"
> "!_JQ_ENG_FILE!" echo (.engine // .type // "postgres") ^| ascii_downcase

for /f "usebackq delims=" %%D in (`jq -c -f "!_JQ_DBS_FILE!" "!JSON_FILE!" 2^>nul`) do (
    set "db_entry=%%D"
    call :deprovision_single_db
)
del /f /q "!_JQ_DBS_FILE!" "!_JQ_ENG_FILE!" >nul 2>&1
exit /b 0

REM ## _write_jq_dbs
REM Writes the temporary jq filter extracting normalized database entries from libscript.json.
:_write_jq_dbs
> "%~1" echo ((.databases // .infrastructure.databases) ^| if type == "object" then to_entries ^| map(.value + {name: (.value.name // .value.db_name // .key)}) elif type == "array" then map(. + {name: (.name // .db_name // .id)}) else [] end)[]?
exit /b 0

REM ## deprovision_single_db
REM Deprovisions a single database entry extracted from libscript.json.
:deprovision_single_db
set "_eng=postgres"
set "_name=app_db"
set "_user=postgres"
set "_path="
set "_DB_ENT_TMP=!_LS_TMP!\libscript_deprov_ent_!RANDOM!_!RANDOM!.json"
> "!_DB_ENT_TMP!" echo.!db_entry!
for /f "usebackq delims=" %%E in (`jq -r -f "!_JQ_ENG_FILE!" "!_DB_ENT_TMP!" 2^>nul`) do set "_eng=%%E"
for /f "usebackq delims=" %%N in (`jq -r --arg d "app_db" ".name // .db_name // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_name=%%N"
for /f "usebackq delims=" %%U in (`jq -r --arg d "postgres" ".user // .username // $d" "!_DB_ENT_TMP!" 2^>nul`) do set "_user=%%U"
for /f "usebackq delims=" %%P in (`jq -r ".path // .file // .db_path // empty" "!_DB_ENT_TMP!" 2^>nul`) do set "_path=%%P"

if /i "!_eng!"=="duckdb" (
    if "!_path!"=="" (
        set "_dd_def_m=%DATA_DISK_MOUNT%"
        if "!_dd_def_m!"=="" set "_dd_def_m=%DATA_MOUNT_DIR%"
        if "!_dd_def_m!"=="" set "_dd_def_m=/mnt/data"
        if exist "!_dd_def_m!\!_name!.duckdb" (
            set "_path=!_dd_def_m!\!_name!.duckdb"
        ) else (
            set "_path=!MANIFEST_DIR!\data\!_name!.duckdb"
        )
    )
    set "STACK="
    call "!SCRIPT_DIR!\deprovision_schema.cmd" --engine duckdb --schema "!_path!" --user "!_user!"
    for /f "usebackq delims=" %%F in (`jq -r ".fallback_paths[]? // empty" "!_DB_ENT_TMP!" 2^>nul`) do (
        set "_fb_p=%%F"
        set "_fb_win="
        if defined _fb_p set "_fb_win=!_fb_p:/=\!"
        if defined _fb_win (
            if not "!_fb_win:~1,1!"==":" set "_fb_win=!MANIFEST_DIR!\!_fb_win!"
        )
        set "STACK="
        call "!SCRIPT_DIR!\deprovision_schema.cmd" --engine duckdb --schema "!_fb_win!" --user "!_user!"
    )
    del /f /q "!_DB_ENT_TMP!" >nul 2>&1
    exit /b 0
)
if /i "!_eng!"=="sqlite" (
    if "!_path!"=="" set "_path=!MANIFEST_DIR!\data\!_name!.sqlite"
    set "STACK="
    call "!SCRIPT_DIR!\deprovision_schema.cmd" --engine sqlite --schema "!_path!" --user "!_user!"
    del /f /q "!_DB_ENT_TMP!" >nul 2>&1
    exit /b 0
)
set "STACK="
call "!SCRIPT_DIR!\deprovision_schema.cmd" --engine "!_eng!" --schema "!_name!" --user "!_user!"
for /f "usebackq delims=" %%L in (`jq -r ".legacy_names[]? // empty" "!_DB_ENT_TMP!" 2^>nul`) do (
    set "STACK="
    call "!SCRIPT_DIR!\deprovision_schema.cmd" --engine "!_eng!" --schema "%%L" --user "!_user!"
)
del /f /q "!_DB_ENT_TMP!" >nul 2>&1
exit /b 0
