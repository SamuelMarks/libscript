@echo off
REM # _docker_common.cmd
REM ## Overview
REM Shared Tier 3 (T3) Docker and Docker Compose normalization, ADD download-cache resolution,
REM official upstream image lookup, and idempotent file writer subroutines on Windows.
REM ## Usage
REM call synthesis\docker\_docker_common.cmd <subroutine> [args...]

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
REM Dispatches requested helper action once LIBSCRIPT_ROOT_DIR is resolved.
:root_found
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "%~1"=="" exit /b 0
if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="build-spec" (call :do_build_spec %* & exit /b !errorlevel!)
if /i "%~1"=="write-idempotent" (call :do_write_idempotent %* & exit /b !errorlevel!)
if /i "%~1"=="emit-dockerignore" (call :do_emit_dockerignore %* & exit /b !errorlevel!)
if /i "%~1"=="emit-env-example" (call :do_emit_env_example %* & exit /b !errorlevel!)
exit /b 0

REM ## show_help
REM Displays usage instructions for _docker_common.cmd.
:show_help
echo Usage: _docker_common.cmd ^<build-spec^|write-idempotent^|emit-dockerignore^|emit-env-example^> [args...]
exit /b 0

REM ## ensure_jq
REM Ensures jq.exe is available on PATH, bootstrapping _lib\utilities\jq if required.
:ensure_jq
where jq >nul 2>&1
if not errorlevel 1 exit /b 0
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
)
where jq >nul 2>&1
if not errorlevel 1 exit /b 0
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install jq latest >nul 2>&1
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
)
where jq >nul 2>&1
exit /b !ERRORLEVEL!

REM ## do_build_spec
REM Normalizes CLI triples, libscript.json, packaging.json, or workload directories into WORK_DIR\spec.json.
:do_build_spec
call :ensure_jq
if errorlevel 1 (
    echo [ERROR] jq is required by _docker_common.cmd. >&2
    exit /b 1
)
set "_DBS_WORK=%~2"
set "_DBS_ARCH=%~3"
set "_DBS_APP_NAME=%~4"
set "_DBS_APP_VER=%~5"
set "_DBS_WITH_CADDY=%~6"
if "!_DBS_ARCH!"=="aarch64" set "_DBS_ARCH=arm64"
if not "!_DBS_ARCH!"=="arm64" set "_DBS_ARCH=x64"

if not exist "!_DBS_WORK!" mkdir "!_DBS_WORK!"
set "_DBS_MODE=cli"
set "_DBS_WDIR="
set "_DBS_INPUT_JSON=!_DBS_WORK!\empty_obj.json"
set "_DBS_RES_JSON=!_DBS_WORK!\empty_res.json"
set "_DBS_BUNDLE_JSON=!_DBS_WORK!\null_bundle.json"
set "_DBS_CLI_FILE=!_DBS_WORK!\cli_triples.tsv"

> "!_DBS_INPUT_JSON!" echo {}
> "!_DBS_RES_JSON!" echo {"selected":[]}
> "!_DBS_BUNDLE_JSON!" echo null
type nul > "!_DBS_CLI_FILE!"

set "_NEXT_STEP=triples"
if "%~7"=="" (
    if exist "libscript.json" (
        set "_DBS_MODE=libscript"
        set "_DBS_INPUT_JSON=libscript.json"
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "libscript.json" > "!_DBS_RES_JSON!" 2>nul
    )
    set "_NEXT_STEP=jq"
) else if "%~8"=="" (
    set "_T1=%~7"
    set "_T1_NORM=!_T1:\=/!"
    if /i "!_T1_NORM!"=="openedx" (
        set "_NEXT_STEP=openedx"
    ) else if /i "!_T1_NORM!"=="workloads/apps/openedx" (
        set "_NEXT_STEP=openedx"
    ) else if /i "!_T1_NORM:~-22!"=="workloads/apps/openedx" (
        set "_NEXT_STEP=openedx"
    ) else if /i "!_T1_NORM:~-37!"=="workloads/apps/openedx/packaging.json" (
        set "_NEXT_STEP=openedx"
    ) else if exist "!_T1!\packaging.json" (
        set "_DBS_MODE=packaging"
        set "_DBS_INPUT_JSON=!_T1!\packaging.json"
        if exist "!_T1!\offline_bundle.linux.json" (
            set "_DBS_BUNDLE_JSON=!_T1!\offline_bundle.linux.json"
        ) else if exist "!_T1!\offline_bundle.json" (
            set "_DBS_BUNDLE_JSON=!_T1!\offline_bundle.json"
        )
        set "_NEXT_STEP=jq"
    ) else if /i "!_T1:~-5!"==".json" (
        if exist "!_T1!" (
            jq -e "[.upgrade_code, .chained_packages, .linux_package] | map(select(. == null | not)) | length > 0" "!_T1!" >nul 2>&1
            if not errorlevel 1 (
                set "_DBS_MODE=packaging"
                set "_DBS_INPUT_JSON=!_T1!"
                set "_PKG_DIR="
                for %%F in ("!_T1!") do set "_PKG_DIR=%%~dpF"
                if defined _PKG_DIR if "!_PKG_DIR:~-1!"=="\" set "_PKG_DIR=!_PKG_DIR:~0,-1!"
                if exist "!_PKG_DIR!\offline_bundle.linux.json" (
                    set "_DBS_BUNDLE_JSON=!_PKG_DIR!\offline_bundle.linux.json"
                ) else if exist "!_PKG_DIR!\offline_bundle.json" (
                    set "_DBS_BUNDLE_JSON=!_PKG_DIR!\offline_bundle.json"
                )
                set "_NEXT_STEP=jq"
                for /f "delims=" %%N in ('jq -r ".name // empty" "!_T1!" 2^>nul') do (
                    if /i "%%N"=="openedx" set "_NEXT_STEP=openedx"
                )
            ) else (
                set "_DBS_MODE=libscript"
                set "_DBS_INPUT_JSON=!_T1!"
                set "STACK="
                call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "!_T1!" > "!_DBS_RES_JSON!" 2>nul
                set "_NEXT_STEP=jq"
            )
        )
    )
)

