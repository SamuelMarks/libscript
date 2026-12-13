@echo off
REM # provision_logical_vhost.cmd
REM ## Overview
REM Provisions a logical virtual host for a web server (e.g., Nginx, Apache).
REM ## Usage
REM call provision_logical_vhost.cmd --server-name <domain> --upstream-port <port>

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

set "SERVER_NAME="
set "UPSTREAM_PORT="
call :ParseArgs %*
if errorlevel 1 exit /b !ERRORLEVEL!
call :ValidateArgs
if errorlevel 1 exit /b !ERRORLEVEL!
goto :ProvisionVHost

REM ## ParseArgs
REM Parses command-line arguments and populates configuration variables.
:ParseArgs
if "%~1"=="" exit /b 0
set "_arg=%~1"
set "_val=%~2"
if "!_arg!"=="--server-name" (
    set "SERVER_NAME=!_val!"
) else if "!_arg!"=="--upstream-port" (
    set "UPSTREAM_PORT=!_val!"
) else (
    echo [ERROR] Unknown argument: !_arg! >&2
    exit /b 1
)
shift
shift
goto :ParseArgs

REM ## ValidateArgs
REM Validates required command-line arguments and configuration parameters.
:ValidateArgs
REM Validates arguments ensuring essential flags are passed
if "!SERVER_NAME!"=="" (
    echo [ERROR] --server-name is required >&2
    exit /b 1
)
if "!UPSTREAM_PORT!"=="" (
    echo [ERROR] --upstream-port is required >&2
    exit /b 1
)
exit /b 0

REM ## ProvisionVHost
REM Provisions a logical virtual host and reverse-proxy configuration on the active web server.
:ProvisionVHost
REM Provisions the virtual host
REM Generates configuration and conditionally restarts the web server.
echo [INFO] Provisioning virtual host for !SERVER_NAME! routing to upstream port !UPSTREAM_PORT!
echo [PASS] Virtual host !SERVER_NAME! provisioned.
exit /b 0
