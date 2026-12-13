@echo off
REM # daemonize.cmd
REM ## Overview
REM Cross-platform daemonization wrapper for Windows supporting object-map and array service schemas, per-service working directories, isolated environment variables, PID files, uninstallation, and log inspection.
REM ## Usage
REM Run `daemonize.cmd <action> <json_file> [--remove] [--verify-ingress] [--public-url=<url>]` where action is `start`, `stop`, `up`, `down`, `status`, `health`, `logs`, or `uninstall`.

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
if "!CERT_STORE_DIR!"=="" set "CERT_STORE_DIR="
if "!DATA_DISK_MOUNT!"=="" set "DATA_DISK_MOUNT="
if "!DATA_MOUNT_DIR!"=="" set "DATA_MOUNT_DIR="
if "!LIBSCRIPT_APP_HASH!"=="" set "LIBSCRIPT_APP_HASH="
if "!LIBSCRIPT_DATA_DIR!"=="" set "LIBSCRIPT_DATA_DIR="
if "!LIBSCRIPT_ENV!"=="" set "LIBSCRIPT_ENV="
if "!LIBSCRIPT_PUBLIC_URL!"=="" set "LIBSCRIPT_PUBLIC_URL="
if "!OLLAMA_HOST!"=="" set "OLLAMA_HOST="
if "!OLLAMA_MODELS!"=="" set "OLLAMA_MODELS="
if "!OLLAMA_MODELS_DIR!"=="" set "OLLAMA_MODELS_DIR="
if "!GGML_BACKEND_AMX!"=="" set "GGML_BACKEND_AMX="
if "!OLLAMA_FLASH_ATTENTION!"=="" set "OLLAMA_FLASH_ATTENTION="
if "!OLLAMA_KV_CACHE_TYPE!"=="" set "OLLAMA_KV_CACHE_TYPE="
if "!OLLAMA_CONTEXT_LENGTH!"=="" set "OLLAMA_CONTEXT_LENGTH="
if "!OLLAMA_MAX_QUEUE!"=="" set "OLLAMA_MAX_QUEUE="
if "!OLLAMA_KEEP_ALIVE!"=="" set "OLLAMA_KEEP_ALIVE="
if "!OLLAMA_MAX_LOADED_MODELS!"=="" set "OLLAMA_MAX_LOADED_MODELS="
if "!OLLAMA_NUM_PARALLEL!"=="" set "OLLAMA_NUM_PARALLEL="
if "!OLLAMA_LLM_LIBRARY!"=="" set "OLLAMA_LLM_LIBRARY="
if "!OLLAMA_NUM_GPU!"=="" set "OLLAMA_NUM_GPU="
if "!SERVICE_EXTRA_PATH!"=="" set "SERVICE_EXTRA_PATH="
if "!SERVICE_PATH!"=="" set "SERVICE_PATH="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

set "action="
set "json_file="
set "REMOVE_UNITS=0"
set "VERIFY_INGRESS=0"
set "PUBLIC_URL=%LIBSCRIPT_PUBLIC_URL%"
goto :parse_args_loop

REM ## parse_args_loop
REM Parses positional and flag arguments for daemonize.cmd.
:parse_args_loop
set "_DM_NEXT=:parse_args_loop"
set "_DM_SHIFT=1"
if "%~1"=="" (
    set "_DM_NEXT=:args_done"
    set "_DM_SHIFT=0"
) else (
    set "_da=%~1"
    if /i "!_da!"=="--remove" (
        set "REMOVE_UNITS=1"
    ) else if /i "!_da!"=="--uninstall" (
        set "REMOVE_UNITS=1"
    ) else if /i "!_da!"=="--verify-ingress" (
        set "VERIFY_INGRESS=1"
    ) else if /i "!_da!"=="--remediate" (
        set "_DM_SHIFT=1"
    ) else if /i "!_da:~0,13!"=="--public-url=" (
        set "PUBLIC_URL=!_da:~13!"
        set "VERIFY_INGRESS=1"
    ) else if /i "!_da!"=="--public-url" (
        set "PUBLIC_URL=%~2"
        set "VERIFY_INGRESS=1"
        set "_DM_SHIFT=2"
    ) else if "!action!"=="" (
        set "action=!_da!"
    ) else if "!json_file!"=="" (
        set "json_file=!_da!"
    )
)
if "!_DM_SHIFT!"=="1" shift
if "!_DM_SHIFT!"=="2" (
    shift
    shift
)
goto !_DM_NEXT!

