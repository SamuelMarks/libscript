@echo off
REM # cli.cmd
REM ## Overview
REM CLI interface for GCP Filestore instances on Windows.
REM ## Usage
REM libscript gcp-filestore [create|delete] <name> ## Operations - `create <name>`: Create a Filestore instance. - `delete <name>`: Delete a Filestore instance.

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
if "!GCP_PROJECT_ID!"=="" set "GCP_PROJECT_ID="
if "!FILESTORE_ZONE!"=="" set "FILESTORE_ZONE="
if "!LIBSCRIPT_TAG_ENABLE!"=="" set "LIBSCRIPT_TAG_ENABLE="
if "!LIBSCRIPT_TAG_KEY!"=="" set "LIBSCRIPT_TAG_KEY="
if "!LIBSCRIPT_TAG_VALUE!"=="" set "LIBSCRIPT_TAG_VALUE="

set "LOG_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\log.cmd"

set "ACTION=%~1"
set "INSTANCE_NAME=%~2"

if "%FILESTORE_TIER%"=="" set "FILESTORE_TIER=BASIC_HDD"
if "%FILESTORE_CAPACITY_GB%"=="" set "FILESTORE_CAPACITY_GB=1024"
if "%FILESTORE_NETWORK%"=="" set "FILESTORE_NETWORK=default"

set "PROJECT_FLAG="
if not "%GCP_PROJECT_ID%"=="" set "PROJECT_FLAG=--project=%GCP_PROJECT_ID%"

if "%ACTION%"=="--help" (
    echo Usage: gcp-filestore [create^|delete^|install^|test] ^<name^>
    exit /b 0
)
if "%ACTION%"=="-h" (
    echo Usage: gcp-filestore [create^|delete^|install^|test] ^<name^>
    exit /b 0
)
if "%ACTION%"=="/?" (
    echo Usage: gcp-filestore [create^|delete^|install^|test] ^<name^>
    exit /b 0
)
if "%ACTION%"=="install" (
    call "!SCRIPT_DIR!\setup.cmd" %*
    exit /b !errorlevel!
)
if "%ACTION%"=="test" (
    call "!SCRIPT_DIR!\test.cmd" %*
    exit /b !errorlevel!
)
for %%V in (logs status use env ls ls-remote download uninstall install-service uninstall-service which exec run) do (
    if /i "%ACTION%"=="%%V" (
        echo [ERROR] Action '%%V' requires capability 'versioned-artifact' or 'service-daemon' ^(gcp-filestore capabilities: ["cloud-operator"]^). >&2
        exit /b 1
    )
)
if "%ACTION%"=="create" (call :create & exit /b !errorlevel!)
if "%ACTION%"=="delete" (call :delete & exit /b !errorlevel!)

call "!LOG_CMD!" :log_error "Unknown action: %ACTION%"
exit /b 1

REM ## create
REM Creates and provisions the requested cloud or storage resource.
:create
if "%INSTANCE_NAME%"=="" (
    call "!LOG_CMD!" :log_error "Usage: filestore create <name>"
    exit /b 1
)
call "!LOG_CMD!" :log_info "Creating GCP Filestore %INSTANCE_NAME% in %FILESTORE_ZONE%..."

set "TAGS_ARG="
if exist "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" :init
    if "!LIBSCRIPT_TAG_ENABLE!"=="true" (
        set "TAGS_ARG=--labels=!LIBSCRIPT_TAG_KEY!=!LIBSCRIPT_TAG_VALUE!"
    )
)

gcloud filestore instances describe "%INSTANCE_NAME%" --zone="%FILESTORE_ZONE%" %PROJECT_FLAG% >nul 2>&1
if "%errorlevel%" equ "0" (
    call "!LOG_CMD!" :log_info "Filestore '%INSTANCE_NAME%' already exists in %FILESTORE_ZONE%."
) else (
    gcloud filestore instances create "%INSTANCE_NAME%" --zone="%FILESTORE_ZONE%" --tier="%FILESTORE_TIER%" --file-share="name=vol1,capacity=%FILESTORE_CAPACITY_GB%GB" --network="name=%FILESTORE_NETWORK%" %PROJECT_FLAG% %TAGS_ARG%
)
exit /b 0

REM ## delete
REM Deletes the specified cloud or storage resource.
:delete
if "%INSTANCE_NAME%"=="" (
    call "!LOG_CMD!" :log_error "Usage: filestore delete <name>"
    exit /b 1
)
if exist "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" :libscript_verify_managed gcp filestore "%INSTANCE_NAME%" "%FILESTORE_ZONE%"
    if errorlevel 1 exit /b 1
)
call "!LOG_CMD!" :log_info "Deleting GCP Filestore %INSTANCE_NAME% in %FILESTORE_ZONE%..."
gcloud filestore instances describe "%INSTANCE_NAME%" --zone="%FILESTORE_ZONE%" %PROJECT_FLAG% >nul 2>&1
if "%errorlevel%" equ "0" (
    gcloud filestore instances delete "%INSTANCE_NAME%" --zone="%FILESTORE_ZONE%" --quiet %PROJECT_FLAG%
) else (
    call "!LOG_CMD!" :log_info "Filestore '%INSTANCE_NAME%' already deleted or not found."
)
exit /b 0
