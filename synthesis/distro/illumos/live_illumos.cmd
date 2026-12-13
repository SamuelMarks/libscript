@echo off
REM # live_illumos.cmd
REM ## Overview
REM Synthesizes live-CD and live-USB bootable illumos/Solaris environments with boot archives (boot_archive), live ZFS RAM-disk pools, and embedded msi-rs installer suite.
REM ## Usage
REM Execute this script to generate a live illumos image: ./synthesis/distro/illumos/live_illumos.cmd [output_path] [build_dir]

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
REM Displays usage instructions and command-line options.
:show_help
echo Usage: %~nx0 [output_path] [build_dir]
echo.
echo Builds bootable live illumos ISO images with msi-rs on Windows.
exit /b 0

REM ## main
REM Executes primary orchestration routine.
:main
set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"

set "OUTPUT_PATH=%~1"
set "BUILD_DIR=%~2"

if "%OUTPUT_PATH%"=="" set "OUTPUT_PATH=%REPO_ROOT%\build\msi-illumos-live.iso"
if "%BUILD_DIR%"=="" set "BUILD_DIR=%REPO_ROOT%\build\live-illumos"

echo [BUILD] Synthesizing live illumos image on Windows...

where wsl >nul 2>&1
if "!errorlevel!" EQU "0" (
    wsl sh "!SCRIPT_DIR!\live_illumos.sh" "%OUTPUT_PATH%" "%BUILD_DIR%"
    exit /b !errorlevel!
)

where sh >nul 2>&1
if "!errorlevel!" EQU "0" (
    sh "!SCRIPT_DIR!\live_illumos.sh" "%OUTPUT_PATH%" "%BUILD_DIR%"
    exit /b !errorlevel!
)

echo [ERROR] No POSIX shell (wsl or sh) found on this Windows system. >&2
echo [ERROR] Please install WSL or Git Bash to generate illumos live media. >&2
exit /b 86
