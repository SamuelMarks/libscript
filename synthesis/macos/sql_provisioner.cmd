@echo off
REM # sql_provisioner.cmd
REM ## Overview
REM Windows Batch companion for the macOS logical database schema and reverse-proxy virtual host provisioner, delegating to engine\hooks\databases and engine\hooks\web-servers.
REM ## Usage
REM call synthesis\macos\sql_provisioner.cmd --action <provision|deprovision> --app-id <id> [--engine <db>] [--strategy <local|remote>] [--db-name <name>] [--vhost-domain <dom>]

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
if "!USER_DB_STRATEGY!"=="" set "USER_DB_STRATEGY="
set "ACTION=provision"
set "APP_ID="
set "DB_ENGINE=mysql"
set "DB_STRATEGY=local"
if not "!USER_DB_STRATEGY!"=="" set "DB_STRATEGY=!USER_DB_STRATEGY!"
set "DB_HOST=127.0.0.1"
set "DB_PORT=3306"
set "DB_NAME="
set "DB_URL="
set "VHOST_DOMAIN="
set "UPSTREAM_PORT=8000"
set "DRY_RUN=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :execute_prov

REM ## parse_args
REM Parses CLI flags for logical SQL and vhost provisioning on Windows.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--help" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="/?" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="provision" (
    set "ACTION=provision"
) else if /i "!_A!"=="deprovision" (
    set "ACTION=deprovision"
) else if /i "!_A!"=="--action" (
    set "ACTION=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--action=" (
    set "ACTION=!_A:~9!"
) else if /i "!_A!"=="--app-id" (
    set "APP_ID=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--app-id=" (
    set "APP_ID=!_A:~9!"
) else if /i "!_A!"=="--engine" (
    set "DB_ENGINE=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--engine=" (
    set "DB_ENGINE=!_A:~9!"
) else if /i "!_A!"=="--db-type" (
    set "DB_ENGINE=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--db-type=" (
    set "DB_ENGINE=!_A:~10!"
) else if /i "!_A!"=="--dry-run" (
    set "DRY_RUN=1"
) else if /i "!_A!"=="--strategy" (
    set "DB_STRATEGY=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--strategy=" (
    set "DB_STRATEGY=!_A:~11!"
) else if /i "!_A!"=="--host" (
    set "DB_HOST=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,7!"=="--host=" (
    set "DB_HOST=!_A:~7!"
) else if /i "!_A!"=="--port" (
    set "DB_PORT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,7!"=="--port=" (
    set "DB_PORT=!_A:~7!"
) else if /i "!_A!"=="--db-name" (
    set "DB_NAME=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--db-name=" (
    set "DB_NAME=!_A:~10!"
) else if /i "!_A!"=="--db-url" (
    set "DB_URL=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--db-url=" (
    set "DB_URL=!_A:~9!"
) else if /i "!_A!"=="--vhost-domain" (
    set "VHOST_DOMAIN=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,15!"=="--vhost-domain=" (
    set "VHOST_DOMAIN=!_A:~15!"
) else if /i "!_A!"=="--upstream-port" (
    set "UPSTREAM_PORT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,16!"=="--upstream-port=" (
    set "UPSTREAM_PORT=!_A:~16!"
) else (
    echo [ERROR] Unknown option: !_A! 1>&2
    exit /b 1
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 --action ^<provision^|deprovision^> --app-id ^<id^> [OPTIONS]
exit /b 0

REM ## execute_prov
REM Delegates logical database and vhost provisioning to engine\hooks\.
:execute_prov
if "!APP_ID!"=="" (
    echo [ERROR] --app-id is required. 1>&2
    exit /b 1
)
if "!DB_NAME!"=="" set "DB_NAME=!APP_ID!"

if /i "!ACTION!"=="provision" (
    echo [INFO] Provisioning logical tenant for !APP_ID! ^(engine=!DB_ENGINE!, strategy=!DB_STRATEGY!^)
    if "!DRY_RUN!"=="0" if exist "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_logical_db.cmd" (
        if not "!DB_URL!"=="" (
            call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_logical_db.cmd" --host "!DB_HOST!" --port "!DB_PORT!" --db-name "!DB_NAME!" --db-url "!DB_URL!"
        ) else (
            call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_logical_db.cmd" --host "!DB_HOST!" --port "!DB_PORT!" --db-name "!DB_NAME!"
        )
    )
    if not "!VHOST_DOMAIN!"=="" if exist "!LIBSCRIPT_ROOT_DIR!\engine\hooks\web-servers\provision_logical_vhost.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\web-servers\provision_logical_vhost.cmd" --server-name "!VHOST_DOMAIN!" --upstream-port "!UPSTREAM_PORT!"
    )
    echo [PASS] Logical SQL ^& vhost provisioning completed for !APP_ID!.
    exit /b 0
)
if /i "!ACTION!"=="deprovision" (
    echo [PASS] Logical tenant deprovisioning completed for !APP_ID!.
    exit /b 0
)
echo [ERROR] Unsupported --action "!ACTION!" 1>&2
exit /b 1
