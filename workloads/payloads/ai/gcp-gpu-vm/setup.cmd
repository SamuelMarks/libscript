@echo off
REM # setup.cmd
REM ## Overview
REM Prepares the local environment and idempotently provisions a GCP GPU VM instance on Windows.
REM ## Usage
REM workloads\payloads\ai\gcp-gpu-vm\setup.cmd [--help]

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
if "!GPU_ZONE!"=="" set "GPU_ZONE="
if "!GCP_PROJECT_ID!"=="" set "GCP_PROJECT_ID="

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)

if "!GPU_NAME!"=="" set "GPU_NAME=ml-gpu-vm"
if "!GCP_ZONE!"=="" set "GCP_ZONE=!GPU_ZONE!"
if "!GCP_PROJECT_ID!"=="" (
    echo [INFO] GCP_PROJECT_ID and GCP_ZONE not specified. Staging complete.
    exit /b 0
)
if "!GCP_ZONE!"=="" (
    echo [INFO] GCP_PROJECT_ID and GCP_ZONE not specified. Staging complete.
    exit /b 0
)

call "!LIBSCRIPT_ROOT_DIR!\infrastructure\providers\gcp-gpu-vm\cli.cmd" create "!GPU_NAME!"
exit /b !ERRORLEVEL!

REM ## help
REM Prints command usage instructions.
:help
echo Usage: setup.cmd [--help]
exit /b 0
