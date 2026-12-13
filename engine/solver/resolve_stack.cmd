@echo off
REM # resolve_stack.cmd
REM ## Overview
REM Portable dependency resolver and multi-kernel execution plan generator using jq on Windows.
REM ## Usage
REM resolve_stack.cmd <path_to_config.json> [output_plan.json]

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
if "!IS_REACTOS!"=="" set "IS_REACTOS="
if "!IS_MSDOS!"=="" set "IS_MSDOS="
if "!LIBSCRIPT_TARGET_OS!"=="" set "LIBSCRIPT_TARGET_OS="
if "!LIBSCRIPT_CACHE_DIR!"=="" set "LIBSCRIPT_CACHE_DIR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1

if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)

if "%~1"=="" (
    echo [ERROR] Missing required configuration file argument. 1>&2
    exit /b 1
)

set "CONFIG_FILE=%~1"
set "OUTPUT_FILE=%~2"
set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
set "LIB_DIR=!REPO_ROOT!\_lib"

if not exist "!CONFIG_FILE!" (
    echo [ERROR] Configuration file does not exist: !CONFIG_FILE! 1>&2
    exit /b 1
)

call :ensure_jq
if errorlevel 1 (
    echo [ERROR] jq is required and could not be bootstrapped. 1>&2
    exit /b 1
)

set "TARGET_OS=windows"
if "%IS_REACTOS%"=="1" set "TARGET_OS=reactos"
if "%IS_MSDOS%"=="1" set "TARGET_OS=msdos"
if not "%LIBSCRIPT_TARGET_OS%"=="" (
    set "TARGET_OS=%LIBSCRIPT_TARGET_OS%"
    if /I "!TARGET_OS:~0,7!"=="reactos" set "TARGET_OS=reactos"
    if /I "!TARGET_OS:~0,7!"=="freedos" set "TARGET_OS=freedos"
    if /I "!TARGET_OS:~0,5!"=="msdos" set "TARGET_OS=msdos"
    if /I "!TARGET_OS!"=="dos32" set "TARGET_OS=msdos"
    if /I "!TARGET_OS!"=="dos" set "TARGET_OS=msdos"
)

set "_JQ_CFG=!CONFIG_FILE:\=/!"
jq -e "." "!_JQ_CFG!" >nul 2>nul
if errorlevel 1 (
    if "!OUTPUT_FILE!"=="" (
        echo {"selected": [], "conflicts": [], "provided": [], "ports": []}
    ) else (
        set "OUTPUT_FILE=!OUTPUT_FILE:/=\!"
        for %%P in ("!OUTPUT_FILE!") do set "OUT_DIR=%%~dpP"
        if not "!OUT_DIR!"=="" if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
        echo {"selected": [], "conflicts": [], "provided": [], "ports": []}> "!OUTPUT_FILE!"
    )
    exit /b 0
)

set "CACHE_DIR=!REPO_ROOT!\cache"
if not "%LIBSCRIPT_CACHE_DIR%"=="" set "CACHE_DIR=%LIBSCRIPT_CACHE_DIR%"
if not exist "!CACHE_DIR!" mkdir "!CACHE_DIR!" >nul 2>&1
set "CATALOG_JSON=!CACHE_DIR!\manifests_catalog_v2.json"
set "CATALOG_META=!CACHE_DIR!\manifests_catalog_v2.meta"
set "_MF_SIG=0"
if exist "!LIB_DIR!" (
    pushd "!LIB_DIR!"
    for /R %%F in (manifest.json) do set /a _MF_SIG+=1
    popd
)

set "_USE_CACHE=0"
if exist "!CATALOG_JSON!" if exist "!CATALOG_META!" (
    set /p _CACHED_SIG=<"!CATALOG_META!"
    if "!_CACHED_SIG!"=="!_MF_SIG!" (
        set "_JQ_CAT_CHK=!CATALOG_JSON:\=/!"
        jq -e --arg t "array" "type == $t and length > 0" "!_JQ_CAT_CHK!" >nul 2>nul
        if not errorlevel 1 set "_USE_CACHE=1"
    )
)

