@echo off
REM # uninstall.cmd
REM ## Overview
REM Handles the removal and uninstallation process for the JupyterHub data science platform stack.
REM ## Usage
REM Execute this script to remove jupyterhub and its associated configurations from the system.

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
if "!INSTALLED_DIR!"=="" set "INSTALLED_DIR="
if "!PACKAGE_NAME!"=="" set "PACKAGE_NAME="

if not "!INSTALLED_DIR!"=="" (
    if exist "!INSTALLED_DIR!" (
        echo Removing !INSTALLED_DIR!...
        rmdir /s /q "!INSTALLED_DIR!"
    ) else (
        echo No local installation directory found for !PACKAGE_NAME! at !INSTALLED_DIR!.
    )
) else (
    echo INSTALLED_DIR is not set. Cannot perform default uninstallation.
)
REM Add background service removal logic here if applicable
exit /b 0