if "!_NEXT_STEP!"=="openedx" call :set_openedx_mode
if "!_NEXT_STEP!"=="triples" call :parse_cli_triples_init %*
goto :run_jq_spec

REM ## set_openedx_mode
REM Configures spec builder inputs for the Open edX multi-service application stack.
:set_openedx_mode
set "_DBS_MODE=openedx"
set "_DBS_WDIR=workloads/apps/openedx"
set "_DBS_INPUT_JSON=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\packaging.json"
if exist "!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\offline_bundle.linux.json" (
    set "_DBS_BUNDLE_JSON=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\offline_bundle.linux.json"
) else if exist "!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\offline_bundle.json" (
    set "_DBS_BUNDLE_JSON=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\offline_bundle.json"
)
exit /b 0

REM ## parse_cli_triples_init
REM Skips the six fixed header arguments before parsing component/version/URL tuples.
:parse_cli_triples_init
shift
shift
shift
shift
shift
shift
goto :parse_cli_triples

REM ## parse_cli_triples
REM Parses positional <component> [version] [http_url] tokens into TSV lines.
:parse_cli_triples
if "%~1"=="" exit /b 0
set "_CUR_PKG=%~1"
set "_CVER=latest"
set "_CURL="
set "_N2=%~2"
set "_N3=%~3"
set "_SHIFT=1"
if /i "!_N2:~0,7!"=="http://" (
    set "_CURL=!_N2!"
    set "_SHIFT=2"
) else if /i "!_N2:~0,8!"=="https://" (
    set "_CURL=!_N2!"
    set "_SHIFT=2"
) else (
    set "_IS_VER=0"
    if not "!_N2!"=="" (
        > "!_DBS_WORK!\ver_probe.txt" echo X_!_N2!
        findstr /R /I /C:"^X_[0-9]" /C:"^X_v[0-9]" /C:"^X_latest$" /C:"^X_lts$" /C:"^X_stable$" /C:"^X_nightly$" /C:"^X_main$" /C:"^X_master$" /C:"^X_release/" /C:"^X_open-release/" /C:"^X_verawood" /C:"^X_quince" /C:"^X_redwood" /C:"^X_sumac" /C:"^X_teak" "!_DBS_WORK!\ver_probe.txt" >nul 2>&1
        if not errorlevel 1 set "_IS_VER=1"
    )
    if "!_IS_VER!"=="1" (
        set "_CVER=!_N2!"
        set "_SHIFT=2"
        if /i "!_N3:~0,7!"=="http://" (
            set "_CURL=!_N3!"
            set "_SHIFT=3"
        ) else if /i "!_N3:~0,8!"=="https://" (
            set "_CURL=!_N3!"
            set "_SHIFT=3"
        )
    )
)
call :append_cli_triple
shift
if "!_SHIFT!"=="2" shift
if "!_SHIFT!"=="3" shift
if "!_SHIFT!"=="3" shift
goto :parse_cli_triples

REM ## append_cli_triple
REM Appends a single parsed component/version/URL tuple to cli_triples.tsv.
:append_cli_triple
>> "!_DBS_CLI_FILE!" echo !_CUR_PKG!	!_CVER!	!_CURL!	END
if /i "!_CUR_PKG!"=="openedx" (
    if exist "!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\offline_bundle.linux.json" (
        set "_DBS_BUNDLE_JSON=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\offline_bundle.linux.json"
    )
)
exit /b 0

