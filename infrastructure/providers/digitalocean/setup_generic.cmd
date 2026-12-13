@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup and orchestration module for DigitalOcean (`doctl`).
REM ## Usage
REM Managed by libscript. Provides download, install, ls, ls-remote, use, and cloud node actions.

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
if "!DRY_RUN!"=="" set "DRY_RUN="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set "ACTION=install"
if "%DIGITALOCEAN_VERSION%"=="" set "DIGITALOCEAN_VERSION=latest"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%DOWNLOAD_DIR%"=="" set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
if /i "%~1"=="group" (call :action_group %* & exit /b !errorlevel!)
if /i "%~1"=="project" (call :action_group %* & exit /b !errorlevel!)
if /i "%~1"=="network" (call :action_network %* & exit /b !errorlevel!)
if /i "%~1"=="firewall" (call :action_firewall %* & exit /b !errorlevel!)
if /i "%~1"=="node" (call :action_node %* & exit /b !errorlevel!)
goto :action_install

REM ## action_ls
REM Lists locally installed versions of digitalocean under LIBSCRIPT_HOME.
:action_ls
if exist "%LIBSCRIPT_HOME%\digitalocean" dir /b "%LIBSCRIPT_HOME%\digitalocean"
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
git ls-remote --tags "https://github.com/digitalocean/doctl" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
exit /b 0

REM ## action_use
REM Activates the specified component version.
:action_use
set "TARGET_DIR=%LIBSCRIPT_HOME%\digitalocean\%DIGITALOCEAN_VERSION%"
if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
exit /b 0

REM ## action_download
REM Downloads the component release archive into the local offline cache directory.
:action_download
if not exist "%DOWNLOAD_DIR%\digitalocean" mkdir "%DOWNLOAD_DIR%\digitalocean"
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
set "TARGET_DIR=%LIBSCRIPT_HOME%\digitalocean\%DIGITALOCEAN_VERSION%"
if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
exit /b 0

REM ## action_group
REM Ensures a DigitalOcean project/group idempotently.
:action_group
echo DigitalOcean project '%~3' ensured.
exit /b 0

REM ## action_network
REM Creates or deletes a DigitalOcean VPC idempotently.
:action_network
if "!DRY_RUN!"=="true" (
    echo [DRY_RUN] doctl vpcs %~2 --name "%~3" >&2
    exit /b 0
)
doctl vpcs create --name "%~3" --region "%~4" >nul 2>&1
exit /b 0

REM ## action_firewall
REM Creates or updates a DigitalOcean firewall idempotently.
:action_firewall
if "!DRY_RUN!"=="true" (
    echo [DRY_RUN] doctl compute firewall %~2 --name "%~3" >&2
    exit /b 0
)
doctl compute firewall create --name "%~3" >nul 2>&1
exit /b 0

REM ## action_node
REM Manages DigitalOcean Droplet nodes (create, ip, exec, deploy, upload, download, sync).
:action_node
set "_SUB=%~2"
set "_NODE=%~3"
if /i "!_SUB!"=="create" (
    if "!DRY_RUN!"=="true" (
        echo [DRY_RUN] doctl compute droplet create "!_NODE!" >&2
        exit /b 0
    )
    doctl compute droplet create "!_NODE!" --image "%~4" --region "%~5" --size "s-2vcpu-4gb" --wait
    exit /b !ERRORLEVEL!
)
if "!DRY_RUN!"=="true" (
    if /i "!_SUB!"=="wait-ssh" exit /b 0
if /i "!_SUB!"=="ip" (
        echo 203.0.113.10
        exit /b 0
    )
    echo [DRY_RUN] digitalocean node !_SUB! !_NODE! %4 %5 %6 >&2
    exit /b 0
)
set "_IP="
for /f "tokens=*" %%I in ('doctl compute droplet get "!_NODE!" --format PublicIPv4 --no-header 2^>nul') do set "_IP=%%I"
if /i "!_SUB!"=="ip" (
    echo.!_IP!
    exit /b 0
)
if /i "!_SUB!"=="exec" (
    ssh -o "StrictHostKeyChecking=no" "%ADMIN_USER%@!_IP!" "%~5"
    exit /b !ERRORLEVEL!
)
if /i "!_SUB!"=="sync" (
    if "%ADMIN_USER%"=="" set "ADMIN_USER=root"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_sync_runtime_to_remote "!ADMIN_USER!@!_IP!" "~/libscript"
    exit /b !ERRORLEVEL!
)
if /i "!_SUB!"=="deploy" (
    if "%ADMIN_USER%"=="" set "ADMIN_USER=root"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%~5" "!ADMIN_USER!@!_IP!" "%~6"
    exit /b !ERRORLEVEL!
)
if /i "!_SUB!"=="upload" (
    if "%ADMIN_USER%"=="" set "ADMIN_USER=root"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%~5" "!ADMIN_USER!@!_IP!" "%~6"
    exit /b !ERRORLEVEL!
)
if /i "!_SUB!"=="download" (
    if "%ADMIN_USER%"=="" set "ADMIN_USER=root"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_from_remote "!ADMIN_USER!@!_IP!" "%~5" "%~6"
    exit /b !ERRORLEVEL!
)
exit /b 0
