@echo off
REM # gcs_ml.cmd
REM ## Overview
REM Applies `engine/schemas/gcs-ml-storage.schema.json` on Windows: enforces TFRC same-region bucket checks,
REM emits checkpoint lifecycle rules, worker env exports, and GKE GCS FUSE CSI annotations.
REM ## Usage
REM traits\storage\gcs_ml.cmd <config.json> --out-dir=<dir> [--zone=<tpu_zone>] [--dry-run]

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
if "!TPU_ZONE!"=="" set "TPU_ZONE="
if "!LIBSCRIPT_DRY_RUN!"=="" set "LIBSCRIPT_DRY_RUN="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1
set "CFG_FILE="
set "OUT_DIR="
set "ZONE_VAL=%TPU_ZONE%"
REM wincheck disable=CMD2013
set "DRY_RUN=0"
if "%LIBSCRIPT_DRY_RUN%"=="1" (
    REM wincheck disable=CMD2013
    set "DRY_RUN=1"
)
call :parse_args %*
goto :args_done

REM ## parse_args
REM Parses CLI flags for gcs_ml.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_a=%~1"
if /i "!_a:~0,10!"=="--out-dir=" (
    set "OUT_DIR=!_a:~10!"
) else if /i "!_a:~0,7!"=="--zone=" (
    set "ZONE_VAL=!_a:~7!"
) else if /i "!_a!"=="--dry-run" (
    REM wincheck disable=CMD2013
    set "DRY_RUN=1"
) else if "!CFG_FILE!"=="" (
    set "CFG_FILE=!_a!"
)
shift
goto :parse_args

REM ## args_done
REM Validates TFRC bucket regionality and synthesizes GCS ML manifests.
:args_done
if not exist "!CFG_FILE!" ( echo [ERROR] Valid GCS ML config JSON required. >&2 & exit /b 1 )
if "!OUT_DIR!"=="" set "OUT_DIR=!_LS_TMP!\libscript-gcs-ml"
if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
set "_GML_JQ=!_LS_TMP!\ls_gml_!RANDOM!_!RANDOM!.jq"
if "!ZONE_VAL!"=="" (
    >"!_GML_JQ!" echo ^(if has^("ml"^) then .ml.gcs_storage else . end^) ^| .zone // "us-central2-b"
    for /f "usebackq delims=" %%Z in (`jq -r -f "!_GML_JQ!" "!CFG_FILE!"`) do set "ZONE_VAL=%%Z"
)

call "!LIBSCRIPT_ROOT_DIR!\engine\common\tfrc_guard.cmd" :libscript_tfrc_is_enabled
if not errorlevel 1 (
    >"!_GML_JQ!" echo ^(if has^("ml"^) then .ml.gcs_storage else . end^) ^| [^(.datasets[]?.uri // empty^),^(.checkpoints.uri // empty^),^(.xla_compilation_cache.uri // empty^)] ^| .[] ^| select^(length^>0^)
    for /f "usebackq delims=" %%B in (`jq -r -f "!_GML_JQ!" "!CFG_FILE!"`) do (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\tfrc_guard.cmd" :libscript_tfrc_verify_gcs_bucket "%%B" "!ZONE_VAL!"
        if errorlevel 1 (
            del /f /q "!_GML_JQ!" >nul 2>&1
            exit /b !errorlevel!
        )
    )
)

>"!_GML_JQ!" echo (if has("ml") then .ml.gcs_storage else . end) ^| {rule:[{action:{type:"Delete"},condition:{age:(.checkpoints.retention_days // 30)}}]}
jq -f "!_GML_JQ!" "!CFG_FILE!" > "!OUT_DIR!\checkpoint-lifecycle.json"
>"!_GML_JQ!" echo (if has("ml") then .ml.gcs_storage else . end) ^| ("export JAX_COMPILATION_CACHE_DIR=\u0022" + (.xla_compilation_cache.uri // "") + "\u0022")
jq -r -f "!_GML_JQ!" "!CFG_FILE!" > "!OUT_DIR!\tpu-gcs-env.sh"
>"!_GML_JQ!" echo (if has("ml") then .ml.gcs_storage else . end) ^| {podAnnotations:{"gke-gcsfuse/volumes":"true"},csiVolumes:(.fuse_mounts // [])}
jq -f "!_GML_JQ!" "!CFG_FILE!" > "!OUT_DIR!\gke-gcsfuse-csi-patch.json"
del /f /q "!_GML_JQ!" >nul 2>&1
echo [OK] Synthesized 4-role GCS ML storage coordination at !OUT_DIR!
exit /b 0
