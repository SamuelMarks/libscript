@echo off
REM # build.cmd
REM ## Overview
REM Unified batch builder on Windows for macOS .pkg and .dmg installers mirroring synthesis\msi\build.cmd.
REM ## Usage
REM call synthesis\macos\build.cmd [--target <dir_or_json>] [--online-only|--offline-only] [--format <pkg|dmg|both>] [--out-dir <dir>]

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
set "TARGET_SPEC=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx"
set "BUILD_ONLINE=1"
set "BUILD_OFFLINE=1"
set "FORMAT=both"
set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\dist\macos"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_batch

REM ## parse_args
REM Parses CLI flags for batch macOS .pkg and .dmg builds on Windows.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--help" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="/?" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="--target" (
    set "TARGET_SPEC=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--target=" (
    set "TARGET_SPEC=!_A:~9!"
) else if /i "!_A!"=="--online-only" (
    set "BUILD_ONLINE=1"
    set "BUILD_OFFLINE=0"
) else if /i "!_A!"=="--offline-only" (
    set "BUILD_ONLINE=0"
    set "BUILD_OFFLINE=1"
) else if /i "!_A!"=="--format" (
    set "FORMAT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--format=" (
    set "FORMAT=!_A:~9!"
) else if /i "!_A!"=="--out-dir" (
    set "OUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--out-dir=" (
    set "OUT_DIR=!_A:~10!"
) else if "!_A:~0,1!"=="-" (
    set "_SHIFT=1"
) else (
    set "TARGET_SPEC=%~1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 [--target ^<dir_or_json^>] [--online-only^|--offline-only] [--format ^<pkg^|dmg^|both^>] [--out-dir ^<dir^>]
exit /b 0

REM ## run_batch
REM Invokes build_pkg.cmd and/or build_dmg.cmd for requested variants.
:run_batch
if not exist "!OUT_DIR!" mkdir "!OUT_DIR!" 2>nul
if "!BUILD_ONLINE!"=="1" call :build_var "online"
if errorlevel 1 exit /b 1
if "!BUILD_OFFLINE!"=="1" call :build_var "offline"
if errorlevel 1 exit /b 1
echo [PASS] Unified macOS build completed in !OUT_DIR!
exit /b 0

REM ## build_var
REM Builds .pkg and/or .dmg for variant %1.
:build_var
set "_V=%~1"
if /i "!FORMAT!"=="pkg" call "!SCRIPT_DIR!\build_pkg.cmd" "!TARGET_SPEC!" --variant "!_V!" --out-dir "!OUT_DIR!"
if /i "!FORMAT!"=="both" call "!SCRIPT_DIR!\build_pkg.cmd" "!TARGET_SPEC!" --variant "!_V!" --out-dir "!OUT_DIR!"
if errorlevel 1 exit /b 1
if /i "!FORMAT!"=="dmg" call "!SCRIPT_DIR!\build_dmg.cmd" "!TARGET_SPEC!" --variant "!_V!" --out-dir "!OUT_DIR!"
if /i "!FORMAT!"=="both" call "!SCRIPT_DIR!\build_dmg.cmd" "!TARGET_SPEC!" --variant "!_V!" --out-dir "!OUT_DIR!"
exit /b !errorlevel!
