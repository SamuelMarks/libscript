@echo off
:: # run_pkg_dmg.cmd
:: ## Overview
:: Windows Batch companion for run_pkg_dmg.sh delegating .pkg/.dmg execution to vagrant\macos-14-arm64 or dry-run inspection.
:: ## Usage
:: call synthesis\macos\run_pkg_dmg.cmd <path.pkg|path.dmg> [--headless] [--agree-licenses] [--dry-run]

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
set "ARTIFACT="
set "HEADLESS=0"
set "AGREE_LIC=0"
set "DRY_RUN=0"
goto :parse_args

:: ## parse_args
:: Parses CLI flags for cross-OS .pkg/.dmg execution.
:parse_args
if "%~1"=="" goto :exec_run
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="--headless" ( set "HEADLESS=1" & shift & goto :parse_args )
if /i "!_A!"=="--agree-licenses" ( set "AGREE_LIC=1" & shift & goto :parse_args )
if /i "!_A!"=="--dry-run" ( set "DRY_RUN=1" & shift & goto :parse_args )
if "!_A:~0,1!"=="-" ( shift & goto :parse_args )
if "!ARTIFACT!"=="" set "ARTIFACT=%~1"
shift
goto :parse_args

:: ## show_help
:: Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 ^<path.pkg^|path.dmg^> [--headless] [--agree-licenses] [--dry-run]
exit /b 0

:: ## exec_run
:: Logs dry-run plan or delegates execution to vagrant\macos-14-arm64.
:exec_run
if "!ARTIFACT!"=="" ( echo [ERROR] .pkg or .dmg file required. 1>&2 & exit /b 1 )
if "!DRY_RUN!"=="1" (
    echo [DRY-RUN] Would run macOS installer on !ARTIFACT! ^(headless=!HEADLESS!^)
    exit /b 0
)
set "VAG_DIR=!LIBSCRIPT_ROOT_DIR!\vagrant\macos-14-arm64"
where vagrant >nul 2>&1
if not errorlevel 1 if exist "!VAG_DIR!" (
    pushd "!VAG_DIR!"
    vagrant upload "!ARTIFACT!" "/tmp/target_installer"
    vagrant ssh -c "sudo COMMAND_LINE_INSTALL=1 AGREE_ALL_LICENSES=!AGREE_LIC! installer -pkg /tmp/target_installer -target /"
    set "_RC=!ERRORLEVEL!"
    popd
    exit /b !_RC!
)
echo [ERROR] macOS execution on Windows requires vagrant\macos-14-arm64 or --dry-run. 1>&2
exit /b 86
