@echo off
REM # preflight.cmd
REM
REM ## Overview
REM Pre-flight checker to verify native cloud CLI (aws, gcloud, az) installations and authentication status on Windows.
REM
REM ## Usage
REM call "%~dp0preflight.cmd" :libscript_check_preflight aws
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

goto :%1

REM ## libscript_check_preflight
REM Verifies required cloud CLI tools, credentials, and network reachability before deployment.
:libscript_check_preflight
set "provider=%~2"
if "%provider%"=="" (
    echo Error: Provider not specified for pre-flight check. >&2
    exit /b 1
)

if "%provider%"=="aws" (
    where aws >nul 2>nul
    if errorlevel 1 (
        echo Error: 'aws' CLI is not installed or not in PATH. >&2
        exit /b 1
    )
    aws sts get-caller-identity >nul 2>nul
    if errorlevel 1 (
        echo Error: AWS CLI is not authenticated. Please run 'aws configure'. >&2
        exit /b 1
    )
) else if "%provider%"=="gcp" (
    where gcloud >nul 2>nul
    if errorlevel 1 (
        echo Error: 'gcloud' CLI is not installed or not in PATH. >&2
        exit /b 1
    )
    gcloud auth print-access-token >nul 2>nul
    if errorlevel 1 (
        echo Error: GCP CLI is not authenticated. Please run 'gcloud auth login'. >&2
        exit /b 1
    )
) else if "%provider%"=="azure" (
    where az >nul 2>nul
    if errorlevel 1 (
        echo Error: Azure CLI ^('az'^) is not installed. Run 'libscript install azure'. >&2
        exit /b 1
    )
    az account show >nul 2>nul
    if errorlevel 1 (
        echo Error: Azure CLI is not authenticated. Please run 'az login'. >&2
        exit /b 1
    )
) else if "%provider%"=="digitalocean" (
    where doctl >nul 2>nul
    if errorlevel 1 (
        echo Error: DigitalOcean CLI ^('doctl'^) is not installed. Run 'libscript install digitalocean'. >&2
        exit /b 1
    )
    doctl account get >nul 2>nul
    if errorlevel 1 (
        echo Error: DigitalOcean CLI is not authenticated. Please run 'doctl auth init'. >&2
        exit /b 1
    )
) else if "%provider%"=="linode" (
    where linode-cli >nul 2>nul
    if errorlevel 1 (
        echo Error: Linode CLI ^('linode-cli'^) is not installed. Run 'libscript install linode'. >&2
        exit /b 1
    )
    linode-cli account view >nul 2>nul
    if errorlevel 1 (
        echo Error: Linode CLI is not authenticated. Please run 'linode-cli configure'. >&2
        exit /b 1
    )
) else if "%provider%"=="vultr" (
    where vultr-cli >nul 2>nul
    if errorlevel 1 (
        echo Error: Vultr CLI ^('vultr-cli'^) is not installed. Run 'libscript install vultr'. >&2
        exit /b 1
    )
    vultr-cli account >nul 2>nul
    if errorlevel 1 (
        echo Error: Vultr CLI is not authenticated. Please set VULTR_API_KEY. >&2
        exit /b 1
    )
) else if "%provider%"=="oci" (
    where oci >nul 2>nul
    if errorlevel 1 (
        echo Error: Oracle Cloud CLI ^('oci'^) is not installed. Run 'libscript install oci'. >&2
        exit /b 1
    )
    oci iam region list >nul 2>nul
    if errorlevel 1 (
        echo Error: Oracle Cloud CLI is not authenticated. Please run 'oci setup config'. >&2
        exit /b 1
    )
) else if "%provider%"=="ovh" (
    where ovhcloud >nul 2>nul
    if errorlevel 1 (
        echo Error: OVHcloud CLI ^('ovhcloud'^) is not installed. Run 'libscript install ovh'. >&2
        exit /b 1
    )
    ovhcloud account info >nul 2>nul
    if errorlevel 1 (
        echo Error: OVHcloud CLI is not authenticated. Please run 'ovhcloud login'. >&2
        exit /b 1
    )
) else (
    echo Error: Unknown provider '%provider%' for pre-flight check. >&2
    exit /b 1
)

exit /b 0
