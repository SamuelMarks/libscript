@echo off
REM # search.cmd
REM
REM ## Overview
REM Provides search functionality to query available packages or configurations.
REM
REM ## Usage
REM Execute this script with search terms to find relevant resources.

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

set "query=%~2"
if "!query!"=="" set "query=%~1"
set "DB_FILE=!LIBSCRIPT_ROOT_DIR!\libscript.sqlite"
if "!LIBSCRIPT_ROOT_DIR!"=="" set "DB_FILE=!SCRIPT_DIR!\libscript.sqlite"
if not exist "!DB_FILE!" (
    echo Error: Database not found. Run update-db first. 1>&2
    exit /b 1
)
sqlite3 -column -header "!DB_FILE!" "SELECT c.name, v.version, f.url, f.checksum FROM components c LEFT JOIN versions v ON c.id = v.component_id LEFT JOIN files f ON v.id = f.version_id WHERE c.name LIKE '%%!query!%%' OR v.version LIKE '%%!query!%%'"
exit /b !errorlevel!
