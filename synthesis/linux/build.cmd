@echo off
REM # build.cmd
REM
REM ## Overview
REM Unified Linux packaging dispatcher on Windows building `.deb`, `.rpm`, and `.apk` stack suites.
REM
REM ## Usage
REM call synthesis\linux\build.cmd <TARGET_DIR_OR_PACKAGING_JSON> [--format deb|rpm|apk|all] [--out-dir <dir>] [OPTIONS]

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
if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
call "!SCRIPT_DIR!\build_deb.cmd" %*
if errorlevel 1 exit /b 1
call "!SCRIPT_DIR!\build_rpm.cmd" %*
if errorlevel 1 exit /b 1
call "!SCRIPT_DIR!\build_apk.cmd" %*
exit /b !ERRORLEVEL!

REM ## show_help
REM Prints usage instructions for build.cmd.
:show_help
echo Usage: %~nx0 ^<TARGET_DIR_OR_PACKAGING_JSON^> [--online^|--offline] [--out-dir ^<dir^>]
exit /b 0