if "!_USE_CACHE!"=="1" (
    set "TMP_ARR=!CATALOG_JSON!"
) else (
    set "TMP_RAW=!_LS_TMP!\libscript_manifests_raw_!RANDOM!.jsonl"
    set "TMP_STAGE=!_LS_TMP!\libscript_manifests_arr_!RANDOM!.json"
    set "_JQ_MF_FILTER=!_LS_TMP!\libscript_mf_filter_!RANDOM!_!RANDOM!.jq"
    set "TMP_ARR=!CATALOG_JSON!"
    if exist "!TMP_RAW!" del /f /q "!TMP_RAW!" >nul 2>&1
    if exist "!LIB_DIR!" (
        call :_write_mf_jq "!_JQ_MF_FILTER!"
        pushd "!LIB_DIR!"
        for /R %%F in (manifest.json) do (
            jq -f "!_JQ_MF_FILTER!" "%%~fF" >> "!TMP_RAW!" 2>nul
        )
        popd
        del /f /q "!_JQ_MF_FILTER!" >nul 2>&1
    )
    if exist "!TMP_RAW!" (
        jq -s "." "!TMP_RAW!" > "!TMP_STAGE!" 2>nul
        del /f /q "!TMP_RAW!" >nul 2>&1
        set "_JQ_STG_CHK=!TMP_STAGE:\=/!"
        jq -e --arg t "array" "type == $t and length > 0" "!_JQ_STG_CHK!" >nul 2>nul
        if not errorlevel 1 (
            move /Y "!TMP_STAGE!" "!CATALOG_JSON!" >nul 2>&1 || del /f /q "!TMP_STAGE!" >nul 2>&1
            echo.!_MF_SIG!>"!CATALOG_META!"
        ) else (
            del /f /q "!TMP_STAGE!" >nul 2>&1
            set "TMP_ARR=!_LS_TMP!\libscript_manifests_empty_!RANDOM!.json"
            echo []> "!TMP_ARR!"
        )
    ) else (
        echo []> "!TMP_ARR!"
    )
)

set "_RS_TMP_DIR=%TEMP%"
if "!_RS_TMP_DIR!"=="" set "_RS_TMP_DIR=%TMP%"
if "!_RS_TMP_DIR!"=="" set "_RS_TMP_DIR=!CACHE_DIR!"
set "_RS_ENV_TMP=!_RS_TMP_DIR!\libscript_rs_env_!RANDOM!_!RANDOM!.json"
set "_JQ_MAN="
if defined TMP_ARR set "_JQ_MAN=!TMP_ARR:\=/!"
set "_JQ_ENV=!_RS_ENV_TMP:\=/!"
set "_JQ_L1=!REPO_ROOT:\=/!/engine/common"
set "_JQ_L2=!SCRIPT_DIR:\=/!"
set "_JQ_F=!SCRIPT_DIR:\=/!/resolve_stack.jq"
jq --arg target_os "!TARGET_OS!" --slurpfile manifests "!_JQ_MAN!" -n "{config: input, manifests: ($manifests[0] // [])}" "!_JQ_CFG!" > "!_RS_ENV_TMP!"
if errorlevel 1 (
    del /f /q "!_RS_ENV_TMP!" >nul 2>&1
    exit /b 1
)

if "!OUTPUT_FILE!"=="" (
    jq -L "!_JQ_L1!" -L "!_JQ_L2!" --arg target_os "!TARGET_OS!" -r -f "!_JQ_F!" "!_JQ_ENV!"
    set "_RS_RC=!ERRORLEVEL!"
    del /f /q "!_RS_ENV_TMP!" >nul 2>&1
    exit /b !_RS_RC!
) else (
    set "OUTPUT_FILE=!OUTPUT_FILE:/=\!"
    for %%P in ("!OUTPUT_FILE!") do set "OUT_DIR=%%~dpP"
    if not "!OUT_DIR!"=="" if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
    jq -L "!_JQ_L1!" -L "!_JQ_L2!" --arg target_os "!TARGET_OS!" -r -f "!_JQ_F!" "!_JQ_ENV!" > "!OUTPUT_FILE!"
    set "_RS_RC=!ERRORLEVEL!"
    del /f /q "!_RS_ENV_TMP!" >nul 2>&1
    if not "!_RS_RC!"=="0" exit /b !_RS_RC!
    echo [INFO] Execution plan generated at !OUTPUT_FILE!
)
exit /b 0

REM ## show_help
REM Displays command-line usage instructions for resolve_stack.cmd.
:show_help
echo Usage: %~nx0 ^<path_to_config.json^> [output_plan.json]
echo Resolves component dependencies and emits an execution plan.
exit /b 0

REM ## ensure_jq
REM Bootstraps _lib\utilities\jq when jq is not already available on PATH.
:ensure_jq
where jq >nul 2>&1
if not errorlevel 1 exit /b 0
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
where jq >nul 2>&1
if not errorlevel 1 exit /b 0
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install jq latest >nul 2>&1
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
where jq >nul 2>&1
exit /b !ERRORLEVEL!

REM ## _write_mf_jq
REM Writes the temporary jq filter that annotates each manifest with its relative _manifest_dir.
:_write_mf_jq
> "%~1" echo { _manifest_dir: (input_filename ^| gsub("\\\\"; "/") ^| sub("^.*/_lib/"; "_lib/") ^| sub("/manifest\\.json$"; "")) } + .
exit /b 0
