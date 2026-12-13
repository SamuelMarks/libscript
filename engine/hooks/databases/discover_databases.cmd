@echo off
REM # discover_databases.cmd
REM
REM ## Overview
REM Discovers active database instances on Windows.
REM Uses engine\common\service.cmd and netstat for probing.
REM
REM ## Usage
REM   call discover_databases.cmd [--json | --eval | --check --engine <type>]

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

set "MODE=eval"
set "TARGET_ENGINE="
call :parse_args %*
goto :run_discovery

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_arg=%~1"
set "_val=%~2"
set "_shifts=1"
if "!_arg!"=="--json" (
    set "MODE=json"
) else if "!_arg!"=="--eval" (
    set "MODE=eval"
) else if "!_arg!"=="--check" (
    set "MODE=check"
) else if "!_arg!"=="--engine" (
    set "TARGET_ENGINE=!_val!"
    set "_shifts=2"
)
shift
if "!_shifts!"=="2" shift
goto :parse_args

REM ## run_discovery
REM Scans local ports and service registries for running database instances.
:run_discovery
set "FOUND_MYSQL=0"
set "FOUND_PG=0"
set "FOUND_MONGO=0"
set "FOUND_REDIS=0"

REM ## TCP Port Probing via netstat
netstat -an | findstr "LISTENING" | findstr /C:":3306 " >nul && set "FOUND_MYSQL=1"
netstat -an | findstr "LISTENING" | findstr /C:":5432 " >nul && set "FOUND_PG=1"
netstat -an | findstr "LISTENING" | findstr /C:":27017 " >nul && set "FOUND_MONGO=1"
netstat -an | findstr "LISTENING" | findstr /C:":6379 " >nul && set "FOUND_REDIS=1"

REM ## Service Probing via engine\common\service.cmd
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" is-active MySQL80 >nul 2>&1 && set "FOUND_MYSQL=1"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" is-active PostgreSQL >nul 2>&1 && set "FOUND_PG=1"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" is-active MongoDB >nul 2>&1 && set "FOUND_MONGO=1"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" is-active Redis >nul 2>&1 && set "FOUND_REDIS=1"

if "%MODE%"=="check" (
    if "%TARGET_ENGINE%"=="mysql" ( if "!FOUND_MYSQL!"=="1" ( exit /b 0 ) else ( exit /b 1 ) )
    if "%TARGET_ENGINE%"=="mariadb" ( if "!FOUND_MYSQL!"=="1" ( exit /b 0 ) else ( exit /b 1 ) )
    if "%TARGET_ENGINE%"=="postgres" ( if "!FOUND_PG!"=="1" ( exit /b 0 ) else ( exit /b 1 ) )
    if "%TARGET_ENGINE%"=="mongodb" ( if "!FOUND_MONGO!"=="1" ( exit /b 0 ) else ( exit /b 1 ) )
    if "%TARGET_ENGINE%"=="redis" ( if "!FOUND_REDIS!"=="1" ( exit /b 0 ) else ( exit /b 1 ) )
    exit /b 1
)

if "%MODE%"=="json" (
    echo [
    set "FIRST=1"
    if "!FOUND_MYSQL!"=="1" (
        echo   {"engine": "mysql", "host": "127.0.0.1", "port": 3306, "is_active": true, "source": "tcp_probe"}
        set "FIRST=0"
    )
    if "!FOUND_PG!"=="1" (
        if "!FIRST!"=="0" echo ,
        echo   {"engine": "postgres", "host": "127.0.0.1", "port": 5432, "is_active": true, "source": "tcp_probe"}
        set "FIRST=0"
    )
    if "!FOUND_MONGO!"=="1" (
        if "!FIRST!"=="0" echo ,
        echo   {"engine": "mongodb", "host": "127.0.0.1", "port": 27017, "is_active": true, "source": "tcp_probe"}
        set "FIRST=0"
    )
    if "!FOUND_REDIS!"=="1" (
        if "!FIRST!"=="0" echo ,
        echo   {"engine": "redis", "host": "127.0.0.1", "port": 6379, "is_active": true, "source": "tcp_probe"}
    )
    echo ]
    exit /b 0
)

if "%MODE%"=="eval" (
    if "!FOUND_MYSQL!"=="1" (
        echo set "DETECTED_DB_ENGINE=mysql"
        echo set "DETECTED_DB_HOST=127.0.0.1"
        echo set "DETECTED_DB_PORT=3306"
    ) else if "!FOUND_PG!"=="1" (
        echo set "DETECTED_DB_ENGINE=postgres"
        echo set "DETECTED_DB_HOST=127.0.0.1"
        echo set "DETECTED_DB_PORT=5432"
    )
)
exit /b 0