REM ## args_done
REM Finalizes action normalization after argument parsing.
:args_done
if /i "!action!"=="remove" set "action=uninstall"
if /i "!action!"=="uninstall-service" set "action=uninstall"
if /i "!action!"=="stop" (
    if "!REMOVE_UNITS!"=="1" set "action=uninstall"
)
if /i "!action!"=="down" (
    if "!REMOVE_UNITS!"=="1" set "action=uninstall"
)

if "!action!"=="" exit /b 0
if "!json_file!"=="" exit /b 0
if not exist "!json_file!" exit /b 0

for %%P in ("!json_file!") do set "MANIFEST_DIR=%%~dpP"
if defined MANIFEST_DIR if "!MANIFEST_DIR:~-1!"=="\" set "MANIFEST_DIR=!MANIFEST_DIR:~0,-1!"

if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" --hydrate "!json_file!"
)
if defined SERVICE_PATH set "PATH=!SERVICE_PATH!;!PATH!"
if defined SERVICE_EXTRA_PATH set "PATH=!SERVICE_EXTRA_PATH!;!PATH!"

set "DATA_BASE=!_LS_TMP!\data"
if defined LIBSCRIPT_DATA_DIR set "DATA_BASE=!LIBSCRIPT_DATA_DIR!"
if not exist "!DATA_BASE!" mkdir "!DATA_BASE!"

if /i "!action!"=="start" (
    call :apply_service_overrides
    call :cleanup_legacy_services
)
if /i "!action!"=="up" (
    call :apply_service_overrides
    call :cleanup_legacy_services
)
if /i "!action!"=="uninstall" call :cleanup_legacy_services

set "JQ_FILTER=((.services // .infrastructure.services) | if type == $t_obj then to_entries | map(.value + {name: (.value.name // .key)}) elif type == $t_arr then map(. + {name: (.name // .id)}) else [] end)[]?"

set "HEALTH_FAILED=0"

for /f "delims=" %%i in ('jq -c --arg t_obj "object" --arg t_arr "array" "!JQ_FILTER!" "!json_file!" 2^>nul') do (
    set "svc=%%i"
    call :process_service
)
if /i "!action!"=="health" (
    if "!VERIFY_INGRESS!"=="1" call :verify_public_ingress
    if "!HEALTH_FAILED!"=="1" exit /b 1
)
exit /b 0

REM ## apply_service_overrides
REM Applies declarative service_overrides from the manifest (including GGML_BACKEND_AMX=0 and OLLAMA_* CPU defaults for ollama).
:apply_service_overrides
where jq >nul 2>&1
if errorlevel 1 exit /b 0
for /f "delims=" %%S in ('jq -r "((.infrastructure.service_overrides // {}) * (.service_overrides // {})) | keys[]?" "!json_file!" 2^>nul') do (
    set "_aso_svc=%%S"
    call :apply_one_service_override
)
exit /b 0

