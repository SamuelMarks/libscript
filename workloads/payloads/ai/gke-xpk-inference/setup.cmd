@echo off
REM # setup.cmd
REM ## Overview
REM Prepares the local environment and idempotently provisions the GKE XPK inference cluster on Windows.
REM ## Usage
REM workloads\payloads\ai\gke-xpk-inference\setup.cmd [--help]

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
if "!TFRC_STRICT!"=="" set "TFRC_STRICT="
if "!LIBSCRIPT_TFRC_STRICT!"=="" set "LIBSCRIPT_TFRC_STRICT="
if "!TFRC_CONFIG!"=="" set "TFRC_CONFIG="
if "!LIBSCRIPT_TFRC_CONFIG!"=="" set "LIBSCRIPT_TFRC_CONFIG="
if "!XPK_CLUSTER_NAME!"=="" set "XPK_CLUSTER_NAME="
if "!GCP_PROJECT_ID!"=="" set "GCP_PROJECT_ID="
if "!GCP_ZONE!"=="" set "GCP_ZONE="

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)
if "!TFRC_STRICT!"=="1" (call :tfrc_block_gke & exit /b !errorlevel!)
if "!LIBSCRIPT_TFRC_STRICT!"=="1" (call :tfrc_block_gke & exit /b !errorlevel!)
if not "!TFRC_CONFIG!"=="" (call :tfrc_block_gke & exit /b !errorlevel!)
if not "!LIBSCRIPT_TFRC_CONFIG!"=="" (call :tfrc_block_gke & exit /b !errorlevel!)

set "CLUSTER_NAME=!XPK_CLUSTER_NAME!"
if "!CLUSTER_NAME!"=="" set "CLUSTER_NAME=ml-xpk-cluster"

if "!GCP_PROJECT_ID!"=="" (
    echo [INFO] GCP_PROJECT_ID and GCP_ZONE not specified. Staging complete.
    exit /b 0
)
if "!GCP_ZONE!"=="" (
    echo [INFO] GCP_PROJECT_ID and GCP_ZONE not specified. Staging complete.
    exit /b 0
)

call gcloud auth print-access-token >nul 2>&1
if "!errorlevel!" neq "0" call gcloud auth login

call gcloud container clusters describe "!CLUSTER_NAME!" "--zone=!GCP_ZONE!" "--project=!GCP_PROJECT_ID!" >nul 2>&1
if "!errorlevel!" equ "0" (
    echo [INFO] GKE cluster !CLUSTER_NAME! already exists in !GCP_ZONE!. Skipping creation.
) else (
    echo [INFO] Creating GKE cluster !CLUSTER_NAME! via infrastructure\clusters\gke-tpu-cluster...
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\clusters\gke-tpu-cluster\cli.cmd" create "!CLUSTER_NAME!"
)
echo [INFO] Setup complete.
exit /b 0

REM ## tfrc_block_gke
REM Rejects GKE cluster and XPK operations under zero-cost TFRC enforcement.
:tfrc_block_gke
REM wincheck disable=CMD2013
set "ML_TARGET=gke-xpk"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\tfrc_guard.cmd" :libscript_tfrc_enforce_zero_cost_env
exit /b !ERRORLEVEL!

REM ## help
REM Prints usage help for setup.cmd.
:help
echo Usage: setup.cmd [--help]
exit /b 0
