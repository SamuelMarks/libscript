@echo off
REM # install.cmd
REM ## Overview
REM Global installer for the libscript framework.
REM ## Usage
REM Execute this script to install libscript on the local system.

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

if "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
goto :start_install

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo Usage: %0
echo Bootstraps the LibScript environment.
exit /b 0

REM ## start_install
REM Bootstraps the LibScript installation after command-line options are parsed.
:start_install

echo ========================================
echo  LibScript Environment Bootstrap
echo ========================================

where libscript.cmd >nul 2>&1
if errorlevel 1 (
    echo To use LibScript, add the following directory to your PATH:
    echo.  !LIBSCRIPT_ROOT_DIR!
    echo.
) else (
    echo libscript.cmd is already available in your PATH.
)
echo Bootstrap complete.
exit /b 0
