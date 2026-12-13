@echo off
REM # setup_generic.cmd
REM ## Overview
REM Provides the generic, fallback installation logic for the `_noop` component on Windows. It acts as a structural placeholder that succeeds as a no-op.
REM ## Usage
REM Typically called internally by `setup.cmd` when attempting generic setup on Windows.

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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
if "!VERSION!"=="" set "VERSION="

if "%ACTION%"=="" set ACTION=install

if "%ACTION%"=="ls" (
    exit /b 0
)
if "%ACTION%"=="ls-remote" (
    exit /b 0
)
if exist "%LIBSCRIPT_HOME%\_noop\%VERSION%" (
    echo [INFO] _noop %VERSION% is already installed.
    exit /b 0
)
if "%ACTION%"=="use" (
    exit /b 0
)
if "%ACTION%"=="install" (
    exit /b 0
)

exit /b 0
