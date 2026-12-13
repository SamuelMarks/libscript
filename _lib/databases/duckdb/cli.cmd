@echo off
REM # cli.cmd
REM
REM ## Overview
REM Command-line interface for DuckDB on Windows.
REM
REM ## Usage
REM Run `libscript databases/duckdb [args...]`. Delegates to component core.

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

REM wincheck disable=CMD2013
set "PACKAGE_NAME=duckdb"

set "ACTION=%~1"

if "%ACTION%"=="execute" (call :execute %* & exit /b !errorlevel!)
if "%ACTION%"=="repl" (call :repl %* & exit /b !errorlevel!)

call "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" %*
exit /b %errorlevel%

REM ## execute
REM Executes the primary orchestration workflow for this script.
:execute
set "DB_PATH=%~2"
if "%DB_PATH%"=="" set "DB_PATH=:memory:"
set "QUERY=%~3"
if "%QUERY%"=="" (
    echo Usage: duckdb execute ^<db_path^> ^<query^> >&2
    exit /b 1
)

duckdb "%DB_PATH%" -c "%QUERY%"
exit /b 0

REM ## repl
REM Launches an interactive DuckDB SQL shell.
:repl
set "DB_PATH=%~2"
if "%DB_PATH%"=="" set "DB_PATH=:memory:"
duckdb "%DB_PATH%"
exit /b 0
