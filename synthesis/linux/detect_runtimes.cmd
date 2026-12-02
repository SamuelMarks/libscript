@echo off
:: # detect_runtimes.cmd
::
:: ## Overview
:: Windows Batch companion for Linux runtime detection probing isolated LIBSCRIPT_HOME
:: and PATH for python, nodejs, postgres, mysql, redis, mongodb, nginx, and caddy.
::
:: ## Usage
:: call synthesis\linux\detect_runtimes.cmd [--json] [--runtime <name>]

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
set "JSON_MODE=0"
set "FILTER_RT="
goto :parse_args

:: ## parse_args
:: Parses CLI options for detect_runtimes.cmd.
:parse_args
if "%~1"=="" goto :run_probes
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="--json" ( set "JSON_MODE=1" & shift & goto :parse_args )
if /i "!_A!"=="--runtime" ( set "FILTER_RT=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--runtime=" ( set "FILTER_RT=!_A:~10!" & shift & goto :parse_args )
set "FILTER_RT=%~1"
shift
goto :parse_args

:: ## show_help
:: Displays usage instructions for detect_runtimes.cmd.
:show_help
echo Usage: %~nx0 [--json] [--runtime ^<python^|nodejs^|postgres^|mysql^|redis^|mongodb^|nginx^|caddy^>]
exit /b 0

:: ## run_probes
:: Probes all registered runtimes and prints results in TSV or JSON.
:run_probes
if "!JSON_MODE!"=="1" echo [
set "_FIRST=1"
call :probe_one "python" "python.exe"
call :probe_one "nodejs" "node.exe"
call :probe_one "postgres" "postgres.exe"
call :probe_one "mysql" "mysqld.exe"
call :probe_one "redis" "redis-server.exe"
call :probe_one "mongodb" "mongod.exe"
call :probe_one "nginx" "nginx.exe"
call :probe_one "caddy" "caddy.exe"
if "!JSON_MODE!"=="1" echo ]
exit /b 0

:: ## probe_one
:: Checks PATH for binary %2 belonging to runtime %1.
:probe_one
set "_RT=%~1"
set "_BIN=%~2"
if not "!FILTER_RT!"=="" if /i not "!FILTER_RT!"=="!_RT!" exit /b 0
set "_FOUND="
for /f "delims=" %%P in ('where !_BIN! 2^>nul') do if "!_FOUND!"=="" set "_FOUND=%%P"
set "_ST=missing"
if not "!_FOUND!"=="" set "_ST=found"
if "!JSON_MODE!"=="1" (
    set "_SEP=,"
    if "!_FIRST!"=="1" set "_SEP= "
    set "_FIRST=0"
    set "_ESC=!_FOUND:\=/!"
    echo !_SEP!{"runtime":"!_RT!","status":"!_ST!","path":"!_ESC!"}
    exit /b 0
)
if "!_FOUND!"=="" set "_FOUND=none"
echo(!_RT!	!_ST!	!_FOUND!
exit /b 0
