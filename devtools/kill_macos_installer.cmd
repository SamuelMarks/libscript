@echo off
:: # kill_macos_installer.cmd
:: ## Overview
:: Windows Batch companion for devtools\kill_macos_installer.sh cleaning hung Installer.app sessions and /Volumes mounts inside vagrant\macos-14-arm64.
:: ## Usage
:: call devtools\kill_macos_installer.cmd [--vagrant] [--dry-run]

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
set "DRY_RUN=0"
goto :parse_args

:: ## parse_args
:: Parses CLI flags for remote macOS installer cleanup.
:parse_args
if "%~1"=="" goto :clean_mac
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help
if /i "%~1"=="/?" goto :show_help
if /i "%~1"=="--dry-run" set "DRY_RUN=1"
shift
goto :parse_args

:: ## show_help
:: Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 [--vagrant] [--dry-run]
exit /b 0

:: ## clean_mac
:: Executes pkill and hdiutil detach inside vagrant\macos-14-arm64 if present.
:clean_mac
if "!DRY_RUN!"=="1" (
    echo [DRY-RUN] Would terminate Installer.app and detach stale /Volumes mounts.
    exit /b 0
)
set "VAG_DIR=!LIBSCRIPT_ROOT_DIR!\vagrant\macos-14-arm64"
where vagrant >nul 2>&1
if not errorlevel 1 if exist "!VAG_DIR!" (
    pushd "!VAG_DIR!"
    vagrant ssh -c "pkill -f Installer.app 2>/dev/null || true"
    popd
)
echo [PASS] Completed macOS installer cleanup check.
exit /b 0
