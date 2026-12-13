@echo off
REM # tpu_vm.cmd
REM ## Overview
REM Tier 4 Cloud TPU VM Slice Scheduler on Windows coordinating tree-hashed `--all-workers` sync,
REM `/dev/shm` uv virtualenvs, TFRC guardrails, and multi-host lockstep execution.
REM ## Usage
REM workloads\schedulers\tpu_vm.cmd <compile|submit|status|logs|stop|destroy> <payload.json_or_id> [--dry-run] [--live]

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
if exist "!d!\libscript.cmd" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
if exist "!d!\ROOT" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" ( echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2 & exit /b 1 )
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
if "!LIBSCRIPT_DRY_RUN!"=="" set "LIBSCRIPT_DRY_RUN="
if "!LIBSCRIPT_SCHEDULER_LIVE!"=="" set "LIBSCRIPT_SCHEDULER_LIVE="
if "!TPU_BACKEND!"=="" set "TPU_BACKEND="
if "!TPU_NAME!"=="" set "TPU_NAME="
if "!TPU_ACCELERATOR_TYPE!"=="" set "TPU_ACCELERATOR_TYPE="
if "!WORKLOAD_CMD!"=="" set "WORKLOAD_CMD="
if "!GCP_PROJECT_ID!"=="" set "GCP_PROJECT_ID="
if "!TPU_ZONE!"=="" set "TPU_ZONE="
if "!APP_DIR!"=="" set "APP_DIR="

set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "ACTION=%~1"
set "TARGET=%~2"
if "!ACTION!"=="" set "ACTION=compile"
set "DRY_RUN=0"
if "!LIBSCRIPT_DRY_RUN!"=="1" set "DRY_RUN=1"
set "LIVE_EXEC=0"
if "!LIBSCRIPT_SCHEDULER_LIVE!"=="1" set "LIVE_EXEC=1"
set "BACKEND=!TPU_BACKEND!"
if "!BACKEND!"=="" set "BACKEND=jax_native"

call :parse_args %*
goto :args_done

REM ## parse_args
REM Skips action and target positional arguments before parsing optional flags.
:parse_args
shift
shift
goto :parse_args_loop

REM ## parse_args_loop
REM Parses flags for tpu_vm.cmd.
:parse_args_loop
if "%~1"=="" exit /b 0
set "_a=%~1"
if /i "!_a!"=="--dry-run" (
    set "DRY_RUN=1"
) else if /i "!_a!"=="--live" (
    set "LIVE_EXEC=1"
) else if defined _a (
    if /i "!_a:~0,10!"=="--backend=" set "BACKEND=!_a:~10!"
)
shift
goto :parse_args_loop

REM ## args_done
REM Validates TFRC policy if active and dispatches TPU scheduler action.
:args_done
call "!LIBSCRIPT_ROOT_DIR!\engine\common\tfrc_guard.cmd" :libscript_tfrc_is_enabled
if not errorlevel 1 (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\tfrc_guard.cmd" :libscript_tfrc_require_config "%CD%"
    if errorlevel 1 exit /b !errorlevel!
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\tfrc_guard.cmd" :libscript_tfrc_enforce_zero_cost_env
    if errorlevel 1 exit /b !errorlevel!
)

set "WID=tpu-workload"
if exist "!TARGET!" (
    for /f "usebackq delims=" %%N in (`jq -r --arg d "tpu-workload" ".name // $d" "!TARGET!"`) do set "WID=%%N"
) else if not "!TARGET!"=="" (
    set "WID=!TARGET!"
)
set "TPU_NODE=!TPU_NAME!"
if "!TPU_NODE!"=="" set "TPU_NODE=!WID!-tpu"
set "TPU_SKU=!TPU_ACCELERATOR_TYPE!"
if "!TPU_SKU!"=="" set "TPU_SKU=v4-8"
set "CMD_STR=!WORKLOAD_CMD!"
if "!CMD_STR!"=="" set "CMD_STR=python train.py"

if /i "!ACTION!"=="compile" (
    jq -n --arg sch "tpu_vm" --arg wid "!WID!" --arg node "!TPU_NODE!" --arg sku "!TPU_SKU!" --arg backend "!BACKEND!" --arg shm "/dev/shm/libscript-tpu" --arg sm "tree-hash-all-workers" --arg cmd "!CMD_STR!" "{scheduler:$sch,workload_id:$wid,tpu_name:$node,accelerator_type:$sku,backend:$backend,shm_venv_root:$shm,sync_mode:$sm,command:$cmd}"
    exit /b 0
)

set "TPU_CLI=!LIBSCRIPT_ROOT_DIR!\infrastructure\providers\gcp-tpu-vm\cli.cmd"
set "_DO_LIVE=0"
if "!LIVE_EXEC!"=="1" set "_DO_LIVE=1"
if not "!GCP_PROJECT_ID!"=="" set "_DO_LIVE=1"
if /i "!ACTION!"=="submit" (
    if not "!DRY_RUN!"=="1" if "!_DO_LIVE!"=="1" if not "!TPU_ZONE!"=="" (
        call "!TPU_CLI!" create "!TPU_NODE!" 1>&2
        if errorlevel 1 exit /b !errorlevel!
        call "!TPU_CLI!" wait-ready "!TPU_NODE!" 1>&2
        call "!LIBSCRIPT_ROOT_DIR!\workloads\ai\_common\tpu_matrix.cmd" :libscript_tpu_bootstrap_remote "!TPU_NODE!" "!APP_DIR!" 1>&2
        call "!LIBSCRIPT_ROOT_DIR!\workloads\ai\_common\tpu_matrix.cmd" :libscript_tpu_run_lockstep "!TPU_NODE!" "!BACKEND!" "!CMD_STR!" "!_LS_TMP!\!WID!_logs" 1>&2
    )
    jq -n --arg sch "tpu_vm" --arg act "submit" --arg wid "!WID!" --arg node "!TPU_NODE!" --arg st "ok" "{scheduler:$sch,action:$act,workload:$wid,tpu_name:$node,status:$st}"
    exit /b 0
)
if /i "!ACTION!"=="destroy" (
    if not "!DRY_RUN!"=="1" if "!_DO_LIVE!"=="1" if not "!TPU_ZONE!"=="" (
        call "!TPU_CLI!" delete "!TPU_NODE!" 1>&2
    )
    jq -n --arg sch "tpu_vm" --arg act "destroy" --arg wid "!WID!" --arg node "!TPU_NODE!" --arg st "ok" "{scheduler:$sch,action:$act,workload:$wid,tpu_name:$node,status:$st}"
    exit /b 0
)
jq -n --arg sch "tpu_vm" --arg wid "!WID!" --arg act "!ACTION!" --arg st "ok" "{scheduler:$sch,action:$act,workload:$wid,status:$st}"
exit /b 0