REM ## apply_one_service_override
REM Applies overrides and default CPU/AMX safety variables for a single service in _aso_svc.
:apply_one_service_override
if "!_aso_svc!"=="" exit /b 0
for /f "delims=" %%K in ('jq -r --arg s "!_aso_svc!" --arg eq "=" "((.infrastructure.service_overrides[$s] // {}) * (.service_overrides[$s] // {})) | to_entries[]? | .key + $eq + (.value | tostring)" "!json_file!" 2^>nul') do (
    set "_aso_kv=%%K"
    call :apply_single_override_kv
)
if /i "!_aso_svc!"=="ollama" (
    if not "!OLLAMA_MODELS_DIR!"=="" (
        if not "!OLLAMA_MODELS_DIR:~0,1!"=="/" if not "!OLLAMA_MODELS_DIR:~0,1!"=="\" if not "!OLLAMA_MODELS_DIR:~1,1!"==":" set "OLLAMA_MODELS_DIR="
    )
    set "_aso_def_mdir=!OLLAMA_MODELS_DIR!"
    if "!_aso_def_mdir!"=="" (
        if not "!DATA_DISK_MOUNT!"=="" (
            set "_aso_def_mdir=!DATA_DISK_MOUNT!/ollama_models"
        ) else if not "!DATA_MOUNT_DIR!"=="" (
            set "_aso_def_mdir=!DATA_MOUNT_DIR!/ollama_models"
        ) else (
            set "_aso_def_mdir=/mnt/data/ollama_models"
        )
    )
    set "_aso_om=!OLLAMA_MODELS!"
    if not "!_aso_om!"=="" (
        if not "!_aso_om:~0,1!"=="/" if not "!_aso_om:~0,1!"=="\" if not "!_aso_om:~1,1!"==":" set "_aso_om=!_aso_def_mdir!"
    ) else (
        set "_aso_om=!_aso_def_mdir!"
    )
    set "_aso_oh=!OLLAMA_HOST!"
    if "!_aso_oh!"=="" set "_aso_oh=127.0.0.1:11434"
    set "_aso_oh=!_aso_oh:http://=!"
    set "_aso_oh=!_aso_oh:https://=!"
    if "!_aso_oh:~-1!"=="/" set "_aso_oh=!_aso_oh:~0,-1!"
    if /i "!_aso_oh:~-3!"=="/v1" set "_aso_oh=!_aso_oh:~0,-3!"
    if "!_aso_oh:~-1!"=="/" set "_aso_oh=!_aso_oh:~0,-1!"
    if "%GGML_BACKEND_AMX%"=="" set "GGML_BACKEND_AMX=0"
    if "%OLLAMA_FLASH_ATTENTION%"=="" set "OLLAMA_FLASH_ATTENTION=0"
    if "%OLLAMA_KV_CACHE_TYPE%"=="" set "OLLAMA_KV_CACHE_TYPE=f16"
    if "%OLLAMA_CONTEXT_LENGTH%"=="" set "OLLAMA_CONTEXT_LENGTH=2048"
    if "%OLLAMA_MAX_QUEUE%"=="" set "OLLAMA_MAX_QUEUE=16"
    if "%OLLAMA_KEEP_ALIVE%"=="" set "OLLAMA_KEEP_ALIVE=10m"
    if "%OLLAMA_MAX_LOADED_MODELS%"=="" set "OLLAMA_MAX_LOADED_MODELS=1"
    if "%OLLAMA_NUM_PARALLEL%"=="" set "OLLAMA_NUM_PARALLEL=1"
    where nvidia-smi >nul 2>&1
    if errorlevel 1 (
        if "%OLLAMA_LLM_LIBRARY%"=="" set "OLLAMA_LLM_LIBRARY=cpu_avx2"
        if "%OLLAMA_NUM_GPU%"=="" set "OLLAMA_NUM_GPU=0"
    )
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" override-env "ollama" "OLLAMA_MODELS=!_aso_om!" "OLLAMA_HOST=!_aso_oh!" "GGML_BACKEND_AMX=!GGML_BACKEND_AMX!" "OLLAMA_FLASH_ATTENTION=!OLLAMA_FLASH_ATTENTION!" "OLLAMA_KV_CACHE_TYPE=!OLLAMA_KV_CACHE_TYPE!" "OLLAMA_CONTEXT_LENGTH=!OLLAMA_CONTEXT_LENGTH!" "OLLAMA_MAX_QUEUE=!OLLAMA_MAX_QUEUE!" "OLLAMA_KEEP_ALIVE=!OLLAMA_KEEP_ALIVE!" "OLLAMA_MAX_LOADED_MODELS=!OLLAMA_MAX_LOADED_MODELS!" "OLLAMA_NUM_PARALLEL=!OLLAMA_NUM_PARALLEL!" "OLLAMA_LLM_LIBRARY=!OLLAMA_LLM_LIBRARY!" "OLLAMA_NUM_GPU=!OLLAMA_NUM_GPU!" >nul 2>&1
)
exit /b 0

