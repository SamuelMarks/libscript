@echo off
REM # deploy.cmd
REM ## Overview
REM Executes a Tier 4 CUDA model-serving or training workload on a provisioned GCP GPU VM on Windows. Supports --detached, --forward-port, APP_DIR syncing, and HF_TOKEN forwarding.
REM ## Usage
REM workloads\payloads\ai\gcp-gpu-vm\deploy.cmd [--detached] [--forward-port <spec>] [--help]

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
if "!REPO_DIR!"=="" set "REPO_DIR="
if "!HF_TOKEN!"=="" set "HF_TOKEN="

set "EXTRA_SSH_ARGS="
set "_WANT_HELP=0"
call :parse_args %*
if "!_WANT_HELP!"=="1" (
    call :help
    exit /b 0
)
goto :run_deploy

REM ## parse_args
REM Parses CLI flags for detached execution and port forwarding.
:parse_args
if "%~1"=="" exit /b 0
set "_SHIFT=1"
if "%~1"=="--help" (
    set "_WANT_HELP=1"
    exit /b 0
) else if "%~1"=="-h" (
    set "_WANT_HELP=1"
    exit /b 0
) else if "%~1"=="--detached" (
    set "EXTRA_SSH_ARGS=!EXTRA_SSH_ARGS! --detached"
) else if "%~1"=="--forward-port" (
    set "EXTRA_SSH_ARGS=!EXTRA_SSH_ARGS! --forward-port %~2"
    set "_SHIFT=2"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## run_deploy
REM Dispatches the workload command to the target GPU VM.
:run_deploy
if "!GPU_NAME!"=="" set "GPU_NAME=ml-gpu-vm"
if "!WORKLOAD_CMD!"=="" set "WORKLOAD_CMD=python3 -m vllm.entrypoints.openai.api_server --port 8000"
if "!APP_DIR!"=="" set "APP_DIR=!REPO_DIR!"

if not "!APP_DIR!"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\providers\gcp-gpu-vm\cli.cmd" scp "!APP_DIR!" "!GPU_NAME!:~/workspace"
    set "WORKLOAD_CMD=cd ~/workspace && !WORKLOAD_CMD!"
)
if not "!HF_TOKEN!"=="" (
    set "WORKLOAD_CMD=export HF_TOKEN='!HF_TOKEN!'; !WORKLOAD_CMD!"
)

echo [INFO] Dispatching Tier 4 AI workload to GPU VM !GPU_NAME!...
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\providers\gcp-gpu-vm\cli.cmd" ssh "!GPU_NAME!" !EXTRA_SSH_ARGS! "!WORKLOAD_CMD!"
exit /b !errorlevel!

REM ## help
REM Prints command usage instructions.
:help
echo Usage: deploy.cmd [--detached] [--forward-port ^<spec^>] [--help]
exit /b 0
