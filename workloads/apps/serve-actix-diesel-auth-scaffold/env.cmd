@echo off
REM # env.cmd
REM ## Overview
REM Defines environment variables and configurations for the Actix+Diesel authentication scaffold stack.
REM ## Usage
REM Source or call this script to configure the environment for serve-actix-diesel-auth-scaffold. Environment variables for Windows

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "serve-actix-diesel-auth-scaffold"

if "%SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_DEST%"=="" set "SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_DEST=!_LS_TMP!\serve-actix-diesel-auth-scaffold\serve-actix-diesel-auth-scaffold"
if "%SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_BUILD_DIR%"=="" set "SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_BUILD_DIR=!_LS_TMP!\serve-actix-diesel-auth-scaffold\serve-actix-diesel-auth-scaffold"

endlocal & (
    set "PATH=%PATH%"
    set "SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_BUILD_DIR=%SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_BUILD_DIR%"
    set "SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_DEST=%SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_DEST%"
)
exit /b 0
