@echo off
REM # prelude.cmd
REM ## Overview
REM Common preamble and initialization logic shared across scripts.
REM ## Usage
REM This script is intended to be sourced by other scripts, not executed directly.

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"


IF NOT DEFINED LIBSCRIPT_ROOT_DIR (
    SET "LIBSCRIPT_ROOT_DIR=!SCRIPT_DIR!\"
)

if "%~1"=="--help" ( call :show_help & exit /b 0 )
if "%~1"=="-h" ( call :show_help & exit /b 0 )
if "%~1"=="/?" ( call :show_help & exit /b 0 )
if "%~1"=="-?" ( call :show_help & exit /b 0 )

IF NOT DEFINED LIBSCRIPT_BUILD_DIR (
    SET "LIBSCRIPT_BUILD_DIR=!_LS_TMP!\libscript_build"
)
IF NOT DEFINED LIBSCRIPT_DATA_DIR (
    SET "LIBSCRIPT_DATA_DIR=!_LS_TMP!\libscript_data"
)

echo ";%PATH%;" | findstr /I /C:";%LIBSCRIPT_DATA_DIR%\bin;" >nul 2>&1
if errorlevel 1 SET "PATH=%LIBSCRIPT_DATA_DIR%\bin;%PATH%"
echo ";%PATH%;" | findstr /I /C:";%USERPROFILE%\.cargo\bin;" >nul 2>&1
if errorlevel 1 SET "PATH=%USERPROFILE%\.cargo\bin;%PATH%"

IF NOT EXIST "%LIBSCRIPT_BUILD_DIR%" mkdir "%LIBSCRIPT_BUILD_DIR%"
IF NOT EXIST "%LIBSCRIPT_DATA_DIR%" mkdir "%LIBSCRIPT_DATA_DIR%"

exit /b 0

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo Usage: %0
exit /b 0