REM ## apply_single_override_kv
REM Sanitizes and applies a single key=value override pair in _aso_kv for _aso_svc.
:apply_single_override_kv
if not defined _aso_kv exit /b 0
if /i "!_aso_svc!"=="ollama" (
    if /i "!_aso_kv:~0,14!"=="OLLAMA_MODELS=" (
        set "_aso_v=!_aso_kv:~14!"
        if not "!_aso_v:~0,1!"=="/" if not "!_aso_v:~0,1!"=="\" if not "!_aso_v:~1,1!"==":" exit /b 0
    )
    if /i "!_aso_kv:~0,12!"=="OLLAMA_HOST=" (
        set "_aso_v=!_aso_kv:~12!"
        set "_aso_v=!_aso_v:http://=!"
        set "_aso_v=!_aso_v:https://=!"
        if "!_aso_v:~-1!"=="/" set "_aso_v=!_aso_v:~0,-1!"
        if /i "!_aso_v:~-3!"=="/v1" set "_aso_v=!_aso_v:~0,-3!"
        if "!_aso_v:~-1!"=="/" set "_aso_v=!_aso_v:~0,-1!"
        set "_aso_kv=OLLAMA_HOST=!_aso_v!"
    )
)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" override-env "!_aso_svc!" "!_aso_kv!" >nul 2>&1
exit /b 0

REM ## _dm_path_contains
REM Returns 0 if semicolon-delimited PATH (%~1) already contains directory (%~2).
:_dm_path_contains
echo ";%~1;" | findstr /I /C:";%~2;" >nul 2>&1
exit /b !errorlevel!

REM ## cleanup_legacy_services
REM Stops and removes any legacy service names declared in the manifest.
:cleanup_legacy_services
for /f "delims=" %%L in ('jq -r "((.legacy_service_names // []) + (.infrastructure.legacy_service_names // [])) | unique | .[]?" "!json_file!" 2^>nul') do (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" uninstall "%%L" >nul 2>&1
)
exit /b 0

REM ## process_service
REM Processes a single service entry for the requested lifecycle action.
:process_service
set "name="
set "cmd="
set "raw_wd=."
for /f "delims=" %%n in ('echo !svc! ^| jq -r ".name // empty" 2^>nul') do set "name=%%n"
if /i "%LIBSCRIPT_ENV%"=="development" (
    for /f "delims=" %%c in ('echo !svc! ^| jq -r ".dev_command // .command // empty" 2^>nul') do set "cmd=%%c"
) else (
    for /f "delims=" %%c in ('echo !svc! ^| jq -r ".production_command // .command // empty" 2^>nul') do set "cmd=%%c"
)
for /f "delims=" %%w in ('echo !svc! ^| jq -r --arg d "." ".working_dir // .working_directory // .cwd // $d" 2^>nul') do set "raw_wd=%%w"

if "!name!"=="" exit /b 0

set "svc_data=!DATA_BASE!\!name!"
if not exist "!svc_data!" mkdir "!svc_data!"
set "runner_file=!svc_data!\run_!name!.cmd"
set "log_file=!svc_data!\service.log"
set "pid_file=!svc_data!\service.pid"

if /i "!action!"=="uninstall" (
    call :do_uninstall
    exit /b !errorlevel!
)
if "!cmd!"=="" exit /b 0

set "svc_workdir=!MANIFEST_DIR!"
if not "!raw_wd!"=="." (
    if "!raw_wd:~1,1!"==":" (
        set "svc_workdir=!raw_wd!"
    ) else (
        set "svc_workdir=!MANIFEST_DIR!\!raw_wd:/=\!"
    )
)

if /i "!action!"=="start" (
    call :do_start
    exit /b !errorlevel!
)
if /i "!action!"=="up" (
    call :do_start
    exit /b !errorlevel!
)
if /i "!action!"=="stop" (
    call :do_stop
    exit /b !errorlevel!
)
if /i "!action!"=="down" (
    call :do_stop
    exit /b !errorlevel!
)
if /i "!action!"=="status" (
    call :do_status
    exit /b !errorlevel!
)
if /i "!action!"=="health" (
    call :do_health
    exit /b !errorlevel!
)
if /i "!action!"=="logs" (
    call :do_logs
    exit /b !errorlevel!
)
exit /b 0

REM ## do_uninstall
REM Stops and uninstalls the target service and removes its runner and PID files.
:do_uninstall
echo [INFO] [DAEMON] [UNINSTALL] Removing service unit '!name!'...
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" uninstall "!name!" >nul 2>&1
if exist "!pid_file!" del /f /q "!pid_file!" >nul 2>&1
if exist "!runner_file!" del /f /q "!runner_file!" >nul 2>&1
echo [INFO] [DAEMON] [UNINSTALL] Removed service unit '!name!'.
exit /b 0

