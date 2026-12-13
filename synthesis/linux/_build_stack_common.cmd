@echo off
REM # _build_stack_common.cmd
REM
REM ## Overview
REM Unified declarative stack, multi-package, 4-way offline split, remote-repo streaming,
REM and meta-package builder engine on Windows shared by `build_deb.cmd`, `build_rpm.cmd`, and `build_apk.cmd`.
REM
REM ## Usage
REM call synthesis\linux\_build_stack_common.cmd --format <deb|rpm|apk> <TARGET_DIR_OR_PACKAGING_JSON> [OPTIONS]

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
if "!LIBSCRIPT_TARGET_OS!"=="" set "LIBSCRIPT_TARGET_OS="
if "!LIBSCRIPT_TARGET_DISTRO!"=="" set "LIBSCRIPT_TARGET_DISTRO="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "FMT=deb"
set "TARGET_SPEC="
set "OUT_PKG="
set "OUT_DIR="
set "VARIANT=online"
set "APP_NAME_OVR="
set "APP_VER_OVR="
set "ARCH_OVR=x86_64"
set "WITH_REPO=0"
set "MULTI_PKG=1"
set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_stack
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI flags for _build_stack_common.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_N=%~2"
set "_SHIFT=1"
call :parse_one_arg
if "!_SHOW_HELP!"=="1" exit /b 0
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## parse_one_arg
REM Evaluates a single CLI token (_A and optional _N) and sets _SHIFT accordingly.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--format" ( set "FMT=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,9!"=="--format=" ( set "FMT=!_A:~9!" & exit /b 0 )
if /i "!_A!"=="--out" ( set "OUT_PKG=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--output" ( set "OUT_PKG=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,6!"=="--out=" ( set "OUT_PKG=!_A:~6!" & exit /b 0 )
if /i "!_A:~0,9!"=="--output=" ( set "OUT_PKG=!_A:~9!" & exit /b 0 )
if /i "!_A!"=="--out-dir" ( set "OUT_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,10!"=="--out-dir=" ( set "OUT_DIR=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--online" ( set "VARIANT=online" & exit /b 0 )
if /i "!_A!"=="--offline" ( set "VARIANT=offline" & exit /b 0 )
if /i "!_A!"=="--variant" (
    if /i "!_N!"=="online" (
        set "VARIANT=online"
    ) else if /i "!_N!"=="offline" (
        set "VARIANT=offline"
    ) else (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT=!_N!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT=!_N!"
    )
    set "_SHIFT=2"
    exit /b 0
)
if /i "!_A:~0,10!"=="--variant=" (
    set "_VV=!_A:~10!"
    if /i "!_VV!"=="online" (
        set "VARIANT=online"
    ) else if /i "!_VV!"=="offline" (
        set "VARIANT=offline"
    ) else (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT=!_VV!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT=!_VV!"
    )
    exit /b 0
)
if /i "!_A!"=="--prefer-distro" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_CLI_VARIANT=distro"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_VARIANT=distro"
    exit /b 0
)
if /i "!_A!"=="--prefer-libscript" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_CLI_VARIANT=libscript"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_VARIANT=libscript"
    exit /b 0
)
if /i "!_A!"=="--distro-components" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_DISTRO_COMPONENTS=!_N!"
    set "_SHIFT=2"
    exit /b 0
)
if /i "!_A:~0,20!"=="--distro-components=" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_DISTRO_COMPONENTS=!_A:~20!"
    exit /b 0
)
if /i "!_A!"=="--libscript-components" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!_N!"
    set "_SHIFT=2"
    exit /b 0
)
if /i "!_A:~0,23!"=="--libscript-components=" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!_A:~23!"
    exit /b 0
)
if /i "!_A!"=="--target-distro" ( set "LIBSCRIPT_TARGET_DISTRO=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,16!"=="--target-distro=" ( set "LIBSCRIPT_TARGET_DISTRO=!_A:~16!" & exit /b 0 )
if /i "!_A!"=="--online-remote-repo" ( set "VARIANT=online" & exit /b 0 )
if /i "!_A!"=="--repo-base-url" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--cache-dir" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--source-dir" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--app-name" ( set "APP_NAME_OVR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--app-version" ( set "APP_VER_OVR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--arch" ( set "ARCH_OVR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--with-repo" ( set "WITH_REPO=1" & exit /b 0 )
if /i "!_A!"=="--monolithic" ( set "MULTI_PKG=0" & exit /b 0 )
if /i "!_A!"=="--multi-package" ( set "MULTI_PKG=1" & exit /b 0 )
if /i "!_A!"=="--fast-smoke" exit /b 0
if /i "!_A!"=="--force-cross" exit /b 0
if "!_A:~0,1!"=="-" exit /b 0
if "!TARGET_SPEC!"=="" set "TARGET_SPEC=!_A!"
exit /b 0

REM ## show_help
REM Displays usage instructions for _build_stack_common.cmd.
:show_help
echo Usage: %~nx0 --format ^<deb^|rpm^|apk^> ^<TARGET_DIR_OR_PACKAGING_JSON^> [OPTIONS]
exit /b 0

REM ## run_stack
REM Orchestrates branding, templates, 4-way offline split or online staging, and meta-package assembly.
:run_stack
if "!TARGET_SPEC!"=="" ( echo [ERROR] Target directory or packaging.json is required. 1>&2 & exit /b 1 )
if /i "!TARGET_SPEC!"=="openedx" set "TARGET_SPEC=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx"

set "PKG_JSON=!TARGET_SPEC!"
if exist "!TARGET_SPEC!\packaging.json" set "PKG_JSON=!TARGET_SPEC!\packaging.json"
if not exist "!PKG_JSON!" (
    echo [ERROR] packaging.json not found at: !PKG_JSON! 1>&2
    exit /b 1
)

set "APP_ID=libscript-app"
for /f "usebackq delims=" %%I in (`jq -r ".name // .app_id // empty" "!PKG_JSON!" 2^>nul`) do set "APP_ID=%%I"
set "APP_TITLE=!APP_NAME_OVR!"
if "!APP_TITLE!"=="" (
    set "APP_TITLE=LibScript Deployment"
    for /f "usebackq delims=" %%T in (`jq -r ".title // .app_title // .name // empty" "!PKG_JSON!" 2^>nul`) do set "APP_TITLE=%%T"
)
set "CLEAN_VER=!APP_VER_OVR!"
if "!CLEAN_VER!"=="" (
    set "CLEAN_VER=1.0.0"
    for /f "usebackq delims=" %%V in (`jq -r ".version // empty" "!PKG_JSON!" 2^>nul`) do set "CLEAN_VER=%%V"
)
if defined CLEAN_VER set "CLEAN_VER=!CLEAN_VER:-=.!"

if "!OUT_DIR!"=="" set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\dist\!FMT!"
if not "!OUT_PKG!"=="" (
    for %%O in ("!OUT_PKG!") do set "OUT_DIR=%%~dpO"
    if defined OUT_DIR (
        if "!OUT_DIR:~-1!"=="\" set "OUT_DIR=!OUT_DIR:~0,-1!"
    )
) else (
    if /i "!FMT!"=="deb" set "OUT_PKG=!OUT_DIR!\!APP_ID!_!CLEAN_VER!-!VARIANT!_amd64.deb"
    if /i "!FMT!"=="rpm" set "OUT_PKG=!OUT_DIR!\!APP_ID!-!CLEAN_VER!-1.!VARIANT!.x86_64.rpm"
    if /i "!FMT!"=="apk" set "OUT_PKG=!OUT_DIR!\!APP_ID!-!CLEAN_VER!-r1.x86_64.apk"
)
if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"

set "WORK_DIR=!_LS_TMP!\ls_bld_!FMT!_!APP_ID!_!RANDOM!"
if not exist "!WORK_DIR!" mkdir "!WORK_DIR!"

call "!SCRIPT_DIR!\synthesize_branding.cmd" "!PKG_JSON!" --output-dir "!WORK_DIR!\branding" --app-id "!APP_ID!" --app-title "!APP_TITLE!" >nul
call "!SCRIPT_DIR!\template_linux_pkg.cmd" "!PKG_JSON!" --stage-dir "!WORK_DIR!\tpl" --preseed-out "!OUT_PKG!.preseed.cfg" --seed-out "!OUT_PKG!.seed.env.example" --variant "!VARIANT!" --app-name "!APP_TITLE!" --app-version "!CLEAN_VER!"

set "STAGE_ROOT=!WORK_DIR!\root"
if not exist "!STAGE_ROOT!\opt\libscript\!APP_ID!\bin" mkdir "!STAGE_ROOT!\opt\libscript\!APP_ID!\bin"
if not exist "!STAGE_ROOT!\usr\share\doc\!APP_ID!" mkdir "!STAGE_ROOT!\usr\share\doc\!APP_ID!"
if not exist "!STAGE_ROOT!\usr\share\licenses\!APP_ID!" mkdir "!STAGE_ROOT!\usr\share\licenses\!APP_ID!"
copy /Y "!PKG_JSON!" "!STAGE_ROOT!\opt\libscript\!APP_ID!\packaging.json" >nul
copy /Y "!WORK_DIR!\branding\copyright" "!STAGE_ROOT!\usr\share\doc\!APP_ID!\copyright" >nul
copy /Y "!WORK_DIR!\branding\LICENSE.txt" "!STAGE_ROOT!\usr\share\licenses\!APP_ID!\LICENSE" >nul

set "_BSC_PLAT=debian"
set "_BSC_PM=apt-get"
if /i "!FMT!"=="apk" ( set "_BSC_PLAT=alpine" & set "_BSC_PM=apk" )
if /i "!FMT!"=="rpm" ( set "_BSC_PLAT=rocky" & set "_BSC_PM=dnf" )
if /i "!FMT!"=="deb" if /i "!LIBSCRIPT_TARGET_DISTRO!"=="ubuntu" set "_BSC_PLAT=ubuntu"

set "META_DEPS="
for /f "usebackq tokens=1,2 delims=:" %%C in (`jq -r --arg sl "/" --arg cl ":" --arg lt "latest" ".chained_packages[]? | ((.id // (.component | split($sl) | last)) + $cl + (.version // $lt))" "!PKG_JSON!" 2^>nul`) do (
    call :process_chained_comp "%%C" "%%D"
)

if /i "!VARIANT!"=="offline" (
    for %%P in (engine runtimes databases codebase) do (
        set "_PR=!WORK_DIR!\part_%%P"
        if not exist "!_PR!\opt\libscript\!APP_ID!" mkdir "!_PR!\opt\libscript\!APP_ID!"
        if not exist "!_PR!\usr\share\doc\!APP_ID!-%%P" mkdir "!_PR!\usr\share\doc\!APP_ID!-%%P"
        if not exist "!_PR!\usr\share\licenses\!APP_ID!-%%P" mkdir "!_PR!\usr\share\licenses\!APP_ID!-%%P"
        echo subpackage=%%P> "!_PR!\opt\libscript\!APP_ID!\.linux_pkg_part_%%P"
        copy /Y "!WORK_DIR!\branding\copyright" "!_PR!\usr\share\doc\!APP_ID!-%%P\copyright" >nul
        copy /Y "!WORK_DIR!\branding\LICENSE.txt" "!_PR!\usr\share\licenses\!APP_ID!-%%P\LICENSE" >nul
        set "_POUT=!OUT_DIR!\!APP_ID!-%%P_!CLEAN_VER!-1_amd64.deb"
        if /i "!FMT!"=="rpm" set "_POUT=!OUT_DIR!\!APP_ID!-%%P-!CLEAN_VER!-1.x86_64.rpm"
        if /i "!FMT!"=="apk" set "_POUT=!OUT_DIR!\!APP_ID!-%%P-!CLEAN_VER!-r1.x86_64.apk"
        call "!SCRIPT_DIR!\_pack_archive.cmd" --format "!FMT!" --out "!_POUT!" --name "!APP_ID!-%%P" --version "!CLEAN_VER!" --arch "!ARCH_OVR!" --summary "!APP_TITLE! Offline Layer (%%P)" --root-dir "!_PR!" --hooks-dir "!WORK_DIR!\tpl\hooks"
        if "!META_DEPS!"=="" ( set "META_DEPS=!APP_ID!-%%P" ) else ( set "META_DEPS=!META_DEPS!, !APP_ID!-%%P" )
    )
)

call "!SCRIPT_DIR!\_pack_archive.cmd" --format "!FMT!" --out "!OUT_PKG!" --name "!APP_ID!" --version "!CLEAN_VER!" --arch "!ARCH_OVR!" --summary "!APP_TITLE! Stack Package" --depends "!META_DEPS!" --root-dir "!STAGE_ROOT!" --hooks-dir "!WORK_DIR!\tpl\hooks" --debconf-dir "!WORK_DIR!\tpl\debconf"

if "!MULTI_PKG!"=="1" (
    set "META_OUT=!OUT_DIR!\!APP_ID!-meta_!CLEAN_VER!-1_all.deb"
    if /i "!FMT!"=="rpm" set "META_OUT=!OUT_DIR!\!APP_ID!-meta-!CLEAN_VER!-1.noarch.rpm"
    if /i "!FMT!"=="apk" set "META_OUT=!OUT_DIR!\!APP_ID!-meta-!CLEAN_VER!-r1.noarch.apk"
    call "!SCRIPT_DIR!\_pack_archive.cmd" --format "!FMT!" --out "!META_OUT!" --name "!APP_ID!-meta" --version "!CLEAN_VER!" --arch "all" --summary "!APP_TITLE! Coordinating Meta-Package" --depends "!META_DEPS!" --root-dir "!STAGE_ROOT!" --hooks-dir "!WORK_DIR!\tpl\hooks"
)

if "!WITH_REPO!"=="1" (
    if /i "!FMT!"=="deb" call "!LIBSCRIPT_ROOT_DIR!\synthesis\repogen\deb_index.cmd" "!OUT_DIR!"
    if /i "!FMT!"=="rpm" call "!LIBSCRIPT_ROOT_DIR!\synthesis\repogen\rpm_index.cmd" "!OUT_DIR!"
    if /i "!FMT!"=="apk" call "!LIBSCRIPT_ROOT_DIR!\synthesis\repogen\apk_index.cmd" "!OUT_DIR!"
)

rmdir /s /q "!WORK_DIR!" 2>nul
echo [PASS] Successfully built Linux .!FMT! ^(!VARIANT!^): !OUT_PKG!
exit /b 0

REM ## process_chained_comp
REM Resolves distro vs libscript variant for component (%1, %2) and appends native or libscript-<comp> dependencies.
:process_chained_comp
set "_PCC_C=%~1"
set "_PCC_V=%~2"
set "_SV_OS=!LIBSCRIPT_TARGET_OS!"
set "_SV_DS=!LIBSCRIPT_TARGET_DISTRO!"
set "LIBSCRIPT_TARGET_OS=!_BSC_PLAT!"
set "LIBSCRIPT_TARGET_DISTRO=!_BSC_PLAT!"
set "LIBSCRIPT_WINNING_VARIANT="
call "!VR_CMD!" :libscript_resolve_variant "!_PCC_C!" "!_PCC_V!" "package"
if /i "!LIBSCRIPT_WINNING_VARIANT!"=="distro" (
    set "RESOLVED_DISTRO_PKGS="
    call "!VR_CMD!" :libscript_resolve_distro_pkg_spec "!_PCC_C!" "!_PCC_V!" "!_BSC_PLAT!" "!_BSC_PM!"
    if "!RESOLVED_DISTRO_PKGS!"=="" set "RESOLVED_DISTRO_PKGS=!_PCC_C!"
    for %%N in (!RESOLVED_DISTRO_PKGS!) do (
        if "!META_DEPS!"=="" ( set "META_DEPS=%%N" ) else ( set "META_DEPS=!META_DEPS!, %%N" )
    )
    set "LIBSCRIPT_TARGET_OS=!_SV_OS!"
    set "LIBSCRIPT_TARGET_DISTRO=!_SV_DS!"
    exit /b 0
)
set "LIBSCRIPT_TARGET_OS=!_SV_OS!"
set "LIBSCRIPT_TARGET_DISTRO=!_SV_DS!"
call "!SCRIPT_DIR!\build_component_linux_pkg.cmd" --component "!_PCC_C!" --version "1.0.0" --format "!FMT!" --variant "!VARIANT!" --out-dir "!OUT_DIR!" >nul
if "!META_DEPS!"=="" ( set "META_DEPS=libscript-!_PCC_C!" ) else ( set "META_DEPS=!META_DEPS!, libscript-!_PCC_C!" )
exit /b 0
