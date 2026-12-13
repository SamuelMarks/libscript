@echo off
REM # build_on_vagrant.cmd
REM ## Overview
REM Drives clean-guest online and offline .pkg and .dmg builds inside vagrant\macos-14-arm64 on Windows hosts.
REM ## Usage
REM call synthesis\macos\build_on_vagrant.cmd [--target <rel_path>] [--format <pkg|dmg|both>] [--variant <online|offline|both>] [--dry-run]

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
set "TARGET_REL=workloads/apps/openedx"
set "FORMAT=both"
set "VARIANT=both"
set "VAGRANT_DIR=!LIBSCRIPT_ROOT_DIR!\vagrant\macos-14-arm64"
set "DRY_RUN=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_vag_build

REM ## parse_args
REM Parses CLI flags for clean-guest macOS Vagrant builds on Windows.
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
    set "TARGET_REL=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--target=" (
    set "TARGET_REL=!_A:~9!"
) else if /i "!_A!"=="--format" (
    set "FORMAT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--format=" (
    set "FORMAT=!_A:~9!"
) else if /i "!_A!"=="--variant" (
    set "VARIANT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--variant=" (
    set "VARIANT=!_A:~10!"
) else if /i "!_A!"=="--dry-run" (
    set "DRY_RUN=1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 [--target ^<rel_path^>] [--format ^<pkg^|dmg^|both^>] [--variant ^<online^|offline^|both^>] [--dry-run]
exit /b 0

REM ## run_vag_build
REM Boots Vagrant guest and invokes synthesis/macos/build.sh inside /vagrant.
:run_vag_build
if "!DRY_RUN!"=="1" (
    echo [DRY-RUN] Would run synthesis/macos/build.sh --target !TARGET_REL! --format !FORMAT! inside !VAGRANT_DIR!
    exit /b 0
)
call "!SCRIPT_DIR!\spin_up_vagrant.cmd" --vagrant-dir "!VAGRANT_DIR!"
if errorlevel 1 exit /b 1
set "_VF="
if /i "!VARIANT!"=="online" set "_VF=--online-only"
if /i "!VARIANT!"=="offline" set "_VF=--offline-only"
pushd "!VAGRANT_DIR!"
vagrant ssh -c "cd /vagrant && ./synthesis/macos/build.sh --target '!TARGET_REL!' --format '!FORMAT!' !_VF!"
set "_RC=!ERRORLEVEL!"
popd
exit /b !_RC!
