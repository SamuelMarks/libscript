@echo off
REM # cli.cmd
REM ## Overview
REM Serves as the command-line interface entry point for the Ollama component on Windows. It explicitly sets the target package to `ollama` and delegates execution to the common `component_core.cmd`.
REM ## Usage
REM Call this script to run the component's CLI logic.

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
set "PACKAGE_NAME=ollama"
if /i "%~1"=="ensure-models" (
    call "!SCRIPT_DIR!\service.cmd" %*
    exit /b !ERRORLEVEL!
)
if /i "%~1"=="prune-models" (
    call "!SCRIPT_DIR!\service.cmd" %*
    exit /b !ERRORLEVEL!
)
if /i "%~1"=="configure" (
    call "!SCRIPT_DIR!\service.cmd" %*
    exit /b !ERRORLEVEL!
)
if /i "%~1"=="override-env" (
    call "!SCRIPT_DIR!\service.cmd" %*
    exit /b !ERRORLEVEL!
)
call "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" %*
