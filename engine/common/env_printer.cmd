@echo off
REM # env_printer.cmd
REM ## Overview
REM Environment variable exporter and formatting utility for LibScript on Windows. Supports emitting single-component or manifest-wide environment configurations in cmd, powershell, json, docker, and posix formats.
REM ## Usage
REM env_printer.cmd [FORMAT] [PREFIX_PATH] [COMP_DIR] env_printer.cmd --manifest [MANIFEST_FILE] [FORMAT]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!COMP_DIR!"=="" set "COMP_DIR="
if "!SERVICE_USER!"=="" set "SERVICE_USER="
if "!OLLAMA_MODEL_LIST!"=="" set "OLLAMA_MODEL_LIST="
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
if "!LIBSCRIPT_BASE_DIR!"=="" set "LIBSCRIPT_BASE_DIR="
if "!NODEJS_VERSION!"=="" set "NODEJS_VERSION="
if "!PYTHON_VERSION!"=="" set "PYTHON_VERSION="
if "!PYTHONHOME!"=="" set "PYTHONHOME="
if "!PYTHONPATH!"=="" set "PYTHONPATH="
if "!PYTHON_VENV!"=="" set "PYTHON_VENV="
if "!VIRTUAL_ENV!"=="" set "VIRTUAL_ENV="
if "!GOROOT!"=="" set "GOROOT="
if "!GO_VERSION!"=="" set "GO_VERSION="
if "!JAVA_HOME!"=="" set "JAVA_HOME="
if "!JAVA_VERSION!"=="" set "JAVA_VERSION="
if "!RUST_VERSION!"=="" set "RUST_VERSION="
if "!CARGO_HOME!"=="" set "CARGO_HOME="
if "!RUSTUP_HOME!"=="" set "RUSTUP_HOME="
if "!PHP_VERSION!"=="" set "PHP_VERSION="
if "!RUBY_VERSION!"=="" set "RUBY_VERSION="
if "!UV_VERSION!"=="" set "UV_VERSION="
if "!UV_BIN!"=="" set "UV_BIN="
if "!NPX_BIN!"=="" set "NPX_BIN="
if "!POSTGRES_VERSION!"=="" set "POSTGRES_VERSION="
if "!POSTGRESQL_VERSION!"=="" set "POSTGRESQL_VERSION="
if "!POSTGRES_USER!"=="" set "POSTGRES_USER="
if "!POSTGRES_PASSWORD!"=="" set "POSTGRES_PASSWORD="
if "!POSTGRES_HOST!"=="" set "POSTGRES_HOST="
if "!POSTGRES_PORT!"=="" set "POSTGRES_PORT="
if "!POSTGRES_DB!"=="" set "POSTGRES_DB="
if "!POSTGRES_URL!"=="" set "POSTGRES_URL="
if "!POSTGRES_DATA_DIR!"=="" set "POSTGRES_DATA_DIR="
if "!PGDATA!"=="" set "PGDATA="
if "!DATABASE_URL!"=="" set "DATABASE_URL="
if "!DUCKDB_PATH!"=="" set "DUCKDB_PATH="
if "!SQLITE_PATH!"=="" set "SQLITE_PATH="
if "!REDIS_URL!"=="" set "REDIS_URL="
if "!VALKEY_URL!"=="" set "VALKEY_URL="
if "!VALKEY_DATA_DIR!"=="" set "VALKEY_DATA_DIR="
if "!REDIS_DATA_DIR!"=="" set "REDIS_DATA_DIR="
if "!DATA_MOUNT_DIR!"=="" set "DATA_MOUNT_DIR="
if "!DATA_DISK_MOUNT!"=="" set "DATA_DISK_MOUNT="
if "!OLLAMA_MODELS_DIR!"=="" set "OLLAMA_MODELS_DIR="
if "!OLLAMA_MODELS!"=="" set "OLLAMA_MODELS="
if "!OLLAMA_HOST!"=="" set "OLLAMA_HOST="
if "!OLLAMA_NUM_PARALLEL!"=="" set "OLLAMA_NUM_PARALLEL="
if "!OLLAMA_MAX_LOADED_MODELS!"=="" set "OLLAMA_MAX_LOADED_MODELS="
if "!OLLAMA_FLASH_ATTENTION!"=="" set "OLLAMA_FLASH_ATTENTION="
if "!OLLAMA_KV_CACHE_TYPE!"=="" set "OLLAMA_KV_CACHE_TYPE="
if "!OLLAMA_CONTEXT_LENGTH!"=="" set "OLLAMA_CONTEXT_LENGTH="
if "!OLLAMA_MAX_QUEUE!"=="" set "OLLAMA_MAX_QUEUE="
if "!OLLAMA_KEEP_ALIVE!"=="" set "OLLAMA_KEEP_ALIVE="
if "!GGML_BACKEND_AMX!"=="" set "GGML_BACKEND_AMX="
if "!OLLAMA_LLM_LIBRARY!"=="" set "OLLAMA_LLM_LIBRARY="
if "!OLLAMA_NUM_GPU!"=="" set "OLLAMA_NUM_GPU="
if "!REMOTE_USER!"=="" set "REMOTE_USER="
if "!REMOTE_GROUP!"=="" set "REMOTE_GROUP="
if "!REMOTE_HOME!"=="" set "REMOTE_HOME="
if "!REMOTE_APP_DIR!"=="" set "REMOTE_APP_DIR="
if "!SERVICE_EXTRA_PATH!"=="" set "SERVICE_EXTRA_PATH="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

