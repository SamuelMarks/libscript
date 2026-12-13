@echo off
REM # provision.cmd
REM ## Overview
REM Provisions cloud infrastructure and registers synthesized system images on Windows. Validates profiles, ensures required artifacts exist, and delegates orchestration.
REM ## Usage
REM Call `provision.cmd [--profile=<file>] [--image=<path>] [--provider=aws|gcp|azure|proxmox|hetzner]`

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="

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


if "%~1"=="--help" (
    echo Usage: %~nx0 [--profile=^<file^>] [--image=^<path^>] [--provider=^<name^>]
    echo Provisions cloud infrastructure and registers synthesized system images.
    exit /b 0
)
if "%~1"=="-h" (
    echo Usage: %~nx0 [--profile=^<file^>] [--image=^<path^>] [--provider=^<name^>]
    echo Provisions cloud infrastructure and registers synthesized system images.
    exit /b 0
)


call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\deploy_cloud.cmd" %*
exit /b %ERRORLEVEL%
