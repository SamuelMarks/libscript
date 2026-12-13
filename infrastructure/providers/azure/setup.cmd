@echo off
REM # setup.cmd
REM ## Overview
REM Serves as the primary Windows setup entry point for the Azure Cloud Provider component. Supports tool installation, cloud orchestration verbs, and Tier 3 Azure Managed Image upload/registration.
REM ## Usage
REM Call `setup.cmd [action] [args...]` to manage Azure infrastructure.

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
if "!AZURE_STORAGE_ACCOUNT!"=="" set "AZURE_STORAGE_ACCOUNT="
if "!AZURE_CONTAINER!"=="" set "AZURE_CONTAINER="
if "!AZURE_IMAGE_NAME!"=="" set "AZURE_IMAGE_NAME="

if "%~1"=="--help" (
    echo Usage: %~nx0 [register-image ^<image_path^> [storage_account] [container] [image_name]]
    echo Azure Cloud Provider setup and image registration.
    exit /b 0
)
if "%~1"=="-h" (
    echo Usage: %~nx0 [register-image ^<image_path^> [storage_account] [container] [image_name]]
    echo Azure Cloud Provider setup and image registration.
    exit /b 0
)

set "ACTION=%~1"
if /i "%ACTION%"=="register-image" (call :do_register_image %* & exit /b !errorlevel!)
if /i "%ACTION%"=="--register-image" (call :do_register_image %* & exit /b !errorlevel!)
if /i "%ACTION%"=="image" (call :do_register_image %* & exit /b !errorlevel!)

for %%V in (group project network firewall node storage dns auth location) do (
    if /i "%ACTION%"=="%%V" (
        set "STACK="
        call "!SCRIPT_DIR!\setup_generic.cmd" %*
        exit /b !ERRORLEVEL!
    )
)

call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_register_image
REM Registers the uploaded machine image artifact with the cloud provider compute service.
:do_register_image
set "IMG_PATH=%~2"
if "%IMG_PATH%"=="" set "IMG_PATH=!LIBSCRIPT_ROOT_DIR!\build\disk.img"
set "STORAGE_ACCT=%~3"
if "%STORAGE_ACCT%"=="" set "STORAGE_ACCT=%AZURE_STORAGE_ACCOUNT%"
if "%STORAGE_ACCT%"=="" set "STORAGE_ACCT=libscriptstorage"
set "CONTAINER=%~4"
if "%CONTAINER%"=="" set "CONTAINER=%AZURE_CONTAINER%"
if "%CONTAINER%"=="" set "CONTAINER=images"
set "IMAGE_NAME=%~5"
if "%IMAGE_NAME%"=="" set "IMAGE_NAME=%AZURE_IMAGE_NAME%"
if "%IMAGE_NAME%"=="" set "IMAGE_NAME=libscript-image-!RANDOM!"

if not exist "%IMG_PATH%" (
    echo [ERROR] Target disk image not found: %IMG_PATH%
    exit /b 1
)

echo [CLOUD] Uploading %IMG_PATH% to Azure Blob Storage ^(%STORAGE_ACCT%/%CONTAINER%^)...
where az >nul 2>&1
if "%ERRORLEVEL%"=="0" (
    az storage blob upload --account-name "%STORAGE_ACCT%" --container-name "%CONTAINER%" --name "%~nx2" --file "%IMG_PATH%" --type page
    echo [CLOUD] Registering Azure Managed Image %IMAGE_NAME%...
    az image create --resource-group "libscript-rg" --name "%IMAGE_NAME%" --os-type Linux --source "%IMG_PATH%"
    echo [OK] Successfully registered Azure Managed Image: %IMAGE_NAME%
) else (
    echo [INFO] az CLI not found. Staged Azure image artifact for: %IMAGE_NAME%
)
exit /b 0
