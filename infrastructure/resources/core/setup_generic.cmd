@echo off
REM # setup.cmd
REM ## Overview
REM Action dispatcher for cloud core on Windows.
REM ## Usage
REM Handles sub-actions (`list-managed`, `status`, `diff`, `backup`, `restore`) by delegating to dedicated scripts.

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

set "action=%ACTION%"

if /i "%action%"=="list-managed" (call :handle_list_managed & exit /b !errorlevel!)
if /i "%action%"=="status" (call :handle_list_managed & exit /b !errorlevel!)
if /i "%action%"=="diff" (call :handle_diff & exit /b !errorlevel!)
if /i "%action%"=="backup" (
    call "!SCRIPT_DIR!\backup_cloud.cmd" %*
    exit /b !ERRORLEVEL!
)
if /i "%action%"=="restore" (
    call "!SCRIPT_DIR!\restore_cloud.cmd" %*
    exit /b !ERRORLEVEL!
)
if /i "%action%"=="dashboard" (
    call "!SCRIPT_DIR!\dashboard.cmd" dashboard %*
    exit /b !ERRORLEVEL!
)
if /i "%action%"=="cost" (
    call "!SCRIPT_DIR!\dashboard.cmd" cost %*
    exit /b !ERRORLEVEL!
)
if /i "%action%"=="usage" (
    call "!SCRIPT_DIR!\dashboard.cmd" usage %*
    exit /b !ERRORLEVEL!
)
if /i "%action%"=="logs-aggregate" (
    call "!SCRIPT_DIR!\dashboard.cmd" logs-aggregate %*
    exit /b !ERRORLEVEL!
)
if /i "%action%"=="aws" (call :route_provider %* & exit /b !errorlevel!)
if /i "%action%"=="azure" (call :route_provider %* & exit /b !errorlevel!)
if /i "%action%"=="gcp" (call :route_provider %* & exit /b !errorlevel!)
if /i "%action%"=="hetzner" (call :route_provider %* & exit /b !errorlevel!)
if /i "%action%"=="proxmox" (call :route_provider %* & exit /b !errorlevel!)
if /i "%action%"=="digitalocean" (call :route_provider %* & exit /b !errorlevel!)
if /i "%action%"=="linode" (call :route_provider %* & exit /b !errorlevel!)
if /i "%action%"=="vultr" (call :route_provider %* & exit /b !errorlevel!)
if /i "%action%"=="storage" (call :route_storage %* & exit /b !errorlevel!)

REM Default behavior (no-op)
goto :eof

REM ## route_storage
REM Dispatches cloud storage commands to infrastructure\resources\storage\cli.cmd.
:route_storage
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\storage\cli.cmd" %*
exit /b %errorlevel%

REM ## route_provider
REM Dispatches cloud provider commands to the corresponding provider cli.cmd.
:route_provider
if /i "%~1"=="storage" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_CLOUD=%action%"
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\storage\cli.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
set "CLI_PATH=!LIBSCRIPT_ROOT_DIR!\infrastructure\providers\%action%\cli.cmd"
if not exist "%CLI_PATH%" (
    echo Error: Provider %action% not supported or installed. 1>&2
    exit /b 1
)
call "%CLI_PATH%" %*
exit /b %errorlevel%

REM ## handle_diff
REM Computes and displays differences between desired topology configuration and live cloud state.
:handle_diff
echo Comparing local .libscript_state.json with cloud provider reality...
if not exist ".libscript_state.json" (
    echo No local .libscript_state.json found. All discovered resources are untracked.
)
echo --- AWS Drift
echo AWS Diff Placeholder
echo --- Azure Drift
echo Azure Diff Placeholder
echo --- GCP Drift
echo GCP Diff Placeholder
exit /b 0

REM ## handle_list_managed
REM Queries the active cloud provider and lists all resources tagged as LibScript-managed.
:handle_list_managed
echo --- AWS Resources
where aws >nul 2>&1
if not errorlevel 1 (
    echo AWS Managed Resource Listing Placeholder
)
echo --- Azure Resources
where az >nul 2>&1
if not errorlevel 1 (
    echo Azure Managed Resource Listing Placeholder
)
echo --- GCP Resources
where gcloud >nul 2>&1
if not errorlevel 1 (
    echo GCP Managed Resource Listing Placeholder
)
exit /b 0
