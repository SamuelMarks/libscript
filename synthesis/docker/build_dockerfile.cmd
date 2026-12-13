@echo off
REM # build_dockerfile.cmd
REM ## Overview
REM Synthesizes a single monolithic / mega-Dockerfile on Windows from CLI component pairs,
REM libscript.json, packaging.json, or multi-daemon workloads (such as Open edX), with ADD
REM download layer caching prior to COPY, air-gapped --offline support, and supervision.
REM ## Usage
REM call synthesis\docker\build_dockerfile.cmd [--online|--offline] [--base IMG] [--add-checksum] [--out FILE] [--out-dir DIR] [args...]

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
REM Initializes defaults and parses CLI flags for monolithic Dockerfile generation.
:root_found
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!LIBSCRIPT_TARGET_OS!"=="" set "LIBSCRIPT_TARGET_OS="
if "!LIBSCRIPT_VARIANT!"=="" set "LIBSCRIPT_VARIANT="
if "!LIBSCRIPT_CLI_VARIANT!"=="" set "LIBSCRIPT_CLI_VARIANT="
if "!LIBSCRIPT_DISTRO_COMPONENTS!"=="" set "LIBSCRIPT_DISTRO_COMPONENTS="
if "!LIBSCRIPT_LIBSCRIPT_COMPONENTS!"=="" set "LIBSCRIPT_LIBSCRIPT_COMPONENTS="
if "!DOCKER_RUNTIME_REUSE!"=="" set "DOCKER_RUNTIME_REUSE="
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="
if "!TARGET_ARCH!"=="" set "TARGET_ARCH="
set "BASE_IMAGE="
set "BASE_RAW_ARG="
set "TARGET_OS_ARG=linux"
if defined LIBSCRIPT_TARGET_OS set "TARGET_OS_ARG=!LIBSCRIPT_TARGET_OS!"
set "VARIANT_ARG="
if defined LIBSCRIPT_VARIANT set "VARIANT_ARG=!LIBSCRIPT_VARIANT!"
if defined LIBSCRIPT_CLI_VARIANT set "VARIANT_ARG=!LIBSCRIPT_CLI_VARIANT!"
set "DISTRO_CSV=!LIBSCRIPT_DISTRO_COMPONENTS!"
set "LIBSCRIPT_CSV=!LIBSCRIPT_LIBSCRIPT_COMPONENTS!"
set "RUNTIME_REUSE=!DOCKER_RUNTIME_REUSE!"
set "IS_OFFLINE=0"
if "%LIBSCRIPT_OFFLINE%"=="1" set "IS_OFFLINE=1"
set "ADD_CHECKSUM="
set "TARGET_ARCH_ARG=x64"
if defined TARGET_ARCH set "TARGET_ARCH_ARG=!TARGET_ARCH!"
set "WITH_CADDY=0"
set "APP_NAME_OVR="
set "APP_VER_OVR="
set "OUT_FILE_PATH="
set "OUT_DIR_PATH="
set "POS_ARGS="

set "WORK_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\ls_bdf_work_!RANDOM!_!RANDOM!"
if not exist "!WORK_DIR!" mkdir "!WORK_DIR!"

set "SHOW_HELP=0"
call :parse_args %*
if "!SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :after_parse

REM ## show_help
REM Prints command-line usage instructions for build_dockerfile.cmd.
:show_help
echo Usage: build_dockerfile.cmd [--online^|--offline] [--base IMG] [--add-checksum] [--out FILE] [--out-dir DIR] [args...]
if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
exit /b 0

