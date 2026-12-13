@echo off
REM # uninstall_generic.cmd
REM
REM ## Overview
REM Generic uninstallation handler for rapps isolated version directories on Windows and ReactOS.
REM
REM ## Usage
REM _lib\package-managers\rapps\uninstall_generic.cmd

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

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%RAPPS_VERSION%"=="" set "RAPPS_VERSION=0.4.16"
if /i "%RAPPS_VERSION%"=="latest" set "RAPPS_VERSION=0.4.16"
set "TARGET_INSTALL_DIR=%LIBSCRIPT_HOME%\rapps\%RAPPS_VERSION%"
if exist "!TARGET_INSTALL_DIR!" rmdir /s /q "!TARGET_INSTALL_DIR!"
if exist "%LIBSCRIPT_HOME%\bin\rapps.cmd" del /f /q "%LIBSCRIPT_HOME%\bin\rapps.cmd" >nul 2>&1
echo [OK] Uninstalled rapps %RAPPS_VERSION%.
exit /b 0