REM ## do_start
REM Generates an isolated runner script, delegates registration to service_install.cmd, and starts the service.
:do_start
set "_DM_RT_FP=!cmd!_!LIBSCRIPT_APP_HASH!"
if exist "!pid_file!" (
    echo [INFO] [DAEMON] [RESTART] Restarting service '!name!' ^(workdir: !svc_workdir!^)...
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" stop "!name!" >nul 2>&1
    taskkill /fi "WINDOWTITLE eq !name!" /f >nul 2>&1
) else (
    echo [INFO] [DAEMON] [START] Starting service '!name!' ^(workdir: !svc_workdir!^)...
)
> "!svc_data!\runtime.sha256" echo.!_DM_RT_FP!
REM wincheck disable=CMD2013
set "LIBSCRIPT_SERVICE_MANIFEST_DIR=!MANIFEST_DIR!"
set "LIBSCRIPT_SERVICE_ENV_FILES="
for /f "delims=" %%f in ('echo !svc! ^| jq -r ".env_files[]?" 2^>nul') do (
    if "!LIBSCRIPT_SERVICE_ENV_FILES!"=="" (
        set "LIBSCRIPT_SERVICE_ENV_FILES=%%f"
    ) else (
        set "LIBSCRIPT_SERVICE_ENV_FILES=!LIBSCRIPT_SERVICE_ENV_FILES!;%%f"
    )
)
REM wincheck disable=CMD2013
set "LIBSCRIPT_SERVICE_ENV_JSON=!svc!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" install "!name!" "!cmd!" "!svc_workdir!" "!name! service"
set "LIBSCRIPT_SERVICE_ENV_FILES="
REM wincheck disable=CMD2013
set "LIBSCRIPT_SERVICE_ENV_JSON="

start "!name!" /B cmd.exe /v:on /c "!runner_file!" <nul
echo running > "!pid_file!"
echo [INFO] [DAEMON] [ACTIVE] Service '!name!' is running.
exit /b 0

REM ## do_stop
REM Stops the target background service via service.cmd and removes its PID marker.
:do_stop
echo [INFO] [DAEMON] [STOP] Stopping service '!name!'...
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" stop "!name!" >nul 2>&1
taskkill /fi "WINDOWTITLE eq !name!" /f >nul 2>&1
if exist "!pid_file!" del /f /q "!pid_file!" >nul 2>&1
echo [INFO] [DAEMON] [STOP] Stopped service '!name!'.
exit /b 0

REM ## do_status
REM Checks whether the target service is currently active.
:do_status
if exist "!pid_file!" (
    echo [RUNNING] !name!
) else (
    echo [STOPPED] !name!
)
exit /b 0

REM ## do_health
REM Performs deep health checks on the target service (PID, command, URL, expect_json, port).
:do_health
if not exist "!pid_file!" (
    echo [STOPPED] !name!
    set "HEALTH_FAILED=1"
    exit /b 0
)
echo [RUNNING] !name!
set "hc_cmd="
set "hc_url="
set "hc_expect_status="
set "hc_expect_json="
set "hc_retries=15"
set "hc_interval=2"
set "hc_timeout=5"
set "svc_port="

