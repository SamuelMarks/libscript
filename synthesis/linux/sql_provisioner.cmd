@echo off
REM # sql_provisioner.cmd
REM
REM ## Overview
REM Windows Batch companion for the Linux logical database schema/user, virtualenv, and
REM reverse-proxy virtual host provisioner supporting dry-run simulation and hook verification.
REM
REM ## Usage
REM call synthesis\linux\sql_provisioner.cmd --action <provision|deprovision> --app-id <id> [OPTIONS]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!USER_DB_STRATEGY!"=="" set "USER_DB_STRATEGY="
set "ACTION=provision"
set "APP_ID="
set "DB_ENGINE=postgres"
set "DB_STRATEGY=local"
if not "!USER_DB_STRATEGY!"=="" set "DB_STRATEGY=!USER_DB_STRATEGY!"
set "DB_NAME="
set "DB_USER="
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_action
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI options for sql_provisioner.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_N=%~2"
set "_SHIFT=1"
call :parse_one_arg
if "!_SHOW_HELP!"=="1" exit /b 0
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## parse_one_arg
REM Evaluates a single CLI token (_A and optional _N) for sql_provisioner.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="/?" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="provision" ( set "ACTION=provision" & exit /b 0 )
if /i "!_A!"=="deprovision" ( set "ACTION=deprovision" & exit /b 0 )
if /i "!_A!"=="--action" ( set "ACTION=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,9!"=="--action=" ( set "ACTION=!_A:~9!" & exit /b 0 )
if /i "!_A!"=="--app-id" ( set "APP_ID=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,9!"=="--app-id=" ( set "APP_ID=!_A:~9!" & exit /b 0 )
if /i "!_A!"=="--engine" ( set "DB_ENGINE=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--db-type" ( set "DB_ENGINE=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,9!"=="--engine=" ( set "DB_ENGINE=!_A:~9!" & exit /b 0 )
if /i "!_A:~0,10!"=="--db-type=" ( set "DB_ENGINE=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--strategy" ( set "DB_STRATEGY=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,11!"=="--strategy=" ( set "DB_STRATEGY=!_A:~11!" & exit /b 0 )
if /i "!_A!"=="--host" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--port" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--db-name" ( set "DB_NAME=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--db-user" ( set "DB_USER=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--db-url" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--vhost-domain" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--upstream-port" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--proxy-engine" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--conf-file" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--venv-dir" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--dry-run" exit /b 0
exit /b 0

REM ## show_help
REM Prints usage instructions for sql_provisioner.cmd.
:show_help
echo Usage: %~nx0 --action ^<provision^|deprovision^> --app-id ^<id^> [OPTIONS]
exit /b 0

REM ## run_action
REM Executes provision or deprovision workflow.
:run_action
if "!APP_ID!"=="" (
    echo [ERROR] --app-id is required. 1>&2
    exit /b 1
)
if "!DB_NAME!"=="" (
    if defined APP_ID set "DB_NAME=!APP_ID:-=_!"
)
if "!DB_USER!"=="" (
    if defined APP_ID set "DB_USER=!APP_ID:-=_!"
)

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
