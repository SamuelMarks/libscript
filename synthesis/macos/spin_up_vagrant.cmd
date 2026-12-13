@echo off
REM # spin_up_vagrant.cmd
REM ## Overview
REM Ensures the vagrant\macos-14-arm64 VM is booted and SSH-reachable on Windows hosts.
REM ## Usage
REM call synthesis\macos\spin_up_vagrant.cmd [--vagrant-dir <dir>] [--dry-run]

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
set "VAGRANT_DIR=!LIBSCRIPT_ROOT_DIR!\vagrant\macos-14-arm64"
set "DRY_RUN=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :boot_vm

REM ## parse_args
REM Parses CLI flags for macOS Vagrant VM startup on Windows.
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
) else if /i "!_A!"=="--vagrant-dir" (
    set "VAGRANT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,14!"=="--vagrant-dir=" (
    set "VAGRANT_DIR=!_A:~14!"
) else if /i "!_A!"=="--dry-run" (
    set "DRY_RUN=1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 [--vagrant-dir ^<dir^>] [--dry-run]
exit /b 0

REM ## boot_vm
REM Runs vagrant up and verifies SSH connectivity.
:boot_vm
if "!DRY_RUN!"=="1" (
    echo [DRY-RUN] Would boot macOS Vagrant VM at !VAGRANT_DIR!
    exit /b 0
)
if not exist "!VAGRANT_DIR!" (
    echo [ERROR] macOS Vagrant directory not found: !VAGRANT_DIR! 1>&2
    exit /b 1
)
pushd "!VAGRANT_DIR!"
vagrant up
vagrant ssh -c "sw_vers"
set "_RC=!ERRORLEVEL!"
popd
exit /b !_RC!