REM ## run_jq_spec
REM Executes normalize_spec.jq to produce WORK_DIR\spec.json.
:run_jq_spec
set "_MF_CAT=!LIBSCRIPT_ROOT_DIR!\cache\manifests_catalog_v2.json"
if not exist "!_MF_CAT!" (
    set "_MF_CAT=!_DBS_WORK!\manifests_catalog.json"
    > "!_MF_CAT!" echo []
)
set "_CS_FILE=!LIBSCRIPT_ROOT_DIR!\_lib\checksums.txt"
if not exist "!_CS_FILE!" (
    set "_CS_FILE=!_DBS_WORK!\empty_cs.txt"
    type nul > "!_CS_FILE!"
)
set "_T0_CAT=!LIBSCRIPT_ROOT_DIR!\engine\catalog\official_variants.json"
if not exist "!_T0_CAT!" (
    set "_T0_CAT=!_DBS_WORK!\empty_t0_cat.json"
    > "!_T0_CAT!" echo {"components":{}}
)
jq -n ^
  --slurpfile variants_catalog "!_T0_CAT!" ^
  --slurpfile official "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\official_images.json" ^
  --slurpfile catalog "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\artifact_catalog.json" ^
  --rawfile checksums "!_CS_FILE!" ^
  --slurpfile manifests "!_MF_CAT!" ^
  --slurpfile bundle "!_DBS_BUNDLE_JSON!" ^
  --slurpfile input_doc "!_DBS_INPUT_JSON!" ^
  --slurpfile resolved_doc "!_DBS_RES_JSON!" ^
  --rawfile cli_raw "!_DBS_CLI_FILE!" ^
  --arg mode "!_DBS_MODE!" ^
  --arg target_arch "!_DBS_ARCH!" ^
  --arg app_name_ovr "!_DBS_APP_NAME!" ^
  --arg app_ver_ovr "!_DBS_APP_VER!" ^
  --arg workload_dir "!_DBS_WDIR!" ^
  --arg with_caddy "!_DBS_WITH_CADDY!" ^
  -f "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\normalize_spec.jq" > "!_DBS_WORK!\spec.json"
exit /b !ERRORLEVEL!

REM ## do_write_idempotent
REM Copies a staged file (%2) to target (%3) only when binary contents differ.
:do_write_idempotent
set "_DWI_SRC=%~2"
set "_DWI_DST=%~3"
for %%P in ("!_DWI_DST!") do set "_DWI_DIR=%%~dpP"
if not "!_DWI_DIR!"=="" if not exist "!_DWI_DIR!" mkdir "!_DWI_DIR!"
if exist "!_DWI_DST!" (
    fc /b "!_DWI_SRC!" "!_DWI_DST!" >nul 2>&1
    if not errorlevel 1 (
        del /f /q "!_DWI_SRC!" >nul 2>&1
        exit /b 0
    )
)
copy /y "!_DWI_SRC!" "!_DWI_DST!" >nul
del /f /q "!_DWI_SRC!" >nul 2>&1
exit /b 0

REM ## do_emit_dockerignore
REM Emits an idempotent .dockerignore file into target directory (%2).
:do_emit_dockerignore
set "_DED_DIR=%~2"
if not exist "!_DED_DIR!" mkdir "!_DED_DIR!"
set "_DED_TMP=!_DED_DIR!\.dockerignore.tmp.!RANDOM!"
(
    echo .git
    echo .vagrant
    echo node_modules
    echo tests_tmp
    echo build
    echo dist
    echo *.log
) > "!_DED_TMP!"
call :do_write_idempotent "write-idempotent" "!_DED_TMP!" "!_DED_DIR!\.dockerignore"
exit /b 0

REM ## do_emit_env_example
REM Emits an idempotent <app_id>.env.example file into target directory (%2) from spec.json (%3).
:do_emit_env_example
set "_DEE_DIR=%~2"
set "_DEE_SPEC=%~3"
if not exist "!_DEE_DIR!" mkdir "!_DEE_DIR!"
set "_DEE_APP=libscript-app"
for /f "delims=" %%I in ('jq -r ".app_id // empty" "!_DEE_SPEC!" 2^>nul') do if not "%%I"=="" set "_DEE_APP=%%I"
set "_DEE_VER=1.0.0"
for /f "delims=" %%V in ('jq -r ".app_version // empty" "!_DEE_SPEC!" 2^>nul') do if not "%%V"=="" set "_DEE_VER=%%V"
set "_DEE_TMP=!_DEE_DIR!\!_DEE_APP!.env.example.tmp.!RANDOM!"
(
    echo # LibScript Container Environment Seed ^(!_DEE_APP!^)
    echo APP_ID=!_DEE_APP!
    echo APP_VERSION=!_DEE_VER!
) > "!_DEE_TMP!"
call :do_write_idempotent "write-idempotent" "!_DEE_TMP!" "!_DEE_DIR!\!_DEE_APP!.env.example"
exit /b 0