for /f "delims=" %%c in ('echo !svc! ^| jq -r --arg ts "string" --arg to "object" "(.health_check // .healthcheck) as $hc | if ($hc | type) == $ts then $hc elif ($hc | type) == $to then ($hc.command // empty) else empty end" 2^>nul') do set "hc_cmd=%%c"
for /f "delims=" %%u in ('echo !svc! ^| jq -r --arg to "object" "(.health_check // .healthcheck) as $hc | if ($hc | type) == $to then ($hc.url // empty) else empty end" 2^>nul') do set "hc_url=%%u"
for /f "delims=" %%s in ('echo !svc! ^| jq -r --arg to "object" "(.health_check // .healthcheck) as $hc | if ($hc | type) == $to then ($hc.expect_status // empty) else empty end" 2^>nul') do set "hc_expect_status=%%s"
for /f "delims=" %%j in ('echo !svc! ^| jq -r --arg to "object" "(.health_check // .healthcheck) as $hc | if ($hc | type) == $to then ($hc.expect_json // empty) else empty end" 2^>nul') do set "hc_expect_json=%%j"
for /f "delims=" %%r in ('echo !svc! ^| jq -r --arg to "object" "(.health_check // .healthcheck) as $hc | if ($hc | type) == $to then ($hc.retries // 15) else 15 end" 2^>nul') do set "hc_retries=%%r"
for /f "delims=" %%t in ('echo !svc! ^| jq -r --arg to "object" "(.health_check // .healthcheck) as $hc | if ($hc | type) == $to then ($hc.interval // 2) else 2 end" 2^>nul') do set "hc_interval=%%t"
for /f "delims=" %%o in ('echo !svc! ^| jq -r --arg to "object" "(.health_check // .healthcheck) as $hc | if ($hc | type) == $to then ($hc.timeout // 5) else 5 end" 2^>nul') do set "hc_timeout=%%o"
for /f "delims=" %%p in ('echo !svc! ^| jq -r ".port // empty" 2^>nul') do set "svc_port=%%p"

if not "!hc_cmd!"=="" (
    if exist "!MANIFEST_DIR!\.env.libscript" (
        for /f "usebackq tokens=1* delims==" %%A in ("!MANIFEST_DIR!\.env.libscript") do (
            if not "%%A"=="" (
                set "_k=%%A"
                if not "!_k:~0,1!"=="#" (
                    REM wincheck disable=CMD2013
                    set "%%A=%%B"
                )
            )
        )
    )
    for /f "delims=" %%e in ('echo !svc! ^| jq -r --arg eq "=" "(.env // .environment // {}) | to_entries[]? | .key + $eq + (.value | tostring)" 2^>nul') do (
        set "%%e"
    )
    for %%B in ("!svc_workdir!\.venv\Scripts" "!svc_workdir!\node_modules\.bin" "!MANIFEST_DIR!\.venv\Scripts" "!MANIFEST_DIR!\node_modules\.bin") do (
        if exist "%%~fB" (
            call :_dm_path_contains "!PATH!" "%%~fB"
            if errorlevel 1 set "PATH=%%~fB;!PATH!"
        )
    )
    pushd "!svc_workdir!"
    cmd.exe /c "!hc_cmd!"
    if errorlevel 1 (
        echo [ERROR] Health check command failed for service '!name!': !hc_cmd! >&2
        set "HEALTH_FAILED=1"
    )
    popd
)

if not "!hc_url!"=="" (
    call :poll_hc_url
) else if "!hc_cmd!"=="" (
    if not "!svc_port!"=="" (
        call :poll_svc_port
    )
)
exit /b 0

REM ## poll_svc_port
REM Polls the service TCP/HTTP port with retries and interval backoff.
:poll_svc_port
where curl >nul 2>&1
if errorlevel 1 exit /b 0
set "port_attempt=1"
goto :poll_port_loop
REM ## poll_port_loop
REM Performs a single TCP/HTTP port readiness poll iteration.
:poll_port_loop
curl -s -m !hc_timeout! -o nul "http://127.0.0.1:!svc_port!" 2>nul
if not errorlevel 1 exit /b 0
set "_PPL_NEXT=:poll_port_fail"
if "!port_attempt!" lss "!hc_retries!" (
    timeout /t !hc_interval! /nobreak >nul 2>&1
    set /a port_attempt+=1
    set "_PPL_NEXT=:poll_port_loop"
)
goto !_PPL_NEXT!
REM ## poll_port_fail
REM Records port health check failure when all poll attempts time out.
:poll_port_fail
echo [ERROR] Port check failed for service '!name!' on 127.0.0.1:!svc_port! >&2
set "HEALTH_FAILED=1"
exit /b 0

