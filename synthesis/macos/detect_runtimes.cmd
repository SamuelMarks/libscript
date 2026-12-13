@echo off
REM # detect_runtimes.cmd
REM
REM ## Overview
REM Windows Batch companion for macOS runtime detection, reporting JSON or tabular status and provenance source across local/cross-OS prefixes.
REM
REM ## Usage
REM call synthesis\macos\detect_runtimes.cmd [--json] [--runtime <name>]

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
set "JSON_MODE=0"
set "FILTER_RT="
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_probe

REM ## parse_args
REM Parses CLI flags for cross-OS runtime detection.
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
) else if /i "!_A!"=="--json" (
    set "JSON_MODE=1"
) else if /i "!_A!"=="--runtime" (
    set "FILTER_RT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--runtime=" (
    set "FILTER_RT=!_A:~10!"
) else (
    set "FILTER_RT=%~1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 [--json] [--runtime ^<python^|nodejs^|go^|rust^|mysql^|mariadb^|postgres^|redis^|valkey^|mongodb^|meilisearch^|rabbitmq^|memcached^|nginx^|caddy^|httpd^>]
exit /b 0

REM ## run_probe
REM Probes standard runtime binaries and prints tabular or JSON output.
:run_probe
if "!JSON_MODE!"=="1" echo [
call :probe_item "python" "python.exe" ","
call :probe_item "nodejs" "node.exe" ","
call :probe_item "go" "go.exe" ","
call :probe_item "rust" "rustc.exe" ","
call :probe_item "mysql" "mysqld.exe" ","
call :probe_item "mariadb" "mariadbd.exe" ","
call :probe_item "postgres" "postgres.exe" ","
call :probe_item "redis" "redis-server.exe" ","
call :probe_item "valkey" "valkey-server.exe" ","
call :probe_item "mongodb" "mongod.exe" ","
call :probe_item "meilisearch" "meilisearch.exe" ","
call :probe_item "rabbitmq" "rabbitmq-server.bat" ","
call :probe_item "memcached" "memcached.exe" ","
call :probe_item "nginx" "nginx.exe" ","
call :probe_item "caddy" "caddy.exe" ","
call :probe_item "httpd" "httpd.exe" ""
if "!JSON_MODE!"=="1" echo ]
exit /b 0

REM ## probe_item
REM Checks PATH for binary %2 belonging to runtime %1 and emits provenance source.
:probe_item
set "_R=%~1"
set "_B=%~2"
set "_SEP=%~3"
if not "!FILTER_RT!"=="" if /i not "!FILTER_RT!"=="!_R!" exit /b 0
set "_P="
for /f "delims=" %%X in ('where !_B! 2^>nul') do if "!_P!"=="" set "_P=%%X"
set "_ST=missing"
set "_SRC=none"
if defined _P (
    set "_ST=found"
    set "_SRC=system"
    if /i not "!_P:.libscript=!"=="!_P!" set "_SRC=libscript"
)
if not "!FILTER_RT!"=="" set "_SEP="
if "!JSON_MODE!"=="1" (
    set "_PJ="
    if defined _P set "_PJ=!_P:\=\\!"
    echo   {"runtime":"!_R!","status":"!_ST!","source":"!_SRC!","path":"!_PJ!"}!_SEP!
    exit /b 0
)
echo(!_R!	!_ST!	!_P!	!_SRC!
exit /b 0