set "_EP_TARGET=:do_single"
if /i "%~1"=="--hydrate" set "_EP_TARGET=:do_hydrate"
if /i "%~1"=="--manifest" set "_EP_TARGET=:do_manifest"
if /i "%~1"=="--expand" set "_EP_TARGET=:do_expand"
goto !_EP_TARGET!

REM ## do_single
REM Emits PATH statements for a single component prefix or COMP_DIR in the requested output format.
:do_single
set "FORMAT=%~1"
if "%FORMAT%"=="" set "FORMAT=cmd"
set "PREFIX_PATH=%~2"
set "TARGET_COMP_DIR=%~3"
if "%TARGET_COMP_DIR%"=="" set "TARGET_COMP_DIR=%COMP_DIR%"

if /i "%FORMAT%"=="dockerfile" set "FORMAT=docker"
if /i "%FORMAT%"=="envfile" set "FORMAT=docker_compose"
if /i "%FORMAT%"=="dotenv" set "FORMAT=docker_compose"
if /i "%FORMAT%"=="ps1" set "FORMAT=powershell"

set "_OLD_SINGLE_PATH=!PATH!"
if not "%TARGET_COMP_DIR%"=="" (
    if exist "!TARGET_COMP_DIR!\env.cmd" (
        set "STACK="
        call "!TARGET_COMP_DIR!\env.cmd"
    )
)
if not "%PREFIX_PATH%"=="" (
    call :emit_path "!FORMAT!" "!PREFIX_PATH!\bin"
    if exist "!PREFIX_PATH!\Scripts" (
        call :emit_path "!FORMAT!" "!PREFIX_PATH!\Scripts"
    )
)
for %%P in ("!PATH:;=" "!") do (
    set "_SP_ITEM=%%~P"
    if not "!_SP_ITEM!"=="" (
        call :_ep_contains ";!_OLD_SINGLE_PATH!;" ";!_SP_ITEM!;"
        if errorlevel 1 (
            if /i not "!_SP_ITEM!"=="!PREFIX_PATH!\bin" (
                call :emit_path "!FORMAT!" "!_SP_ITEM!"
            )
        )
    )
)
goto :_ep_exit_plain

REM ## do_hydrate
REM Executes manifest environment hydration and exports resolved variables to the caller scope.
:do_hydrate
set "MANIFEST_FILE=%~2"
if "!MANIFEST_FILE!"=="" set "MANIFEST_FILE=libscript.json"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!"
set "_HD_EXP_CMD=!_LS_TMP!\libscript_hd_exp_!RANDOM!_!RANDOM!.cmd"
type nul > "!_HD_EXP_CMD!"
call :hydrate_manifest "!MANIFEST_FILE!"
if defined _HM_CUSTOM_KEYS (
    for %%K in (!_HM_CUSTOM_KEYS!) do (
        REM wincheck disable=CMD2012
        if defined %%K (
            REM wincheck disable=CMD2012
            >> "!_HD_EXP_CMD!" echo set "%%K=!%%K!"
        )
    )
)
goto :_ep_export_hydrate

