@echo off
:: # create_installer_from_json.cmd
::
:: ## Overview
:: Synthesizes `.deb`, `.rpm`, and/or `.apk` packages on Windows from an `installer.schema.json`
:: or `libscript.json` specification.
::
:: ## Usage
:: call synthesis\linux\create_installer_from_json.cmd <INSTALL_JSON> [--out-dir <dir>] [OPTIONS]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
if "%~1"=="" goto :show_help
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help
if /i "%~1"=="--config" shift
if /i "%~1"=="--manifest" shift
call "!SCRIPT_DIR!\build.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !ERRORLEVEL!

:: ## show_help
:: Prints usage instructions for create_installer_from_json.cmd.
:show_help
echo Usage: %~nx0 ^<INSTALL_OR_LIBSCRIPT_JSON^> [--out-dir ^<dir^>]
exit /b 0