REM ## parse_args
REM Parses optional flags and accumulates positional target/component tokens.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_A2=%~2"
set "_SHIFT=1"
if /i "!_A!"=="--help" ( set "SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="/?" ( set "SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-?" ( set "SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--offline" (
    set "IS_OFFLINE=1"
) else if /i "!_A!"=="-o" (
    set "IS_OFFLINE=1"
) else if /i "!_A!"=="--online" (
    set "IS_OFFLINE=0"
) else if /i "!_A!"=="--base" (
    set "BASE_IMAGE=!_A2!"
    set "BASE_RAW_ARG=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A!"=="--base-image" (
    set "BASE_IMAGE=!_A2!"
    set "BASE_RAW_ARG=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,7!"=="--base=" (
    set "BASE_IMAGE=!_A:~7!"
    set "BASE_RAW_ARG=!_A:~7!"
) else if /i "!_A:~0,13!"=="--base-image=" (
    set "BASE_IMAGE=!_A:~13!"
    set "BASE_RAW_ARG=!_A:~13!"
) else if /i "!_A!"=="--os" (
    set "TARGET_OS_ARG=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,5!"=="--os=" (
    set "TARGET_OS_ARG=!_A:~5!"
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
) else if /i "!_A!"=="--distro-components" (
    set "DISTRO_CSV=!DISTRO_CSV!,!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,20!"=="--distro-components=" (
    set "DISTRO_CSV=!DISTRO_CSV!,!_A:~20!"
) else if /i "!_A!"=="--libscript-components" (
    set "LIBSCRIPT_CSV=!LIBSCRIPT_CSV!,!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,23!"=="--libscript-components=" (
    set "LIBSCRIPT_CSV=!LIBSCRIPT_CSV!,!_A:~23!"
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
) else if /i "!_A!"=="--monolithic" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--mega-dockerfile" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--single-dockerfile" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--topology" (
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--topology=" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--reuse-official-images" (
    set "VARIANT_ARG=distro-runtimes"
) else if /i "!_A!"=="--no-official-images" (
    set "VARIANT_ARG=libscript"
) else if /i "!_A!"=="--all-custom" (
    set "VARIANT_ARG=libscript"
) else if /i "!_A!"=="--image-strategy" (
    set "VARIANT_ARG=!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,17!"=="--image-strategy=" (
    set "VARIANT_ARG=!_A:~17!"
) else if /i "!_A!"=="--official-components" (
    set "DISTRO_CSV=!DISTRO_CSV!,!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,22!"=="--official-components=" (
    set "DISTRO_CSV=!DISTRO_CSV!,!_A:~22!"
) else if /i "!_A!"=="--custom-components" (
    set "LIBSCRIPT_CSV=!LIBSCRIPT_CSV!,!_A2!"
    set "_SHIFT=2"
) else if /i "!_A:~0,20!"=="--custom-components=" (
    set "LIBSCRIPT_CSV=!LIBSCRIPT_CSV!,!_A:~20!"
) else (
    set "POS_ARGS=!POS_ARGS! "!_A!""
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## after_parse
REM Builds spec.json and renders the monolithic Dockerfile via render_dockerfile.jq.
:after_parse
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\_docker_common.cmd" build-spec "!WORK_DIR!" "!TARGET_ARCH_ARG!" "!APP_NAME_OVR!" "!APP_VER_OVR!" "!WITH_CADDY!" !POS_ARGS!
if errorlevel 1 (
    if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
    exit /b 1
)

set "SPEC_JSON=!WORK_DIR!\spec.json"
set "BASE_EXPLICIT=0"
if not "!BASE_RAW_ARG!"=="" (
    set "BASE_EXPLICIT=1"
    for %%O in (debian bookworm trixie debian:trixie debian:bookworm-slim debian:trixie-slim ubuntu noble jammy ubuntu:24.04 ubuntu:22.04 alpine alpine:3.21 alpine:latest rocky rockylinux rocky9 rocky10 rockylinux:9-minimal windows nanoserver servercore) do (
        if /i "!BASE_RAW_ARG!"=="%%O" set "BASE_EXPLICIT=0"
    )
)
if /i "!TARGET_OS_ARG!"=="windows" if "!BASE_IMAGE!"=="" set "BASE_IMAGE=mcr.microsoft.com/windows/nanoserver:ltsc2022"
if "!BASE_IMAGE!"=="" (
    for /f "delims=" %%B in ('jq -r ".docker_config.base_image // empty" "!SPEC_JSON!" 2^>nul') do set "BASE_IMAGE=%%B"
)
if /i "!BASE_IMAGE!"=="debian" set "BASE_IMAGE=debian:bookworm-slim"
if /i "!BASE_IMAGE!"=="bookworm" set "BASE_IMAGE=debian:bookworm-slim"
if /i "!BASE_IMAGE!"=="trixie" set "BASE_IMAGE=debian:trixie-slim"
if /i "!BASE_IMAGE!"=="debian:trixie" set "BASE_IMAGE=debian:trixie-slim"
if /i "!BASE_IMAGE!"=="alpine" set "BASE_IMAGE=alpine:3.21"
if /i "!BASE_IMAGE!"=="ubuntu" set "BASE_IMAGE=ubuntu:24.04"
if /i "!BASE_IMAGE!"=="noble" set "BASE_IMAGE=ubuntu:24.04"
if /i "!BASE_IMAGE!"=="jammy" set "BASE_IMAGE=ubuntu:22.04"
if /i "!BASE_IMAGE!"=="rocky" set "BASE_IMAGE=rockylinux:9-minimal"
if /i "!BASE_IMAGE!"=="rockylinux" set "BASE_IMAGE=rockylinux:9-minimal"
if /i "!BASE_IMAGE!"=="rocky10" set "BASE_IMAGE=rockylinux/rockylinux:10"
if /i "!BASE_IMAGE!"=="windows" set "BASE_IMAGE=mcr.microsoft.com/windows/nanoserver:ltsc2022"
if /i "!BASE_IMAGE!"=="nanoserver" set "BASE_IMAGE=mcr.microsoft.com/windows/nanoserver:ltsc2022"
if /i "!BASE_IMAGE!"=="servercore" set "BASE_IMAGE=mcr.microsoft.com/windows/servercore:ltsc2022"
if "!BASE_IMAGE!"=="" set "BASE_IMAGE=debian:bookworm-slim"

if "!ADD_CHECKSUM!"=="" (
    set "ADD_CHECKSUM=0"
    for /f "delims=" %%C in ('jq -r "if .docker_config.add_checksum == true then 1 else 0 end" "!SPEC_JSON!" 2^>nul') do set "ADD_CHECKSUM=%%C"
)

set "OCI_ARCH=amd64"
if /i "!TARGET_ARCH_ARG!"=="arm64" set "OCI_ARCH=arm64"
if /i "!TARGET_ARCH_ARG!"=="aarch64" set "OCI_ARCH=arm64"

set "RENDERED_TMP=!WORK_DIR!\Dockerfile.rendered"
jq -r ^
  --arg base_image "!BASE_IMAGE!" ^
  --arg oci_arch "!OCI_ARCH!" ^
  --arg is_offline "!IS_OFFLINE!" ^
  --arg add_checksum "!ADD_CHECKSUM!" ^
  --arg variant_policy "!VARIANT_ARG!" ^
  --arg distro_csv "!DISTRO_CSV!" ^
  --arg libscript_csv "!LIBSCRIPT_CSV!" ^
  --arg docker_runtime_reuse "!RUNTIME_REUSE!" ^
  --arg base_explicit "!BASE_EXPLICIT!" ^
  --arg target_os "!TARGET_OS_ARG!" ^
  -f "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\render_dockerfile.jq" ^
  "!SPEC_JSON!" > "!RENDERED_TMP!"
if errorlevel 1 (
    if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
    exit /b 1
)
findstr /C:"# LIBC_MISMATCH_ERROR:" "!RENDERED_TMP!" >nul 2>&1
if not errorlevel 1 (
    findstr /C:"# LIBC_MISMATCH_ERROR:" "!RENDERED_TMP!" 1>&2
    if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
    exit /b 65
)

if not "!OUT_DIR_PATH!"=="" (
    if "!OUT_FILE_PATH!"=="" set "OUT_FILE_PATH=!OUT_DIR_PATH!\Dockerfile"
    if not exist "!OUT_DIR_PATH!" mkdir "!OUT_DIR_PATH!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\_docker_common.cmd" emit-dockerignore "!OUT_DIR_PATH!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\_docker_common.cmd" emit-env-example "!OUT_DIR_PATH!" "!SPEC_JSON!"
)

if not "!OUT_FILE_PATH!"=="" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\_docker_common.cmd" write-idempotent "!RENDERED_TMP!" "!OUT_FILE_PATH!"
) else (
    type "!RENDERED_TMP!"
)

if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
exit /b 0
