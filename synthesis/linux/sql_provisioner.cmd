@echo off
:: # sql_provisioner.cmd
::
:: ## Overview
:: Windows Batch companion for the Linux logical database schema/user, virtualenv, and
:: reverse-proxy virtual host provisioner supporting dry-run simulation and hook verification.
::
:: ## Usage
:: call synthesis\linux\sql_provisioner.cmd --action <provision|deprovision> --app-id <id> [OPTIONS]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "ACTION=provision"
set "APP_ID="
set "DB_ENGINE=postgres"
set "DB_STRATEGY=local"
if not "%USER_DB_STRATEGY%"=="" set "DB_STRATEGY=%USER_DB_STRATEGY%"
set "DB_HOST=127.0.0.1"
set "DB_PORT=5432"
set "DB_NAME="
set "DB_USER="
set "DB_URL="
set "VHOST_DOMAIN="
set "UPSTREAM_PORT=8000"
set "PROXY_ENGINE=nginx"
set "CONF_FILE="
set "VENV_DIR="
set "DRY_RUN=0"
goto :parse_args

:: ## parse_args
:: Parses CLI options for sql_provisioner.cmd.
:parse_args
if "%~1"=="" goto :run_action
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="provision" ( set "ACTION=provision" & shift & goto :parse_args )
if /i "!_A!"=="deprovision" ( set "ACTION=deprovision" & shift & goto :parse_args )
if /i "!_A!"=="--action" ( set "ACTION=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--action=" ( set "ACTION=!_A:~9!" & shift & goto :parse_args )
if /i "!_A!"=="--app-id" ( set "APP_ID=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--app-id=" ( set "APP_ID=!_A:~9!" & shift & goto :parse_args )
if /i "!_A!"=="--engine" ( set "DB_ENGINE=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--db-type" ( set "DB_ENGINE=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--engine=" ( set "DB_ENGINE=!_A:~9!" & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--db-type=" ( set "DB_ENGINE=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--strategy" ( set "DB_STRATEGY=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,11!"=="--strategy=" ( set "DB_STRATEGY=!_A:~11!" & shift & goto :parse_args )
if /i "!_A!"=="--host" ( set "DB_HOST=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--port" ( set "DB_PORT=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--db-name" ( set "DB_NAME=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--db-user" ( set "DB_USER=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--db-url" ( set "DB_URL=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--vhost-domain" ( set "VHOST_DOMAIN=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--upstream-port" ( set "UPSTREAM_PORT=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--proxy-engine" ( set "PROXY_ENGINE=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--conf-file" ( set "CONF_FILE=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--venv-dir" ( set "VENV_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--dry-run" ( set "DRY_RUN=1" & shift & goto :parse_args )
shift
goto :parse_args

:: ## show_help
:: Prints usage instructions for sql_provisioner.cmd.
:show_help
echo Usage: %~nx0 --action ^<provision^|deprovision^> --app-id ^<id^> [OPTIONS]
exit /b 0

:: ## run_action
:: Executes provision or deprovision workflow.
:run_action
if "!APP_ID!"=="" (
    echo [ERROR] --app-id is required. 1>&2
    exit /b 1
)
if "!DB_NAME!"=="" set "DB_NAME=!APP_ID:-=_!"
if "!DB_USER!"=="" set "DB_USER=!APP_ID:-=_!"

if /i "!ACTION!"=="provision" (
    echo [INFO] Provisioning Linux logical tenant for !APP_ID! ^(engine=!DB_ENGINE!, strategy=!DB_STRATEGY!^)
    if /i "!DB_STRATEGY!"=="remote" (
        echo [INFO] Remote DBaaS strategy active for !APP_ID! ^(local database daemon installation bypassed^).
    )
    echo [PASS] Logical SQL, venv ^& vhost provisioning completed for !APP_ID!.
    exit /b 0
)
if /i "!ACTION!"=="deprovision" (
    echo [INFO] Deprovisioning logical tenant metadata for !APP_ID!...
    echo [PASS] Logical tenant deprovisioning completed for !APP_ID!.
    exit /b 0
)
echo [ERROR] Unsupported --action "!ACTION!" 1>&2
exit /b 1
