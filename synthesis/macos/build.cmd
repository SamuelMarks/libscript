@echo off
:: # build.cmd
:: ## Overview
:: Unified batch builder on Windows for macOS .pkg and .dmg installers mirroring synthesis\msi\build.cmd.
:: ## Usage
:: call synthesis\macos\build.cmd [--target <dir_or_json>] [--online-only|--offline-only] [--format <pkg|dmg|both>] [--out-dir <dir>]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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
set "TARGET_SPEC=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx"
set "BUILD_ONLINE=1"
set "BUILD_OFFLINE=1"
set "FORMAT=both"
set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\dist\macos"
goto :parse_args

:: ## parse_args
:: Parses CLI flags for batch macOS .pkg and .dmg builds on Windows.
:parse_args
if "%~1"=="" goto :run_batch
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="--target" ( set "TARGET_SPEC=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--target=" ( set "TARGET_SPEC=!_A:~9!" & shift & goto :parse_args )
if /i "!_A!"=="--online-only" ( set "BUILD_ONLINE=1" & set "BUILD_OFFLINE=0" & shift & goto :parse_args )
if /i "!_A!"=="--offline-only" ( set "BUILD_ONLINE=0" & set "BUILD_OFFLINE=1" & shift & goto :parse_args )
if /i "!_A!"=="--format" ( set "FORMAT=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--format=" ( set "FORMAT=!_A:~9!" & shift & goto :parse_args )
if /i "!_A!"=="--out-dir" ( set "OUT_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--out-dir=" ( set "OUT_DIR=!_A:~10!" & shift & goto :parse_args )
if "!_A:~0,1!"=="-" ( shift & goto :parse_args )
set "TARGET_SPEC=%~1"
shift
goto :parse_args

:: ## show_help
:: Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 [--target ^<dir_or_json^>] [--online-only^|--offline-only] [--format ^<pkg^|dmg^|both^>] [--out-dir ^<dir^>]
exit /b 0

:: ## run_batch
:: Invokes build_pkg.cmd and/or build_dmg.cmd for requested variants.
:run_batch
if not exist "!OUT_DIR!" mkdir "!OUT_DIR!" 2>nul
if "!BUILD_ONLINE!"=="1" call :build_var "online"
if errorlevel 1 exit /b 1
if "!BUILD_OFFLINE!"=="1" call :build_var "offline"
if errorlevel 1 exit /b 1
echo [PASS] Unified macOS build completed in !OUT_DIR!
exit /b 0

:: ## build_var
:: Builds .pkg and/or .dmg for variant %1.
:build_var
set "_V=%~1"
if /i "!FORMAT!"=="pkg" call "!SCRIPT_DIR!\build_pkg.cmd" "!TARGET_SPEC!" --variant "!_V!" --out-dir "!OUT_DIR!"
if /i "!FORMAT!"=="both" call "!SCRIPT_DIR!\build_pkg.cmd" "!TARGET_SPEC!" --variant "!_V!" --out-dir "!OUT_DIR!"
if errorlevel 1 exit /b 1
if /i "!FORMAT!"=="dmg" call "!SCRIPT_DIR!\build_dmg.cmd" "!TARGET_SPEC!" --variant "!_V!" --out-dir "!OUT_DIR!"
if /i "!FORMAT!"=="both" call "!SCRIPT_DIR!\build_dmg.cmd" "!TARGET_SPEC!" --variant "!_V!" --out-dir "!OUT_DIR!"
exit /b !errorlevel!
