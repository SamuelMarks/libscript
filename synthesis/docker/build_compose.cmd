@echo off
REM # build_compose.cmd
REM ## Overview
REM Synthesizes coordinated multi-service docker-compose.yml topologies on Windows alongside
REM small role-specific custom Dockerfile.<service> files while reusing official upstream OCI
REM images (e.g. postgres, redis, mysql, mongodb, meilisearch) and folding language runtimes.
REM ## Usage
REM call synthesis\docker\build_compose.cmd [OPTIONS] [<workload_or_json> | <component> [version] [url] ...]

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
REM Initializes defaults and parses CLI flags for Docker Compose generation.
:root_found
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="
if "!LIBSCRIPT_VARIANT!"=="" set "LIBSCRIPT_VARIANT="
if "!LIBSCRIPT_CLI_VARIANT!"=="" set "LIBSCRIPT_CLI_VARIANT="
if "!DOCKER_RUNTIME_REUSE!"=="" set "DOCKER_RUNTIME_REUSE="
if "!LIBSCRIPT_DISTRO_COMPONENTS!"=="" set "LIBSCRIPT_DISTRO_COMPONENTS="
if "!LIBSCRIPT_LIBSCRIPT_COMPONENTS!"=="" set "LIBSCRIPT_LIBSCRIPT_COMPONENTS="
if "!TARGET_ARCH!"=="" set "TARGET_ARCH="
set "BASE_IMAGE="
set "IS_OFFLINE=0"
if "%LIBSCRIPT_OFFLINE%"=="1" set "IS_OFFLINE=1"
set "IMAGE_STRATEGY="
set "VARIANT_ARG="
if defined LIBSCRIPT_VARIANT set "VARIANT_ARG=!LIBSCRIPT_VARIANT!"
if defined LIBSCRIPT_CLI_VARIANT set "VARIANT_ARG=!LIBSCRIPT_CLI_VARIANT!"
set "RUNTIME_REUSE=!DOCKER_RUNTIME_REUSE!"
set "REUSE_EXPLICIT=0"
set "OFFICIAL_CSV=!LIBSCRIPT_DISTRO_COMPONENTS!"
set "CUSTOM_CSV=!LIBSCRIPT_LIBSCRIPT_COMPONENTS!"
set "ADD_CHECKSUM="
set "TARGET_ARCH_ARG=x64"
if defined TARGET_ARCH set "TARGET_ARCH_ARG=!TARGET_ARCH!"
set "WITH_CADDY=0"
set "APP_NAME_OVR="
set "APP_VER_OVR="
set "OUT_FILE_PATH="
set "OUT_DIR_PATH="
set "POS_ARGS="

set "_BC_TMP_BASE=%TEMP%"
if "!_BC_TMP_BASE!"=="" set "_BC_TMP_BASE=%TMP%"
if "!_BC_TMP_BASE!"=="" set "_BC_TMP_BASE=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "WORK_DIR=!_BC_TMP_BASE!\ls_bc_work_!RANDOM!_!RANDOM!"
if not exist "!WORK_DIR!" mkdir "!WORK_DIR!"

set "SHOW_HELP=0"
call :parse_args %*
if "!SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :after_parse

REM ## show_help
REM Displays command-line usage instructions for build_compose.cmd.
:show_help
echo Usage: build_compose.cmd [--online^|--offline] [--image-strategy STRATEGY] [--reuse-official-images^|--no-official-images] [--out FILE] [--out-dir DIR] [args...]
if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
exit /b 0

