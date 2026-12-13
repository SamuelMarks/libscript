@echo off
REM # version.cmd
REM
REM ## Overview
REM Outputs the current version information for libscript or its components.
REM
REM ## Usage
REM Execute this script to display version details.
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
if "!cmd!"=="" set "cmd=%~1"
if "!LIBSCRIPT_VERSION!"=="" set "LIBSCRIPT_VERSION="

if "%cmd%" == "--version" (call :show_version & exit /b !errorlevel!)
if "%cmd%" == "-v" (call :show_version & exit /b !errorlevel!)
exit /b 0

REM ## show_version
REM Prints the current LibScript version string.
:show_version
if defined LIBSCRIPT_VERSION (
    echo.%LIBSCRIPT_VERSION%
) else (
    echo dev
)
exit /b 0
