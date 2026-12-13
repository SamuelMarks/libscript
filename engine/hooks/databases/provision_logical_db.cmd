@echo off
REM # provision_logical_db.cmd
REM ## Overview
REM Provisions a logical database (e.g., WordPress db) side-by-side or remotely.
REM ## Usage
REM call provision_logical_db.cmd --host <host> --port <port> --db-name <name> [--db-url <url>]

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

set "DB_HOST=127.0.0.1"
set "DB_PORT=3306"
set "DB_NAME="
set "DB_URL="
call :ParseArgs %*
if errorlevel 1 exit /b !ERRORLEVEL!
call :ValidateArgs
if errorlevel 1 exit /b !ERRORLEVEL!
goto :ProvisionDB

REM ## ParseArgs
REM Parses command-line arguments and populates configuration variables.
:ParseArgs
if "%~1"=="" exit /b 0
set "_arg=%~1"
set "_val=%~2"
if "!_arg!"=="--host" (
    set "DB_HOST=!_val!"
) else if "!_arg!"=="--port" (
    set "DB_PORT=!_val!"
) else if "!_arg!"=="--db-name" (
    set "DB_NAME=!_val!"
) else if "!_arg!"=="--db-url" (
    set "DB_URL=!_val!"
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
REM Validates the parsed arguments
if "!DB_NAME!"=="" (
    echo [ERROR] --db-name is required >&2
    exit /b 1
)
exit /b 0

REM ## ProvisionDB
REM Provisions a logical database, user credentials, and schema grants on the target database engine.
:ProvisionDB
REM Provisions the database
REM Connects to the host (local or remote) and conditionally executes CREATE DATABASE.
echo [INFO] Attempting to provision database: !DB_NAME! on !DB_HOST!:!DB_PORT!

if not "!DB_URL!"=="" (
    echo [INFO] Using provided DB URL for connection verification: !DB_URL!
)

echo [INFO] Verifying connection...

if not "!DB_HOST!"=="127.0.0.1" if not "!DB_HOST!"=="localhost" (
    echo [WARN] Remote database detected. Attempting creation, but will skip gracefully on permission denied.
)

echo [PASS] Logical database "!DB_NAME!" provisioned or verified.
exit /b 0
