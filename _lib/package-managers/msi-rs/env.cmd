@echo off
REM # env.cmd
REM ## Overview
REM Environment variable initialization script for the msi-rs component on Windows. Prepends the isolated msi-rs binary directory to the PATH variable.
REM ## Usage
REM Call this script to load environment variables into the current Command Prompt session: call env.cmd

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

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%MSI_RS_VERSION%"=="" (
    set "MSI_RS_VERSION=latest"
)

set "EXTRA_PATHS="
if exist "!LIBSCRIPT_ROOT_DIR!\tools\wix" set "EXTRA_PATHS=!LIBSCRIPT_ROOT_DIR!\tools\wix;"
if exist "%LIBSCRIPT_HOME%\msi-rs\default\bin" set "EXTRA_PATHS=%EXTRA_PATHS%%LIBSCRIPT_HOME%\msi-rs\default\bin;"

REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "" "" "%EXTRA_PATHS%%LIBSCRIPT_HOME%\msi-rs\%MSI_RS_VERSION%\bin"
endlocal & set "PATH=%PATH%"