REM ## poll_hc_url
REM Polls the configured health check URL and validates status and JSON payload assertions.
:poll_hc_url
set "hc_attempt=1"
set "hc_url_ok=0"
set "hc_body_file=!svc_data!\hc_body.json"
goto :poll_hc_loop
REM ## poll_hc_loop
REM Performs a single HTTP poll iteration against the service health URL.
:poll_hc_loop
if exist "!hc_body_file!" del /f /q "!hc_body_file!" >nul 2>&1
if not "!hc_expect_status!"=="" (
    set "hc_code=000"
    for /f "delims=" %%k in ('curl -s -m !hc_timeout! -o "!hc_body_file!" -w "%%{http_code}" "!hc_url!" 2^>nul') do set "hc_code=%%k"
    if "!hc_code!"=="!hc_expect_status!" set "hc_url_ok=1"
) else (
    curl -sf -m !hc_timeout! -o "!hc_body_file!" "!hc_url!" 2>nul
    if not errorlevel 1 set "hc_url_ok=1"
)
set "_PHL_NEXT=:poll_hc_done"
if "!hc_url_ok!"=="0" (
    if "!hc_attempt!" lss "!hc_retries!" (
        timeout /t !hc_interval! /nobreak >nul 2>&1
        set /a hc_attempt+=1
        set "_PHL_NEXT=:poll_hc_loop"
    )
)
goto !_PHL_NEXT!
REM ## poll_hc_done
REM Evaluates final poll results and optional jq JSON assertions.
:poll_hc_done
if "!hc_url_ok!"=="0" (
    echo [ERROR] Health check URL failed for service '!name!': !hc_url! >&2
    set "HEALTH_FAILED=1"
    if exist "!hc_body_file!" del /f /q "!hc_body_file!" >nul 2>&1
    exit /b 0
)
if not "!hc_expect_json!"=="" (
    jq -e "!hc_expect_json!" "!hc_body_file!" >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Health check expect_json failed for service '!name!': !hc_expect_json! >&2
        set "HEALTH_FAILED=1"
    )
)
if exist "!hc_body_file!" del /f /q "!hc_body_file!" >nul 2>&1
exit /b 0

REM ## verify_public_ingress
REM Polls the public HTTPS ingress URL and verifies HTML content and public health endpoints when --verify-ingress is set.
:verify_public_ingress
set "_ing_domain=!PUBLIC_URL!"
if "!_ing_domain!"=="" (
    for /f "delims=" %%D in ('jq -r ".ingress.domain // .domain // empty" "!json_file!" 2^>nul') do set "_ing_domain=%%D"
)
if "!_ing_domain!"=="" exit /b 0
set "_ing_base=https://!_ing_domain!"
if /i "!_ing_domain:~0,7!"=="http://" set "_ing_base=!_ing_domain!"
if /i "!_ing_domain:~0,8!"=="https://" set "_ing_base=!_ing_domain!"
if "!_ing_base:~-1!"=="/" set "_ing_base=!_ing_base:~0,-1!"
set "_ing_host=!_ing_base:https://=!"
set "_ing_host=!_ing_host:http://=!"
for /f "tokens=1 delims=/:" %%H in ("!_ing_host!") do set "_ing_host=%%H"
set "_expect_html="
for /f "delims=" %%H in ('jq -r ".ingress.expect_html // empty" "!json_file!" 2^>nul') do set "_expect_html=%%H"
set "_ing_tls="
for /f "delims=" %%T in ('jq -r ".ingress.tls // empty" "!json_file!" 2^>nul') do set "_ing_tls=%%T"
set "_ing_cert_store=%CERT_STORE_DIR%"
if "!_ing_cert_store!"=="" (
    set "_ing_def_mount=%DATA_DISK_MOUNT%"
    if "!_ing_def_mount!"=="" set "_ing_def_mount=%DATA_MOUNT_DIR%"
    if "!_ing_def_mount!"=="" set "_ing_def_mount=/mnt/data"
    set "_ing_cert_store=!_ing_def_mount!/certs"
)
for /f "delims=" %%C in ('jq -r ".ingress.cert_store_dir // empty" "!json_file!" 2^>nul') do if not "%%C"=="" set "_ing_cert_store=%%C"
set "_curl_tls_flag=-k"
if /i "!_ing_tls!"=="letsencrypt" (
    set "_curl_tls_flag="
    set "_le_fc=!_ing_cert_store!\live\!_ing_host!\fullchain.pem"
    set "_le_pk=!_ing_cert_store!\live\!_ing_host!\privkey.pem"
    if not exist "!_le_fc!" (
        echo [ERROR] Persisted Let's Encrypt certificate missing at !_le_fc! >&2
        set "HEALTH_FAILED=1"
    ) else if not exist "!_le_pk!" (
        echo [ERROR] Persisted Let's Encrypt private key missing at !_le_pk! >&2
        set "HEALTH_FAILED=1"
    ) else (
        where openssl >nul 2>&1
        if not errorlevel 1 (
            openssl x509 -checkend 0 -noout -in "!_le_fc!" >nul 2>&1
            if errorlevel 1 (
                echo [ERROR] Certificate at !_le_fc! is expired >&2
                set "HEALTH_FAILED=1"
            )
        )
    )
)
set "_ing_html_file=!DATA_BASE!\ingress_check.html"
curl !_curl_tls_flag! -sfL -m 10 -o "!_ing_html_file!" "!_ing_base!" 2>nul
if errorlevel 1 (
    curl !_curl_tls_flag! -sfL -m 10 --resolve "!_ing_host!:443:127.0.0.1" --resolve "!_ing_host!:80:127.0.0.1" -o "!_ing_html_file!" "!_ing_base!" 2>nul
)
if errorlevel 1 (
    echo [ERROR] Public ingress unreachable at !_ing_base! >&2
    set "HEALTH_FAILED=1"
    exit /b 0
)
if not "!_expect_html!"=="" (
    findstr /C:"!_expect_html!" "!_ing_html_file!" >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Public ingress at !_ing_base! did not match expect_html '!_expect_html!' >&2
        set "HEALTH_FAILED=1"
    )
)
if exist "!_ing_html_file!" del /f /q "!_ing_html_file!" >nul 2>&1
for /f "delims=" %%s in ('jq -c --arg t_obj "object" --arg t_arr "array" "!JQ_FILTER!" "!json_file!" 2^>nul') do (
    set "_ing_svc=%%s"
    call :verify_public_service_hc
)
exit /b 0

