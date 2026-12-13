@echo off
REM # openedx.cmd
REM
REM ## Overview
REM Preloads and stages the Open edX workload components into a target sysroot on Windows idempotently.
REM
REM ## Usage
REM synthesis\msi\live_installer\presets\openedx.cmd [target_dir]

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

if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
goto :main

REM ## show_help
REM Displays usage instructions and supported parameters.
:show_help
echo Usage: %~nx0 [target_dir]
echo Stages Open edX service components and configuration into target root idempotently.
exit /b 0

REM ## main
REM Invokes preload_assets.cmd for Open edX dependencies and records an idempotency stamp.
:main
set "TARGET_DIR=%~1"
if "!TARGET_DIR!"=="" set "TARGET_DIR=C:\libscript_target"
set "STAMP_FILE=!TARGET_DIR!\.libscript_openedx_preloaded.stamp"
if exist "!STAMP_FILE!" (
    echo [IDEMPOTENT] Open edX workload already preloaded in !TARGET_DIR!.
    exit /b 0
)
if not exist "!TARGET_DIR!\openedx" mkdir "!TARGET_DIR!\openedx"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\preloader\preload_assets.cmd" "!TARGET_DIR!" mysql mongodb redis opensearch python nodejs nginx
if errorlevel 1 exit /b !errorlevel!
> "!STAMP_FILE!" echo openedx preloaded
echo [OK] Open edX workload preloaded into !TARGET_DIR!.
exit /b 0