REM ## do_manifest
REM Prints combined environment statements for all dependencies in a manifest file.
:do_manifest
set "MANIFEST_FILE=%~2"
if "!MANIFEST_FILE!"=="" set "MANIFEST_FILE=libscript.json"
set "FORMAT=%~3"
if "!FORMAT!"=="" set "FORMAT=cmd"
call :print_manifest "!MANIFEST_FILE!" "!FORMAT!"
goto :_ep_exit_plain

REM ## do_expand
REM Expands manifest variable expressions in the named caller variable or string.
:do_expand
set "_DE_VAR=%~2"
if "!_DE_VAR!"=="" (
    set "_EP_EXP_NEXT=:_ep_exit_plain"
) else (
    call :expand_manifest_vars "!_DE_VAR!"
    REM wincheck disable=CMD2012
    set "_DE_RES=!%_DE_VAR%!"
    set "_EP_EXP_NEXT=:_ep_export_expand"
)
goto !_EP_EXP_NEXT!

REM ## _ep_contains
REM Returns 0 if string (%~1) contains literal substring (%~2) case-insensitively.
:_ep_contains
echo "%~1" | findstr /I /C:"%~2" >nul 2>&1
exit /b !errorlevel!

REM ## expand_manifest_vars
REM Expands ${VAR:-default} and ${VAR} references in the named variable while preserving quotes, backslashes, and local $_vars.
:expand_manifest_vars
set "_emv_name=%~1"
REM wincheck disable=CMD2012
set "_emv_val=!%_emv_name%!"
if "!_emv_val!"=="" exit /b 0
where jq >nul 2>&1
if errorlevel 1 exit /b 0
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!"
set "_EMV_JQ=!_LS_TMP!\ls_emv_!RANDOM!_!RANDOM!.jq"
>"!_EMV_JQ!" echo reduce range(6) as $_ ($ENV._emv_val;
>>"!_EMV_JQ!" echo   gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*):-(?<d>[^{}]*)\\}";
>>"!_EMV_JQ!" echo     if (.k ^| startswith("_")) and ((env[.k] // "") == "") then "${" + .k + ":-" + .d + "}"
>>"!_EMV_JQ!" echo     else (env[.k] // "") ^| if . == "" then .d else . end end)
>>"!_EMV_JQ!" echo   ^| gsub("\\$\\{(?<k>[A-Za-z_][A-Za-z0-9_]*)\\}";
>>"!_EMV_JQ!" echo     if (.k ^| startswith("_")) and ((env[.k] // "") == "") then "${" + .k + "}"
>>"!_EMV_JQ!" echo     else (env[.k] // "") end))
for /f "delims=" %%x in ('jq -rn -f "!_EMV_JQ!" 2^>nul') do (
    REM wincheck disable=CMD2013
    set "!_emv_name!=%%x"
)
del /f /q "!_EMV_JQ!" >nul 2>&1
exit /b 0

REM ## dedup_path
REM Deduplicates semicolon-separated entries in PATH and SERVICE_EXTRA_PATH while preserving first-seen order.
:dedup_path
set "_DP_OUT="
for %%P in ("!PATH:;=" "!") do (
    set "_DP_SEG=%%~P"
    if not "!_DP_SEG!"=="" (
        call :_ep_contains ";!_DP_OUT!;" ";!_DP_SEG!;"
        if errorlevel 1 (
            if defined _DP_OUT (
                set "_DP_OUT=!_DP_OUT!;!_DP_SEG!"
            ) else (
                set "_DP_OUT=!_DP_SEG!"
            )
        )
    )
)
if defined _DP_OUT set "PATH=!_DP_OUT!"
if defined SERVICE_EXTRA_PATH (
    set "_DP_EXTRA="
    for %%P in ("!SERVICE_EXTRA_PATH:;=" "!") do (
        set "_DP_SEG=%%~P"
        if not "!_DP_SEG!"=="" (
            call :_ep_contains ";!_DP_EXTRA!;" ";!_DP_SEG!;"
            if errorlevel 1 (
                if defined _DP_EXTRA (
                    set "_DP_EXTRA=!_DP_EXTRA!;!_DP_SEG!"
                ) else (
                    set "_DP_EXTRA=!_DP_SEG!"
                )
            )
        )
    )
    if defined _DP_EXTRA set "SERVICE_EXTRA_PATH=!_DP_EXTRA!"
)
exit /b 0

REM ## emit_path
REM Emits a PATH addition statement in the specified output format.
:emit_path
set "_FMT=%~1"
set "_BIN=%~2"
if "!_BIN!"=="" exit /b 0
if "!_FMT!"=="cmd" (
    echo echo ";%%PATH%%;" ^| findstr /i /c:";!_BIN!;" ^>nul ^|^| SET "PATH=!_BIN!;%%PATH%%"
) else if "!_FMT!"=="powershell" (
    echo if ^(^(";" + $env:PATH + ";"^) -notlike '*;!_BIN!;*'^) {
    echo   $env:PATH = "!_BIN!;" + $env:PATH
    echo }
) else if "!_FMT!"=="docker" (
    set "FWD_BIN=!_BIN:\=/!"
    echo ENV PATH="!FWD_BIN!:$PATH"
) else if "!_FMT!"=="docker_compose" (
    set "FWD_BIN=!_BIN:\=/!"
    echo PATH=!FWD_BIN!:$PATH
) else if "!_FMT!"=="json" (
    set "ESCAPED_BIN=!_BIN:\=\\!"
    echo { "PATH": "!ESCAPED_BIN!" }
) else (
    set "FWD_BIN=!_BIN:\=/!"
    echo if case ":$PATH:" in ^(*":!FWD_BIN!:"*^) false;; ^(*^) true;; esac; then
    echo   export PATH="!FWD_BIN!:$PATH"
    echo fi
)
exit /b 0

REM ## hydrate_manifest
REM Evaluates env.cmd for all dependencies declared in a manifest file.
:hydrate_manifest
set "_HM_JSON=%~1"
if not exist "!_HM_JSON!" exit /b 0
for %%F in ("!_HM_JSON!") do set "_HM_DIR=%%~dpF"
if defined _HM_DIR if "!_HM_DIR:~-1!"=="\" set "_HM_DIR=!_HM_DIR:~0,-1!"
for %%E in ("!_HM_DIR!\.env" "!_HM_DIR!\.env.secrets" "!_HM_DIR!\.env.libscript") do (
    if exist "%%~fE" (
        for /f "usebackq tokens=1* delims==" %%A in ("%%~fE") do (
            set "_env_k=%%A"
            if not "!_env_k!"=="" if not "!_env_k:~0,1!"=="#" (
                if not defined %%A set "%%A=%%~B"
            )
        )
    )
)
if exist "!_HM_DIR!\.venv\Scripts\python.exe" (
    if "!PYTHON_VENV!"=="" set "PYTHON_VENV=!_HM_DIR!\.venv"
    if "!VIRTUAL_ENV!"=="" set "VIRTUAL_ENV=!_HM_DIR!\.venv"
)
where jq >nul 2>&1
if errorlevel 1 exit /b 0
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!"
set "_HM_CUSTOM_KEYS="
set "_HM_VARS_TMP=!_LS_TMP!\libscript_hm_vars_!RANDOM!_!RANDOM!.txt"
jq -r --arg ts "string" --arg tn "number" --arg eq "=" "((.vars // {}) * (.env // {})) | to_entries[]? | select((.value | type) == $ts or (.value | type) == $tn) | (.key + $eq + (.value | tostring))" "!_HM_JSON!" > "!_HM_VARS_TMP!" 2>nul
if exist "!_HM_VARS_TMP!" (
    for /f "usebackq tokens=1* delims==" %%A in ("!_HM_VARS_TMP!") do (
        set "_hm_vk=%%A"
        if not "!_hm_vk!"=="" (
            set "_HM_CUSTOM_KEYS=!_HM_CUSTOM_KEYS! %%A"
            if not defined %%A (
                set "%%A=%%B"
                call :expand_manifest_vars "%%A"
            )
        )
    )
    del /f /q "!_HM_VARS_TMP!" >nul 2>&1
)
set "_HM_TMP=!_LS_TMP!\libscript_hm_!RANDOM!_!RANDOM!.txt"
if exist "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "!_HM_JSON!" > "!_HM_TMP!.json" 2>nul
    jq -r --arg sp " " --arg lt "latest" ".selected[]? | .name + $sp + (.version // $lt)" "!_HM_TMP!.json" > "!_HM_TMP!" 2>nul
    if exist "!_HM_TMP!.json" del /q "!_HM_TMP!.json" >nul 2>&1
)
for %%S in ("!_HM_TMP!") do set "_HM_SIZE=%%~zS"
if "!_HM_SIZE!"=="" set "_HM_SIZE=0"
if "!_HM_SIZE!"=="0" (
    jq -r --arg pg1 "postgresql" --arg pg2 "postgres" --arg nd1 "node" --arg nd2 "nodejs" --arg rd1 "redis" --arg vk "valkey" --arg t_obj "object" --arg t_arr "array" --arg t_str "string" --arg t_num "number" --arg krt "runtime" --arg kbd "build" --arg k_opt "optional" --arg sp " " --arg lt "latest" --arg spl " latest" "def norm(n): (n | tostring | ascii_downcase) as $s | if $s == $pg1 then $pg2 elif $s == $nd1 then $nd2 elif $s == $rd1 then $vk else $s end; ([ (.dependencies // .deps // {}) | if type == $t_obj then to_entries[] | select(((.key == $krt) | not) and ((.key == $kbd) | not) and ((.key == $k_opt) | not)) | norm(.key) + $sp + (if (.value | type) == $t_obj then (.value.version // $lt) elif (.value | type) == $t_str or (.value | type) == $t_num then (.value | tostring) else $lt end) elif type == $t_arr then .[] | if type == $t_str then norm(.) + $spl elif type == $t_obj and .name then norm(.name) + $sp + (.version // $lt) else empty end else empty end ] + [ (.dependencies.runtime // [])[]? | if type == $t_str then norm(.) + $spl elif type == $t_obj and .name then norm(.name) + $sp + (.version // $lt) else empty end ] + [ ((.databases // .infrastructure.databases) | if type == $t_obj then to_entries[] | select((.value | type) == $t_obj) | norm(.value.engine // .value.type // $pg2) + $sp + (.value.version // $lt) elif type == $t_arr then .[] | select(type == $t_obj) | norm(.engine // .type // $pg2) + $sp + (.version // $lt) else empty end) ])[]" "!_HM_JSON!" > "!_HM_TMP!" 2>nul
)
if exist "!_HM_TMP!" (
    for /f "usebackq tokens=1,2" %%a in ("!_HM_TMP!") do (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VERSION=%%b"
        set "_HM_PKG_UP=%%a"
        set "_HM_PKG_UP=!_HM_PKG_UP:-=_!"
        for %%U in (A B C D E F G H I J K L M N O P Q R S T U V W X Y Z) do set "_HM_PKG_UP=!_HM_PKG_UP:%%U=%%U!"
        REM wincheck disable=CMD2013
        set "!_HM_PKG_UP!_VERSION=%%b"
        for /d %%C in ("!LIBSCRIPT_ROOT_DIR!\_lib\*") do (
            if exist "%%C\%%a\env.cmd" (
                set "STACK="
                call "%%C\%%a\env.cmd"
            )
        )
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VERSION="
    )
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_VERSION="
    del /q "!_HM_TMP!" >nul 2>&1
)
for %%V in ("!_HM_DIR!\.venv\Scripts" "!_HM_DIR!\node_modules\.bin" "%USERPROFILE%\.local\bin") do (
    if exist "%%~fV" (
        call :_ep_contains ";!PATH!;" ";%%~fV;"
        if errorlevel 1 set "PATH=%%~fV;!PATH!"
    )
)
if exist "!_HM_DIR!\.venv\Scripts\python.exe" (
    if "!VIRTUAL_ENV!"=="" set "VIRTUAL_ENV=!_HM_DIR!\.venv"
)
if "!UV_BIN!"=="" set "UV_BIN=uv"
if "!NPX_BIN!"=="" set "NPX_BIN=npx"
if "!REMOTE_USER!"=="" (
    if not "%SERVICE_USER%"=="" (
        set "REMOTE_USER=%SERVICE_USER%"
    ) else (
        set "REMOTE_USER=%USERNAME%"
    )
)
if "!REMOTE_GROUP!"=="" set "REMOTE_GROUP=!REMOTE_USER!"
if "!REMOTE_HOME!"=="" set "REMOTE_HOME=%USERPROFILE%"
if "!REMOTE_APP_DIR!"=="" set "REMOTE_APP_DIR=!_HM_DIR!"
if "!SERVICE_EXTRA_PATH!"=="" set "SERVICE_EXTRA_PATH=!REMOTE_HOME!\.local\bin;!PATH!"
for /f "delims=" %%m in ('jq -r "(.infrastructure.storage.disks // .storage.disks // [])[0].mount_path // empty" "!_HM_JSON!" 2^>nul') do (
    if not "%%m"=="" if not "%%m"=="null" (
        if "!DATA_MOUNT_DIR!"=="" set "DATA_MOUNT_DIR=%%m"
        if "!DATA_DISK_MOUNT!"=="" set "DATA_DISK_MOUNT=%%m"
    )
)
if not "!OLLAMA_MODELS_DIR!"=="" (
    if not "!OLLAMA_MODELS_DIR:~0,1!"=="/" if not "!OLLAMA_MODELS_DIR:~0,1!"=="\" if not "!OLLAMA_MODELS_DIR:~1,1!"==":" set "OLLAMA_MODELS_DIR="
)
set "_HM_DEF_MOUNT=!DATA_DISK_MOUNT!"
if "!_HM_DEF_MOUNT!"=="" set "_HM_DEF_MOUNT=!DATA_MOUNT_DIR!"
if not "!_HM_DEF_MOUNT!"=="" (
    if "!OLLAMA_MODELS_DIR!"=="" set "OLLAMA_MODELS_DIR=!_HM_DEF_MOUNT!/ollama_models"
)
if defined OLLAMA_MODEL_LIST (
    if exist "!_HM_DIR!\.env.libscript" (
        findstr /v /b /c:"OLLAMA_MODELS=/" /c:"OLLAMA_MODELS=\" "!_HM_DIR!\.env.libscript" > "!_HM_DIR!\.env.libscript.tmp" 2>nul
        move /y "!_HM_DIR!\.env.libscript.tmp" "!_HM_DIR!\.env.libscript" >nul 2>&1 || exit /b 1
    )
    if defined OLLAMA_MODELS (
        if "!OLLAMA_MODELS:~0,1!"=="/" (
            if "!OLLAMA_MODELS_DIR!"=="" set "OLLAMA_MODELS_DIR=!OLLAMA_MODELS!"
            set "OLLAMA_MODELS="
        ) else if "!OLLAMA_MODELS:~1,1!"==":" (
            if "!OLLAMA_MODELS_DIR!"=="" set "OLLAMA_MODELS_DIR=!OLLAMA_MODELS!"
            set "OLLAMA_MODELS="
        )
    )
)
call :dedup_path
exit /b 0

REM ## emit_var
REM Emits a single key=value environment variable in the specified output format.
:emit_var
set "_EV_FMT=%~1"
set "_EV_KEY=%~2"
set "_EV_VAL=%~3"
if "!_EV_KEY!"=="" exit /b 0
if "!_EV_VAL!"=="" exit /b 0
if /i "!_EV_FMT!"=="cmd" (
    echo SET "!_EV_KEY!=!_EV_VAL!"
) else if /i "!_EV_FMT!"=="powershell" (
    echo $env:!_EV_KEY!="!_EV_VAL!"
) else if /i "!_EV_FMT!"=="docker" (
    echo ENV !_EV_KEY!="!_EV_VAL!"
) else if /i "!_EV_FMT!"=="docker_compose" (
    echo.!_EV_KEY!=!_EV_VAL!
) else if /i "!_EV_FMT!"=="dotenv" (
    echo.!_EV_KEY!=!_EV_VAL!
) else if /i "!_EV_FMT!"=="json" (
    echo { "!_EV_KEY!": "!_EV_VAL:\=\\!" }
) else (
    echo export !_EV_KEY!="!_EV_VAL!"
)
exit /b 0

REM ## print_manifest
REM Prints the combined environment statements for all dependencies in a manifest file.
:print_manifest
set "_PM_JSON=%~1"
set "_PM_FMT=%~2"
if not exist "!_PM_JSON!" exit /b 1
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
where jq >nul 2>&1
if errorlevel 1 exit /b 1
if /i "!_PM_FMT!"=="dockerfile" set "_PM_FMT=docker"
if /i "!_PM_FMT!"=="envfile" set "_PM_FMT=dotenv"
if /i "!_PM_FMT!"=="docker_compose" set "_PM_FMT=dotenv"
if /i "!_PM_FMT!"=="ps1" set "_PM_FMT=powershell"
set "_OLD_PATH=!PATH!"
call :hydrate_manifest "!_PM_JSON!"
if /i "!_PM_FMT!"=="dotenv" (
    echo PATH=!PATH!
    echo SERVICE_PATH=!PATH!
) else (
    for %%P in ("!PATH:;=" "!") do (
        set "_P_ITEM=%%~P"
        if not "!_P_ITEM!"=="" (
            call :_ep_contains ";!_OLD_PATH!;" ";!_P_ITEM!;"
            if errorlevel 1 (
                call :emit_path "!_PM_FMT!" "!_P_ITEM!"
            )
        )
    )
    call :emit_var "!_PM_FMT!" "SERVICE_PATH" "!PATH!"
)
set "_EMITTED_KEYS= "
for %%K in (NODEJS_VERSION PYTHON_VERSION PYTHONHOME PYTHONPATH VIRTUAL_ENV GOROOT GO_VERSION JAVA_HOME JAVA_VERSION RUST_VERSION CARGO_HOME RUSTUP_HOME POSTGRES_VERSION POSTGRESQL_VERSION POSTGRES_URL POSTGRES_DATA_DIR PGDATA DATABASE_URL DUCKDB_PATH SQLITE_PATH REDIS_URL VALKEY_URL VALKEY_DATA_DIR REDIS_DATA_DIR OLLAMA_MODELS_DIR OLLAMA_MODELS OLLAMA_HOST OLLAMA_NUM_PARALLEL OLLAMA_MAX_LOADED_MODELS OLLAMA_FLASH_ATTENTION OLLAMA_KV_CACHE_TYPE OLLAMA_CONTEXT_LENGTH OLLAMA_MAX_QUEUE OLLAMA_KEEP_ALIVE GGML_BACKEND_AMX OLLAMA_LLM_LIBRARY OLLAMA_NUM_GPU !_HM_CUSTOM_KEYS!) do (
    call :_ep_contains "!_EMITTED_KEYS!" " %%K "
    if errorlevel 1 (
        set "_EMITTED_KEYS=!_EMITTED_KEYS!%%K "
        REM wincheck disable=CMD2012
        if defined %%K (
            REM wincheck disable=CMD2012
            call :emit_var "!_PM_FMT!" "%%K" "!%%K!"
        )
    )
)
exit /b 0

REM ## _ep_exit_plain
REM Unwinds local environment scope without exporting variables.
:_ep_exit_plain
endlocal
exit /b 0

REM ## _ep_export_expand
REM Unwinds local environment scope and assigns the expanded variable to the caller.
:_ep_export_expand
REM wincheck disable=CMD2013
endlocal & set "%~2=%_DE_RES%"
exit /b 0

REM ## _ep_export_hydrate
REM Unwinds local environment scope and tunnels hydrated manifest variables to the caller.
:_ep_export_hydrate
endlocal & (
    set "PATH=%PATH%"
    REM wincheck disable=CMD2013
    set "SERVICE_PATH=%PATH%"
    set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%"
    set "LIBSCRIPT_BASE_DIR=%LIBSCRIPT_BASE_DIR%"
    set "NODEJS_VERSION=%NODEJS_VERSION%"
    set "PYTHON_VERSION=%PYTHON_VERSION%"
    set "PYTHONHOME=%PYTHONHOME%"
    set "PYTHONPATH=%PYTHONPATH%"
    set "PYTHON_VENV=%PYTHON_VENV%"
    set "VIRTUAL_ENV=%VIRTUAL_ENV%"
    set "GOROOT=%GOROOT%"
    set "GO_VERSION=%GO_VERSION%"
    set "JAVA_HOME=%JAVA_HOME%"
    set "JAVA_VERSION=%JAVA_VERSION%"
    set "RUST_VERSION=%RUST_VERSION%"
    set "CARGO_HOME=%CARGO_HOME%"
    set "RUSTUP_HOME=%RUSTUP_HOME%"
    set "PHP_VERSION=%PHP_VERSION%"
    set "RUBY_VERSION=%RUBY_VERSION%"
    set "UV_VERSION=%UV_VERSION%"
    set "UV_BIN=%UV_BIN%"
    set "NPX_BIN=%NPX_BIN%"
    set "POSTGRES_VERSION=%POSTGRES_VERSION%"
    set "POSTGRESQL_VERSION=%POSTGRESQL_VERSION%"
    set "POSTGRES_USER=%POSTGRES_USER%"
    set "POSTGRES_PASSWORD=%POSTGRES_PASSWORD%"
    set "POSTGRES_HOST=%POSTGRES_HOST%"
    set "POSTGRES_PORT=%POSTGRES_PORT%"
    set "POSTGRES_DB=%POSTGRES_DB%"
    set "POSTGRES_URL=%POSTGRES_URL%"
    set "POSTGRES_DATA_DIR=%POSTGRES_DATA_DIR%"
    set "PGDATA=%PGDATA%"
    set "DATABASE_URL=%DATABASE_URL%"
    set "DUCKDB_PATH=%DUCKDB_PATH%"
    set "SQLITE_PATH=%SQLITE_PATH%"
    set "REDIS_URL=%REDIS_URL%"
    set "VALKEY_URL=%VALKEY_URL%"
    set "VALKEY_DATA_DIR=%VALKEY_DATA_DIR%"
    set "REDIS_DATA_DIR=%REDIS_DATA_DIR%"
    set "DATA_MOUNT_DIR=%DATA_MOUNT_DIR%"
    set "DATA_DISK_MOUNT=%DATA_DISK_MOUNT%"
    set "OLLAMA_MODELS_DIR=%OLLAMA_MODELS_DIR%"
    set "OLLAMA_MODELS=%OLLAMA_MODELS%"
    set "OLLAMA_HOST=%OLLAMA_HOST%"
    set "OLLAMA_NUM_PARALLEL=%OLLAMA_NUM_PARALLEL%"
    set "OLLAMA_MAX_LOADED_MODELS=%OLLAMA_MAX_LOADED_MODELS%"
    set "OLLAMA_FLASH_ATTENTION=%OLLAMA_FLASH_ATTENTION%"
    set "OLLAMA_KV_CACHE_TYPE=%OLLAMA_KV_CACHE_TYPE%"
    set "OLLAMA_CONTEXT_LENGTH=%OLLAMA_CONTEXT_LENGTH%"
    set "OLLAMA_MAX_QUEUE=%OLLAMA_MAX_QUEUE%"
    set "OLLAMA_KEEP_ALIVE=%OLLAMA_KEEP_ALIVE%"
    set "GGML_BACKEND_AMX=%GGML_BACKEND_AMX%"
    set "OLLAMA_LLM_LIBRARY=%OLLAMA_LLM_LIBRARY%"
    set "OLLAMA_NUM_GPU=%OLLAMA_NUM_GPU%"
    set "REMOTE_USER=%REMOTE_USER%"
    set "REMOTE_GROUP=%REMOTE_GROUP%"
    set "REMOTE_HOME=%REMOTE_HOME%"
    set "REMOTE_APP_DIR=%REMOTE_APP_DIR%"
    set "SERVICE_EXTRA_PATH=%SERVICE_EXTRA_PATH%"
    if exist "%_HD_EXP_CMD%" (
        call "%_HD_EXP_CMD%"
        del /f /q "%_HD_EXP_CMD%" >nul 2>&1
    )
)
exit /b 0