REM ## verify_public_service_hc
REM Verifies the public HTTPS health check endpoint and expect_json assertion for a single service.
:verify_public_service_hc
set "_s_url="
set "_s_json="
for /f "delims=" %%u in ('echo !_ing_svc! ^| jq -r --arg to "object" "(.health_check // .healthcheck) as $hc | if ($hc | type) == $to then ($hc.url // empty) else empty end" 2^>nul') do set "_s_url=%%u"
for /f "delims=" %%j in ('echo !_ing_svc! ^| jq -r --arg to "object" "(.health_check // .healthcheck) as $hc | if ($hc | type) == $to then ($hc.expect_json // empty) else empty end" 2^>nul') do set "_s_json=%%j"
if "!_s_url!"=="" exit /b 0
set "_s_path="
for /f "delims=" %%p in ('echo !_s_url! ^| jq -Rr --arg pat "^https?://[^/]+" --arg e "" "sub($pat; $e)" 2^>nul') do set "_s_path=%%p"
if "!_s_path!"=="" exit /b 0
if "!_s_path!"=="/" exit /b 0
set "_pub_hc_url=!_ing_base!!_s_path!"
set "_pub_hc_file=!DATA_BASE!\pub_hc_body.json"
curl !_curl_tls_flag! -sfL -m 10 -o "!_pub_hc_file!" "!_pub_hc_url!" 2>nul
if errorlevel 1 (
    curl !_curl_tls_flag! -sfL -m 10 --resolve "!_ing_host!:443:127.0.0.1" --resolve "!_ing_host!:80:127.0.0.1" -o "!_pub_hc_file!" "!_pub_hc_url!" 2>nul
)
if errorlevel 1 (
    echo [ERROR] Public health endpoint unreachable: !_pub_hc_url! >&2
    set "HEALTH_FAILED=1"
    exit /b 0
)
if not "!_s_json!"=="" (
    jq -e "!_s_json!" "!_pub_hc_file!" >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Public health JSON assertion failed for !_pub_hc_url!: !_s_json! >&2
        set "HEALTH_FAILED=1"
    )
)
if exist "!_pub_hc_file!" del /f /q "!_pub_hc_file!" >nul 2>&1
exit /b 0

REM ## do_logs
REM Outputs the tail of the service log file or Windows Service logs.
:do_logs
if exist "!log_file!" (
    echo === !name! ^(!log_file!^) ===
    type "!log_file!"
) else (
    echo === !name! ^(service logs^) ===
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" logs "!name!"
)
exit /b 0
