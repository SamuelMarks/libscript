@echo off
REM # setup.cmd
REM ## Overview
REM Serves as the primary Windows setup entry point for components. It automatically delegates execution to the component's `setup_base.cmd` to provide consistent initialization.
REM ## Usage
REM Call this script to trigger the standard setup process on Windows.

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
if "!LIBSCRIPT_LISTEN_SOCKET!"=="" set "LIBSCRIPT_LISTEN_SOCKET="
if "!LIBSCRIPT_LISTEN_ADDRESS!"=="" set "LIBSCRIPT_LISTEN_ADDRESS="
if "!LIBSCRIPT_LISTEN_PORT!"=="" set "LIBSCRIPT_LISTEN_PORT="

call "!SCRIPT_DIR!\setup_base.cmd" %*
set "_SETUP_RC=!ERRORLEVEL!"
if "!_SETUP_RC!"=="0" (
    if not "%LIBSCRIPT_LISTEN_SOCKET%"=="" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" netctl --listen "unix:%LIBSCRIPT_LISTEN_SOCKET%" >nul 2>&1 || rem
    ) else if not "%LIBSCRIPT_LISTEN_ADDRESS%"=="" (
        if not "%LIBSCRIPT_LISTEN_PORT%"=="" (
            set "STACK="
            call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" netctl --listen "%LIBSCRIPT_LISTEN_ADDRESS%:%LIBSCRIPT_LISTEN_PORT%" >nul 2>&1 || rem
        )
    ) else if not "%LIBSCRIPT_LISTEN_PORT%"=="" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" netctl --listen "%LIBSCRIPT_LISTEN_PORT%" >nul 2>&1 || rem
    )
)
exit /b !_SETUP_RC!
