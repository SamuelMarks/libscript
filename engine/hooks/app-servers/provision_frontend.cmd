@echo off
REM # provision_frontend.cmd
REM ## Overview
REM Declarative Frontend & Kotlin Multiplatform (KMP) Build Orchestrator on Windows with reuse-else-create caching. Resolves NPM/Gradle dependencies, builds Angular 17+, Vite/React/JS SPAs, MFEs, and KMP (jsBrowserDistribution, wasmJsBrowserDistribution, Compose Desktop) targets, and stages to webroots.
REM ## Usage
REM call provision_frontend.cmd --app-dir <dir> --manifest <path> [--packaging <path>] [--force-rebuild] [--force-reinstall]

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
if "!LIBSCRIPT_PRE_BUILD_TS!"=="" set "LIBSCRIPT_PRE_BUILD_TS="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1

set "APP_DIR="
set "MANIFEST_PATH="
set "PACKAGING_PATH="
set "COMPUTE_SRC_HASH_DIR="
set "COMPUTE_PKG_HASH_DIR="
if "%FORCE_REBUILD%"=="" set "FORCE_REBUILD=0"
if "%FORCE_REINSTALL%"=="" set "FORCE_REINSTALL=0"
call :parse_args %*
goto :run_provision

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_arg=%~1"
set "_val=%~2"
set "_shifts=1"
if "!_arg!"=="--app-dir" (
    set "APP_DIR=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--manifest" (
    set "MANIFEST_PATH=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--packaging" (
    set "PACKAGING_PATH=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--compute-src-hash" (
    set "COMPUTE_SRC_HASH_DIR=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--compute-pkg-hash" (
    set "COMPUTE_PKG_HASH_DIR=!_val!"
    set "_shifts=2"
) else if /i "!_arg!"=="--force-rebuild" (
    set "FORCE_REBUILD=1"
) else if /i "!_arg!"=="--force-reinstall" (
    set "FORCE_REINSTALL=1"
)
shift
if "!_shifts!"=="2" shift
goto :parse_args

REM ## run_provision
REM Executes the frontend build and asset staging workflow.
:run_provision
if not "!COMPUTE_SRC_HASH_DIR!"=="" (
    call :compute_frontend_fingerprint "!COMPUTE_SRC_HASH_DIR!"
    echo.!_FE_FP!
    exit /b 0
)
if not "!COMPUTE_PKG_HASH_DIR!"=="" (
    pushd "!COMPUTE_PKG_HASH_DIR!" 2>nul
    call :compute_pkg_lock_hash
    popd
    echo.!_PKG_FP!
    exit /b 0
)
if "!APP_DIR!"=="" (
    echo Error: Missing --app-dir >&2
    exit /b 1
)
if "!PACKAGING_PATH!"=="" set "PACKAGING_PATH=!MANIFEST_PATH!"
if "!MANIFEST_PATH!"=="" set "MANIFEST_PATH=!PACKAGING_PATH!"
if "!PACKAGING_PATH!"=="" (
    echo Error: Missing --manifest or --packaging >&2
    exit /b 1
)

for %%A in ("!APP_DIR!") do set "APP_DIR=%%~fA"
set "WEBROOT_BASE=!APP_DIR!\webroot"
if not exist "!WEBROOT_BASE!" mkdir "!WEBROOT_BASE!"

call :install_node_deps "!APP_DIR!" ""

where jq >nul 2>nul
if errorlevel 1 exit /b 0
if not exist "!PACKAGING_PATH!" exit /b 0

set "_JQ_FE_FILE=!_LS_TMP!\libscript_fe_list_!RANDOM!_!RANDOM!.jq"
set "_JQ_PRE_FILE=!_LS_TMP!\libscript_fe_pre_!RANDOM!_!RANDOM!.jq"
set "_JQ_FW_FILE=!_LS_TMP!\libscript_fe_fw_!RANDOM!_!RANDOM!.jq"
set "_JQ_ENV_FILE=!_LS_TMP!\libscript_fe_env_!RANDOM!_!RANDOM!.jq"
call :_write_jq_helpers "!_JQ_FE_FILE!" "!_JQ_PRE_FILE!" "!_JQ_FW_FILE!" "!_JQ_ENV_FILE!"

for /f "usebackq delims=" %%i in (`jq -c -f "!_JQ_FE_FILE!" "!PACKAGING_PATH!" 2^>nul`) do (
    set "svc=%%i"
    call :provision_single_frontend
)

for /f "usebackq delims=" %%h in (`jq -c -f "!_JQ_PRE_FILE!" "!PACKAGING_PATH!" 2^>nul`) do (
    set "hook=%%h"
    call :check_monolithic_hook
)
del /f /q "!_JQ_FE_FILE!" "!_JQ_PRE_FILE!" "!_JQ_FW_FILE!" "!_JQ_ENV_FILE!" >nul 2>&1

exit /b 0

REM ## _write_jq_helpers
REM Writes temporary jq filters for frontend service discovery and environment serialization.
:_write_jq_helpers
> "%~1" echo ([ (.services ^| if type == "array" then .[] elif type == "object" then to_entries[] ^| (.value + {id: (.value.id // .key)}) else empty end) ^| select(.type == "static" or .type == "spa" or .type == "frontend" or .type == "kmp" or ((.framework == null) ^| not) or ((.target == null) ^| not)) ] + [ (.frontends ^| if type == "array" then .[] elif type == "object" then to_entries[] ^| (.value + {id: (.value.id // .key)}) else empty end) ])[]?
> "%~2" echo ((.lifecycle_hooks.pre_install // []) + (.hooks.pre_install // []))[]?
> "%~3" echo (.framework // "") ^| ascii_downcase
> "%~4" echo .env // {} ^| to_entries[]? ^| .key + "=" + (.value ^| tostring)
exit /b 0

REM ## compute_pkg_lock_hash
REM Computes a deterministic hash of package.json and lockfiles in the current directory.
:compute_pkg_lock_hash
set "_PKG_FP=none"
set "_PKG_TMP=!_LS_TMP!\libscript_pkg_fp_%RANDOM%.txt"
if exist "!_PKG_TMP!" del /f /q "!_PKG_TMP!" >nul 2>&1
for %%F in (package.json package-lock.json npm-shrinkwrap.json pnpm-lock.yaml yarn.lock) do (
    if exist "%%F" type "%%F" >> "!_PKG_TMP!" 2>nul
)
if exist "!_PKG_TMP!" (
    for /f "skip=1 tokens=1" %%H in ('certutil -hashfile "!_PKG_TMP!" SHA256 2^>nul') do (
        if "!_PKG_FP!"=="none" set "_PKG_FP=%%H"
    )
    del /f /q "!_PKG_TMP!" >nul 2>&1
)
exit /b 0

REM ## compute_frontend_fingerprint
REM Computes a deterministic fingerprint over frontend config files, src\, and public\ on Windows.
:compute_frontend_fingerprint
set "_CFF_DIR=%~1"
set "_FE_FP=none"
pushd "!_CFF_DIR!" 2>nul
if errorlevel 1 exit /b 0
set "_CFF_TMP=!_LS_TMP!\libscript_fe_fp_%RANDOM%.txt"
if exist "!_CFF_TMP!" del /f /q "!_CFF_TMP!" >nul 2>&1
for %%F in (package.json package-lock.json pnpm-lock.yaml yarn.lock angular.json vite.config.ts vite.config.js vite.config.mts tsconfig.json tsconfig.app.json tsconfig.spec.json index.html) do (
    if exist "%%F" (
        for %%Z in ("%%F") do echo.%%~nxZ:%%~zZ:%%~tZ>> "!_CFF_TMP!"
    )
)
if exist "src" (
    for /r "src" %%S in (*) do (
        echo.%%~nxS:%%~zS:%%~tS>> "!_CFF_TMP!"
    )
)
if exist "public" (
    for /r "public" %%P in (*) do (
        echo.%%~nxP:%%~zP:%%~tP>> "!_CFF_TMP!"
    )
)
if exist "!_CFF_TMP!" (
    for /f "skip=1 tokens=1" %%H in ('certutil -hashfile "!_CFF_TMP!" SHA256 2^>nul') do (
        if "!_FE_FP!"=="none" set "_FE_FP=%%H"
    )
    del /f /q "!_CFF_TMP!" >nul 2>&1
)
popd
exit /b 0

REM ## install_node_deps
REM Installs npm/pnpm/yarn dependencies in a target directory if package.json exists.
:install_node_deps
set "nd_dir=%~1"
set "nd_cmd=%~2"
if exist "!nd_dir!\package.json" (
    pushd "!nd_dir!"
    if "%FORCE_REINSTALL%"=="1" (
        if exist "node_modules" rmdir /s /q "node_modules" 2>nul
        if exist ".libscript_deps.sha256" del /f /q ".libscript_deps.sha256" 2>nul
    )
    call :compute_pkg_lock_hash
    set "_CACHED_PKG_FP="
    if exist "node_modules\.libscript_pkg_hash" (
        set /p _CACHED_PKG_FP=<"node_modules\.libscript_pkg_hash"
    )
    if not "%FORCE_REINSTALL%"=="1" if exist "node_modules\.libscript_pkg_hash" if "!_CACHED_PKG_FP!"=="!_PKG_FP!" (
        echo [REUSE] Frontend dependencies in !nd_dir! are up-to-date ^(hash !_PKG_FP!^).
        > ".libscript_deps.sha256" echo.!_PKG_FP!
        popd
        exit /b 0
    )
    if not "!nd_cmd!"=="" (
        call !nd_cmd!
    ) else (
        call npm install --no-audit --no-fund --no-package-lock || call npm install --legacy-peer-deps --no-audit --no-fund --no-package-lock
    )
    if not errorlevel 1 if exist "node_modules" (
        call :compute_pkg_lock_hash
        > "node_modules\.libscript_pkg_hash" echo.!_PKG_FP!
        > ".libscript_deps.sha256" echo.!_PKG_FP!
    )
    popd
)
exit /b 0

REM ## provision_single_frontend
REM Builds and stages a single frontend or KMP service entry.
:provision_single_frontend
goto :build_single_frontend
REM ## build_single_frontend
REM Alias for provision_single_frontend.
:build_single_frontend
goto :build_one_fe
REM ## build_one_fe
REM Alias for building a single frontend entry.
:build_one_fe
set "svc_id=default"
set "src_rel=."
set "inst_cmd="
set "build_cmd="
set "out_dir="
set "art_chk="
set "stage_override="
set "framework="
set "kmp_target="
set "_FE_SVC_TMP=!_LS_TMP!\libscript_fe_svc_!RANDOM!_!RANDOM!.json"
> "!_FE_SVC_TMP!" echo.!svc!

for /f "usebackq delims=" %%a in (`jq -r --arg d "default" ".id // .name // $d" "!_FE_SVC_TMP!" 2^>nul`) do set "svc_id=%%a"
for /f "usebackq delims=" %%b in (`jq -r --arg d "." ".source_dir // .working_dir // .cwd // $d" "!_FE_SVC_TMP!" 2^>nul`) do set "src_rel=%%b"
for /f "usebackq delims=" %%i in (`jq -r ".install_command // empty" "!_FE_SVC_TMP!" 2^>nul`) do set "inst_cmd=%%i"
for /f "usebackq delims=" %%c in (`jq -r ".build_command // empty" "!_FE_SVC_TMP!" 2^>nul`) do set "build_cmd=%%c"
for /f "usebackq delims=" %%d in (`jq -r ".output_dir // .dist_dir // empty" "!_FE_SVC_TMP!" 2^>nul`) do set "out_dir=%%d"
for /f "usebackq delims=" %%k in (`jq -r ".artifact_check // empty" "!_FE_SVC_TMP!" 2^>nul`) do set "art_chk=%%k"
for /f "usebackq delims=" %%s in (`jq -r ".stage_dir // empty" "!_FE_SVC_TMP!" 2^>nul`) do set "stage_override=%%s"
for /f "usebackq delims=" %%f in (`jq -r -f "!_JQ_FW_FILE!" "!_FE_SVC_TMP!" 2^>nul`) do set "framework=%%f"
for /f "usebackq delims=" %%e in (`jq -r ".target // empty" "!_FE_SVC_TMP!" 2^>nul`) do set "kmp_target=%%e"

set "src_dir=!APP_DIR!"
if defined src_rel if not "!src_rel!"=="." (
    set "src_rel_win=!src_rel:/=\!"
    if defined src_rel_win (
        if "!src_rel_win:~1,1!"==":" (
            set "src_dir=!src_rel_win!"
        ) else (
            set "src_dir=!APP_DIR!\!src_rel_win!"
        )
    )
)

set "target_webroot=!WEBROOT_BASE!\!svc_id!"
if defined stage_override if not "!stage_override!"=="" (
    set "stage_win=!stage_override:/=\!"
    if defined stage_win (
        if "!stage_win:~1,1!"==":" (
            set "target_webroot=!stage_win!"
        ) else (
            set "target_webroot=!APP_DIR!\!stage_win!"
        )
    )
)
if not exist "!target_webroot!" mkdir "!target_webroot!"

set "_fresh_hook_build=0"
set "_CACHED_FE_FP="
if exist "!src_dir!\package.json" (
    call :compute_frontend_fingerprint "!src_dir!"
    if exist "!src_dir!\.libscript_build.sha256" (
        set /p _CACHED_FE_FP=<"!src_dir!\.libscript_build.sha256"
    ) else if exist "!src_dir!\dist\.libscript_src_hash" (
        set /p _CACHED_FE_FP=<"!src_dir!\dist\.libscript_src_hash"
    )
    call :check_fe_artifact "!src_dir!" "!APP_DIR!" "!out_dir!" "!art_chk!"
    if "!_ART_EXISTS!"=="1" (
        if not "!LIBSCRIPT_PRE_BUILD_TS!"=="" (
            if "!_CACHED_FE_FP!"=="" set "_fresh_hook_build=1"
            if "!_CACHED_FE_FP!"=="!_FE_FP!" set "_fresh_hook_build=1"
        ) else if not "%FORCE_REBUILD%"=="1" (
            if not "!_CACHED_FE_FP!"=="" if "!_CACHED_FE_FP!"=="!_FE_FP!" set "_fresh_hook_build=1"
            if "!_fresh_hook_build!"=="0" if not exist "!src_dir!\.libscript_build.sha256" set "_fresh_hook_build=1"
        )
    )
)

if "%FORCE_REBUILD%"=="1" if "!_fresh_hook_build!"=="0" (
    if exist "!src_dir!\dist" rmdir /s /q "!src_dir!\dist" 2>nul
    if exist "!src_dir!\build" rmdir /s /q "!src_dir!\build" 2>nul
    if exist "!src_dir!\.angular" rmdir /s /q "!src_dir!\.angular" 2>nul
    if exist "!src_dir!\.vite" rmdir /s /q "!src_dir!\.vite" 2>nul
    if exist "!src_dir!\.libscript_build.sha256" del /f /q "!src_dir!\.libscript_build.sha256" 2>nul
    if exist "!src_dir!\.libscript_kmp_build.sha256" del /f /q "!src_dir!\.libscript_kmp_build.sha256" 2>nul
)

set "is_kmp=0"
if exist "!src_dir!\build.gradle.kts" set "is_kmp=1"
if exist "!src_dir!\build.gradle" set "is_kmp=1"
if not "!kmp_target!"=="" set "is_kmp=1"

if "!is_kmp!"=="1" (
    call :compute_frontend_fingerprint "!src_dir!"
    set "_CACHED_KMP_FP="
    if exist "!src_dir!\.libscript_kmp_build.sha256" (
        set /p _CACHED_KMP_FP=<"!src_dir!\.libscript_kmp_build.sha256"
    )
    set "_SKIP_KMP_BUILD=0"
    if not "%FORCE_REBUILD%"=="1" if not "!_CACHED_KMP_FP!"=="" if "!_CACHED_KMP_FP!"=="!_FE_FP!" set "_SKIP_KMP_BUILD=1"
    if "!_SKIP_KMP_BUILD!"=="1" (
        echo [REUSE] KMP Gradle build for '!svc_id!' in '!src_dir!' is up-to-date.
    ) else (
        call :run_kmp_build "!src_dir!" "!kmp_target!" "!build_cmd!"
        > "!src_dir!\.libscript_kmp_build.sha256" echo.!_FE_FP!
    )
    call :stage_assets "!src_dir!" "!target_webroot!" "!out_dir!"
    del /f /q "!_FE_SVC_TMP!" >nul 2>&1
    exit /b 0
)

if exist "!src_dir!\package.json" (
    if "!framework!"=="" (
        if exist "!src_dir!\angular.json" set "framework=angular"
        if exist "!src_dir!\vite.config.ts" set "framework=vite"
        if exist "!src_dir!\vite.config.js" set "framework=vite"
        if exist "!src_dir!\vite.config.mts" set "framework=vite"
    )
    if /i not "!src_dir!"=="!APP_DIR!" (
        call :install_node_deps "!src_dir!" "!inst_cmd!"
    ) else if not "!inst_cmd!"=="" (
        call :install_node_deps "!src_dir!" "!inst_cmd!"
    )
    call :compute_frontend_fingerprint "!src_dir!"
    set "_CACHED_FE_FP="
    if exist "!src_dir!\.libscript_build.sha256" (
        set /p _CACHED_FE_FP=<"!src_dir!\.libscript_build.sha256"
    ) else if exist "!src_dir!\dist\.libscript_src_hash" (
        set /p _CACHED_FE_FP=<"!src_dir!\dist\.libscript_src_hash"
    )
    set "_can_reuse_fe=0"
    call :check_fe_artifact "!src_dir!" "!APP_DIR!" "!out_dir!" "!art_chk!"
    if "!_ART_EXISTS!"=="1" (
        if "!_fresh_hook_build!"=="1" set "_can_reuse_fe=1"
        if not "%FORCE_REBUILD%"=="1" (
            if not "!_CACHED_FE_FP!"=="" if "!_CACHED_FE_FP!"=="!_FE_FP!" set "_can_reuse_fe=1"
            if "!_can_reuse_fe!"=="0" if not exist "!src_dir!\.libscript_build.sha256" set "_can_reuse_fe=1"
        )
    )
    if "!_can_reuse_fe!"=="1" (
        echo [REUSE] Frontend build for '!svc_id!' ^(!framework!^) in '!src_dir!' is up-to-date ^(hash !_FE_FP!^).
        > "!src_dir!\.libscript_build.sha256" echo.!_FE_FP!
        if exist "!src_dir!\dist" > "!src_dir!\dist\.libscript_src_hash" echo.!_FE_FP!
    ) else (
        echo [BUILD] Building frontend '!svc_id!' ^(!framework!^) in '!src_dir!'...
        if exist "!src_dir!\dist" rmdir /s /q "!src_dir!\dist" 2>nul
        if exist "!src_dir!\build" rmdir /s /q "!src_dir!\build" 2>nul
        if exist "!src_dir!\.angular\cache" rmdir /s /q "!src_dir!\.angular\cache" 2>nul
        if exist "!src_dir!\.vite" rmdir /s /q "!src_dir!\.vite" 2>nul
        if exist "!src_dir!\.libscript_build.sha256" del /f /q "!src_dir!\.libscript_build.sha256" 2>nul
        pushd "!src_dir!"
        for /f "usebackq delims=" %%v in (`jq -r -f "!_JQ_ENV_FILE!" "!_FE_SVC_TMP!" 2^>nul`) do (
            REM wincheck disable=CMD2013
            set "%%v"
        )
        if not "!build_cmd!"=="" (
            call !build_cmd!
        ) else if /i "!framework!"=="angular" (
            set "_ng_has_rel=0"
            if exist "angular.json" (
                jq -e ".projects[].architect.build.configurations.release" "angular.json" >nul 2>&1
                if not errorlevel 1 set "_ng_has_rel=1"
            )
            if "!_ng_has_rel!"=="1" (
                call npx ng build "--configuration=release"
            ) else (
                jq -e ".scripts.build" "package.json" >nul 2>&1
                if not errorlevel 1 (
                    call npm run build
                ) else (
                    call npx ng build "--configuration=production"
                )
            )
        ) else if /i "!framework!"=="vite" (
            jq -e ".scripts.build" "package.json" >nul 2>&1
            if not errorlevel 1 (
                call npm run build
            ) else (
                call npx vite build
            )
        ) else (
            jq -e ".scripts.build" "package.json" >nul 2>&1
            if not errorlevel 1 call npm run build
        )
        popd
        call :check_fe_artifact "!src_dir!" "!APP_DIR!" "!out_dir!" "!art_chk!"
        if "!_ART_EXISTS!"=="1" (
            > "!src_dir!\.libscript_build.sha256" echo.!_FE_FP!
            if exist "!src_dir!\dist" > "!src_dir!\dist\.libscript_src_hash" echo.!_FE_FP!
        )
    )
    call :stage_assets "!src_dir!" "!target_webroot!" "!out_dir!"
) else (
    call :stage_assets "!src_dir!" "!target_webroot!" "!out_dir!"
)
del /f /q "!_FE_SVC_TMP!" >nul 2>&1
exit /b 0

REM ## check_fe_artifact
REM Checks whether the compiled frontend artifact or index.html exists on disk.
:check_fe_artifact
set "_cfa_src=%~1"
set "_cfa_app=%~2"
set "_cfa_out=%~3"
set "_cfa_art=%~4"
set "_ART_EXISTS=0"
if defined _cfa_art if not "!_cfa_art!"=="" (
    set "_cfa_art_win=!_cfa_art:/=\!"
    if exist "!_cfa_src!\!_cfa_art_win!" set "_ART_EXISTS=1"
    if exist "!_cfa_app!\!_cfa_art_win!" set "_ART_EXISTS=1"
    exit /b 0
)
if defined _cfa_out if not "!_cfa_out!"=="" (
    set "_cfa_out_win=!_cfa_out:/=\!"
    if exist "!_cfa_src!\!_cfa_out_win!\index.html" set "_ART_EXISTS=1"
    if exist "!_cfa_app!\!_cfa_out_win!\index.html" set "_ART_EXISTS=1"
)
if exist "!_cfa_src!\dist\index.html" set "_ART_EXISTS=1"
for /d %%D in ("!_cfa_src!\dist\*") do (
    if exist "%%~fD\browser\index.html" set "_ART_EXISTS=1"
    if exist "%%~fD\index.html" set "_ART_EXISTS=1"
)
exit /b 0

REM ## run_kmp_build
REM Executes Kotlin Multiplatform Gradle tasks on Windows.
:run_kmp_build
set "k_dir=%~1"
set "k_tgt=%~2"
set "k_cmd=%~3"
if "!k_tgt!"=="" set "k_tgt=kmp-js"
set "gradle_bin=gradle"
if exist "!k_dir!\gradlew.bat" set "gradle_bin=gradlew.bat"

pushd "!k_dir!"
if not "!k_cmd!"=="" (
    call !k_cmd!
) else if /i "!k_tgt!"=="kmp-wasm" (
    call "!gradle_bin!" :composeApp:wasmJsBrowserDistribution
) else if /i "!k_tgt!"=="wasm" (
    call "!gradle_bin!" :composeApp:wasmJsBrowserDistribution
) else if /i "!k_tgt!"=="wasmJs" (
    call "!gradle_bin!" :composeApp:wasmJsBrowserDistribution
) else if /i "!k_tgt!"=="kmp-desktop" (
    call "!gradle_bin!" :composeApp:packageDistributionForCurrentOS
) else if /i "!k_tgt!"=="jvm" (
    call "!gradle_bin!" :composeApp:packageDistributionForCurrentOS
) else (
    call "!gradle_bin!" :composeApp:jsBrowserDistribution
)
popd
exit /b 0

REM ## stage_assets
REM Stages compiled Angular 17+ browser/, KMP productionExecutable/, or standard dist/ assets to target_webroot.
:stage_assets
set "st_src=%~1"
set "st_dst=%~2"
set "st_out=%~3"
if not exist "!st_dst!" mkdir "!st_dst!"

if defined st_out if not "!st_out!"=="" (
    set "st_out_win=!st_out:/=\!"
    if exist "!st_src!\!st_out_win!" (
        xcopy /E /I /Y "!st_src!\!st_out_win!\*" "!st_dst!" >nul 2>&1
        exit /b 0
    )
    if exist "!APP_DIR!\!st_out_win!" (
        xcopy /E /I /Y "!APP_DIR!\!st_out_win!\*" "!st_dst!" >nul 2>&1
        exit /b 0
    )
)

for /d %%D in ("!st_src!\dist\*") do (
    if exist "%%~fD\browser\index.html" (
        xcopy /E /I /Y "%%~fD\browser\*" "!st_dst!" >nul 2>&1
        exit /b 0
    )
    if exist "%%~fD\index.html" (
        xcopy /E /I /Y "%%~fD\*" "!st_dst!" >nul 2>&1
        exit /b 0
    )
)

if exist "!st_src!\composeApp\build\dist\wasmJs\productionExecutable" (
    xcopy /E /I /Y "!st_src!\composeApp\build\dist\wasmJs\productionExecutable\*" "!st_dst!" >nul 2>&1
    exit /b 0
)
if exist "!st_src!\composeApp\build\dist\js\productionExecutable" (
    xcopy /E /I /Y "!st_src!\composeApp\build\dist\js\productionExecutable\*" "!st_dst!" >nul 2>&1
    exit /b 0
)
if exist "!st_src!\build\dist\wasmJs\productionExecutable" (
    xcopy /E /I /Y "!st_src!\build\dist\wasmJs\productionExecutable\*" "!st_dst!" >nul 2>&1
    exit /b 0
)
if exist "!st_src!\build\dist\js\productionExecutable" (
    xcopy /E /I /Y "!st_src!\build\dist\js\productionExecutable\*" "!st_dst!" >nul 2>&1
    exit /b 0
)

if exist "!st_src!\dist" (
    xcopy /E /I /Y "!st_src!\dist\*" "!st_dst!" >nul 2>&1
    exit /b 0
)
if exist "!st_src!\build\index.html" (
    xcopy /E /I /Y "!st_src!\build\*" "!st_dst!" >nul 2>&1
    exit /b 0
)
exit /b 0

REM ## check_monolithic_hook
REM Checks and executes monolithic static asset collection hooks.
:check_monolithic_hook
set "h_cmd="
set "_FE_HOOK_TMP=!_LS_TMP!\libscript_fe_hk_!RANDOM!_!RANDOM!.json"
> "!_FE_HOOK_TMP!" echo.!hook!
for /f "usebackq delims=" %%c in (`jq -r ".command // empty" "!_FE_HOOK_TMP!" 2^>nul`) do set "h_cmd=%%c"
del /f /q "!_FE_HOOK_TMP!" >nul 2>&1
if "!h_cmd!"=="" exit /b 0
set "_FE_CMD_TMP=!_LS_TMP!\libscript_fe_cmd_!RANDOM!_!RANDOM!.txt"
> "!_FE_CMD_TMP!" echo.!h_cmd!
findstr /i /C:"collectstatic" /C:"paver" "!_FE_CMD_TMP!" >nul 2>&1
set "_FE_MATCH=!ERRORLEVEL!"
del /f /q "!_FE_CMD_TMP!" >nul 2>&1
if "!_FE_MATCH!"=="0" (
    pushd "!APP_DIR!"
    call !h_cmd!
    popd
)
exit /b 0