REM ## parse_args
REM Parses optional Compose and image-strategy flags and accumulates positional tokens.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_A2=%~2"
set "_SHIFT=1"
if /i "!_A!"=="--help" ( set "SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="/?" ( set "SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-?" ( set "SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--compose" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--multi-dockerfile" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--multi-package" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--topology" (
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--topology=" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--offline" (
    set "IS_OFFLINE=1"
) else if /i "!_A!"=="-o" (
    set "IS_OFFLINE=1"
) else if /i "!_A!"=="--online" (
    set "IS_OFFLINE=0"
) else if /i "!_A!"=="--image-strategy" (
    set "IMAGE_STRATEGY=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,17!"=="--image-strategy=" (
    set "IMAGE_STRATEGY=!_A:~17!"
) else if /i "!_A!"=="--reuse-official-images" (
    set "IMAGE_STRATEGY=official-backing"
    set "REUSE_EXPLICIT=1"
) else if /i "!_A!"=="--no-official-images" (
    set "IMAGE_STRATEGY=all-custom"
    set "REUSE_EXPLICIT=0"
) else if /i "!_A!"=="--all-custom" (
    set "IMAGE_STRATEGY=all-custom"
    set "REUSE_EXPLICIT=0"
) else if /i "!_A!"=="--official-components" (
    set "OFFICIAL_CSV=!OFFICIAL_CSV!,!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,22!"=="--official-components=" (
    set "OFFICIAL_CSV=!OFFICIAL_CSV!,!_A:~22!"
) else if /i "!_A!"=="--distro-components" (
    set "OFFICIAL_CSV=!OFFICIAL_CSV!,!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,20!"=="--distro-components=" (
    set "OFFICIAL_CSV=!OFFICIAL_CSV!,!_A:~20!"
) else if /i "!_A!"=="--custom-components" (
    set "CUSTOM_CSV=!CUSTOM_CSV!,!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,20!"=="--custom-components=" (
    set "CUSTOM_CSV=!CUSTOM_CSV!,!_A:~20!"
) else if /i "!_A!"=="--libscript-components" (
    set "CUSTOM_CSV=!CUSTOM_CSV!,!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,23!"=="--libscript-components=" (
    set "CUSTOM_CSV=!CUSTOM_CSV!,!_A:~23!"
) else if /i "!_A!"=="--variant" (
    set "VARIANT_ARG=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--variant=" (
    set "VARIANT_ARG=!_A:~10!"
) else if /i "!_A!"=="--prefer-distro" (
    set "VARIANT_ARG=distro"
) else if /i "!_A!"=="--choose-official" (
    set "VARIANT_ARG=distro"
) else if /i "!_A!"=="--prefer-libscript" (
    set "VARIANT_ARG=libscript"
) else if /i "!_A!"=="--docker-runtime-reuse" (
    set "RUNTIME_REUSE=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,23!"=="--docker-runtime-reuse=" (
    set "RUNTIME_REUSE=!_A:~23!"
) else if /i "!_A!"=="--version-policy" (
    set "_SHIFT=2"
) else if /i "!_A:~0,17!"=="--version-policy=" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--strict-variant" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--no-variant-fallback" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--base" (
    set "BASE_IMAGE=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A!"=="--base-image" (
    set "BASE_IMAGE=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,7!"=="--base=" (
    set "BASE_IMAGE=!_A:~7!"
) else if /i "!_A:~0,13!"=="--base-image=" (
    set "BASE_IMAGE=!_A:~13!"
) else if /i "!_A!"=="--arch" (
    set "TARGET_ARCH_ARG=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,7!"=="--arch=" (
    set "TARGET_ARCH_ARG=!_A:~7!"
) else if /i "!_A!"=="--add-checksum" (
    set "ADD_CHECKSUM=1"
) else if /i "!_A!"=="--no-add-checksum" (
    set "ADD_CHECKSUM=0"
) else if /i "!_A!"=="--with-caddy" (
    set "WITH_CADDY=1"
) else if /i "!_A!"=="--app-name" (
    set "APP_NAME_OVR=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--app-name=" (
    set "APP_NAME_OVR=!_A:~11!"
) else if /i "!_A!"=="--app-version" (
    set "APP_VER_OVR=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,14!"=="--app-version=" (
    set "APP_VER_OVR=!_A:~14!"
) else if /i "!_A!"=="--out" (
    set "OUT_FILE_PATH=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A!"=="--output" (
    set "OUT_FILE_PATH=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A!"=="--out-file" (
    set "OUT_FILE_PATH=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--out-file=" (
    set "OUT_FILE_PATH=!_A:~11!"
) else if /i "!_A:~0,6!"=="--out=" (
    set "OUT_FILE_PATH=!_A:~6!"
) else if /i "!_A:~0,9!"=="--output=" (
    set "OUT_FILE_PATH=!_A:~9!"
) else if /i "!_A!"=="--out-dir" (
    set "OUT_DIR_PATH=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--out-dir=" (
    set "OUT_DIR_PATH=!_A:~10!"
) else if /i "!_A!"=="--profile" (
    set "POS_ARGS=!POS_ARGS! "!_A2!""
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--profile=" (
    set "POS_ARGS=!POS_ARGS! "!_A:~10!""
) else if /i "!_A!"=="--format" (
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--format=" (
    set "_SHIFT=1"
) else (
    set "POS_ARGS=!POS_ARGS! "!_A!""
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## after_parse
REM Normalizes spec.json and renders compose_plan.json via render_compose.jq.
:after_parse
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\_docker_common.cmd" build-spec "!WORK_DIR!" "!TARGET_ARCH_ARG!" "!APP_NAME_OVR!" "!APP_VER_OVR!" "!WITH_CADDY!" !POS_ARGS!
if errorlevel 1 (
    if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
    exit /b 1
)

set "SPEC_JSON=!WORK_DIR!\spec.json"
if "!BASE_IMAGE!"=="" (
    for /f "delims=" %%B in ('jq -r ".docker_config.base_image // empty" "!SPEC_JSON!" 2^>nul') do set "BASE_IMAGE=%%B"
)
if /i "!BASE_IMAGE!"=="debian" set "BASE_IMAGE=debian:bookworm-slim"
if /i "!BASE_IMAGE!"=="bookworm" set "BASE_IMAGE=debian:bookworm-slim"
if /i "!BASE_IMAGE!"=="trixie" set "BASE_IMAGE=debian:trixie-slim"
if /i "!BASE_IMAGE!"=="alpine" set "BASE_IMAGE=alpine:3.21"
if /i "!BASE_IMAGE!"=="ubuntu" set "BASE_IMAGE=ubuntu:24.04"
if /i "!BASE_IMAGE!"=="rocky" set "BASE_IMAGE=rockylinux:9-minimal"
if /i "!BASE_IMAGE!"=="rockylinux" set "BASE_IMAGE=rockylinux:9-minimal"
if "!BASE_IMAGE!"=="" set "BASE_IMAGE=debian:bookworm-slim"

if "!IMAGE_STRATEGY!"=="" if not "!VARIANT_ARG!"=="" (
    if /i "!VARIANT_ARG!"=="distro" set "IMAGE_STRATEGY=distro"
    if /i "!VARIANT_ARG!"=="official" set "IMAGE_STRATEGY=distro"
    if /i "!VARIANT_ARG!"=="official-all" set "IMAGE_STRATEGY=distro"
    if /i "!VARIANT_ARG!"=="distro-backing" set "IMAGE_STRATEGY=official-backing"
    if /i "!VARIANT_ARG!"=="official-backing" set "IMAGE_STRATEGY=official-backing"
    if /i "!VARIANT_ARG!"=="distro-runtimes" set "IMAGE_STRATEGY=official-runtimes"
    if /i "!VARIANT_ARG!"=="official-runtimes" set "IMAGE_STRATEGY=official-runtimes"
    if /i "!VARIANT_ARG!"=="libscript" set "IMAGE_STRATEGY=all-custom"
)

if "!IMAGE_STRATEGY!"=="" (
    for /f "delims=" %%S in ('jq -r ".docker_config.image_strategy // empty" "!SPEC_JSON!" 2^>nul') do set "IMAGE_STRATEGY=%%S"
)
if "!IMAGE_STRATEGY!"=="" set "IMAGE_STRATEGY=official-backing"

if "!ADD_CHECKSUM!"=="" (
    set "ADD_CHECKSUM=0"
    for /f "delims=" %%C in ('jq -r "if .docker_config.add_checksum == true then 1 else 0 end" "!SPEC_JSON!" 2^>nul') do set "ADD_CHECKSUM=%%C"
)

set "OCI_ARCH=amd64"
if /i "!TARGET_ARCH_ARG!"=="arm64" set "OCI_ARCH=arm64"
if /i "!TARGET_ARCH_ARG!"=="aarch64" set "OCI_ARCH=arm64"

set "PLAN_JSON=!WORK_DIR!\compose_plan.json"
jq ^
  --slurpfile official "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\official_images.json" ^
  --arg base_image "!BASE_IMAGE!" ^
  --arg oci_arch "!OCI_ARCH!" ^
  --arg is_offline "!IS_OFFLINE!" ^
  --arg add_checksum "!ADD_CHECKSUM!" ^
  --arg image_strategy "!IMAGE_STRATEGY!" ^
  --arg reuse_official_explicit "!REUSE_EXPLICIT!" ^
  --arg official_csv "!OFFICIAL_CSV!" ^
  --arg custom_csv "!CUSTOM_CSV!" ^
  --arg docker_runtime_reuse "!RUNTIME_REUSE!" ^
  -f "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\render_compose.jq" ^
  "!SPEC_JSON!" > "!PLAN_JSON!"
if errorlevel 1 (
    if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
    exit /b 1
)

set "DF_TARGET_DIR=!WORK_DIR!\sidecars"
if not "!OUT_DIR_PATH!"=="" (
    set "DF_TARGET_DIR=!OUT_DIR_PATH!"
    if "!OUT_FILE_PATH!"=="" set "OUT_FILE_PATH=!OUT_DIR_PATH!\docker-compose.yml"
) else if not "!OUT_FILE_PATH!"=="" (
    for %%F in ("!OUT_FILE_PATH!") do set "DF_TARGET_DIR=%%~dpF"
    if "!DF_TARGET_DIR:~-1!"=="\" set "DF_TARGET_DIR=!DF_TARGET_DIR:~0,-1!"
)
if not exist "!DF_TARGET_DIR!" mkdir "!DF_TARGET_DIR!"

set "_DF_COUNT=0"
for /f "delims=" %%N in ('jq ".dockerfiles | length" "!PLAN_JSON!" 2^>nul') do set "_DF_COUNT=%%N"

set "_DF_IDX=0"
call :emit_df_loop
goto :after_df_loop

REM ## emit_df_loop
REM Iterates over custom service Dockerfiles in compose_plan.json and writes each idempotently.
:emit_df_loop
if "!_DF_IDX!"=="!_DF_COUNT!" exit /b 0
set "_DF_NAME="
for /f "delims=" %%F in ('jq -r ".dockerfiles[!_DF_IDX!].filename" "!PLAN_JSON!"') do set "_DF_NAME=%%F"
if not "!_DF_NAME!"=="" (
    set "_DF_TMP=!WORK_DIR!\!_DF_NAME!.tmp"
    jq -r ".dockerfiles[!_DF_IDX!].content" "!PLAN_JSON!" > "!_DF_TMP!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\_docker_common.cmd" write-idempotent "!_DF_TMP!" "!DF_TARGET_DIR!\!_DF_NAME!"
)
set /a _DF_IDX+=1
goto :emit_df_loop

REM ## after_df_loop
REM Writes companion .dockerignore/.env.example and emits docker-compose.yml.
:after_df_loop
if not "!OUT_DIR_PATH!"=="" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\_docker_common.cmd" emit-dockerignore "!OUT_DIR_PATH!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\_docker_common.cmd" emit-env-example "!OUT_DIR_PATH!" "!SPEC_JSON!"
)

set "COMPOSE_TMP=!WORK_DIR!\docker-compose.yml.tmp"
jq -r ".compose_yaml" "!PLAN_JSON!" > "!COMPOSE_TMP!"

if not "!OUT_FILE_PATH!"=="" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\_docker_common.cmd" write-idempotent "!COMPOSE_TMP!" "!OUT_FILE_PATH!"
) else (
    type "!COMPOSE_TMP!"
)

if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
exit /b 0
