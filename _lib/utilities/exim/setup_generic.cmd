@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup script for Exim / local SMTP relay, delegating to hMailServer on Windows.
REM
REM ## Usage
REM Call this script to trigger setup for exim on Windows.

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

if "%ACTION%"=="" set "ACTION=install"
if "%VERSION%"=="" set "VERSION=latest"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"

if "%ACTION%"=="install" (
    if exist "!LIBSCRIPT_HOME!\exim\!VERSION!" (
        echo [INFO] exim !VERSION! is already installed.
        exit /b 0
    )
    echo [INFO] Exim is POSIX-specific. Routing to hMailServer via root orchestrator for native Windows SMTP relay...
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install hmailserver latest
    exit /b !ERRORLEVEL!
) else if "%ACTION%"=="test" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" test hmailserver
    exit /b !ERRORLEVEL!
)

exit /b 0
