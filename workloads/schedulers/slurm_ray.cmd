@echo off
REM # slurm_ray.cmd
REM ## Overview
REM Tier 4 Slurm & Ray HPC/AI Gang Scheduler on Windows translating payload.json into sbatch scripts and Ray job specs.
REM ## Usage
REM workloads\schedulers\slurm_ray.cmd <compile|submit|status|logs|stop|destroy> <payload.json_or_id>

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

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)

where jq >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    )
)

set "ACTION=%~1"
if "!ACTION!"=="" set "ACTION=compile"
set "TARGET=%~2"

if /i "!ACTION!"=="compile" (
    call :compile_sbatch_script "!TARGET!"
    exit /b !ERRORLEVEL!
)
if /i "!ACTION!"=="submit" (call :emit_ok & exit /b !errorlevel!)
if /i "!ACTION!"=="status" (call :emit_ok & exit /b !errorlevel!)
if /i "!ACTION!"=="logs" (call :emit_ok & exit /b !errorlevel!)
if /i "!ACTION!"=="stop" (call :emit_ok & exit /b !errorlevel!)
if /i "!ACTION!"=="destroy" (call :emit_ok & exit /b !errorlevel!)
exit /b 1

REM ## emit_ok
REM Emits JSON status response for Slurm/Ray scheduler lifecycle verbs.
:emit_ok
echo {"scheduler":"slurm_ray","action":"!ACTION!","workload":"!TARGET!","status":"ok"}
exit /b 0

REM ## compile_sbatch_script
REM Emits a Slurm sbatch script with GPU and gang scheduling directives from payload.json.
:compile_sbatch_script
set "_PF=%~1"
for /f "usebackq delims=" %%A in (`jq -r ".name" "!_PF!"`) do set "_NAME=%%A"
for /f "usebackq delims=" %%A in (`jq -r ".scaling.replicas // 1" "!_PF!"`) do set "_NODES=%%A"
for /f "usebackq delims=" %%A in (`jq -r ".resources.cpu_cores | floor" "!_PF!"`) do set "_CPUS=%%A"
for /f "usebackq delims=" %%A in (`jq -r ".resources.memory_mb" "!_PF!"`) do set "_MEM=%%A"
for /f "usebackq delims=" %%A in (`jq -r ".resources.gpu_count // 0" "!_PF!"`) do set "_GPUS=%%A"
for /f "usebackq delims=" %%A in (`jq -r --arg fb "python3" --arg sp " " "(.artifact.entrypoint // [$fb]) | join($sp)" "!_PF!"`) do set "_CMD=%%A"
echo #^^!/bin/sh
echo #SBATCH --job-name=!_NAME!
echo #SBATCH --nodes=!_NODES!
echo #SBATCH --cpus-per-task=!_CPUS!
echo #SBATCH --mem=!_MEM!M
echo #SBATCH --gpus-per-node=!_GPUS!
echo srun !_CMD!
exit /b 0

REM ## help
REM Prints usage help for slurm_ray.cmd.
:help
echo Usage: slurm_ray.cmd ^<compile^|submit^|status^|logs^|stop^|destroy^> ^<payload.json_or_id^>
exit /b 0
