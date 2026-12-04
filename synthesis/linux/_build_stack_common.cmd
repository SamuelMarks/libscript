@echo off
:: # _build_stack_common.cmd
::
:: ## Overview
:: Unified declarative stack, multi-package, 4-way offline split, remote-repo streaming,
:: and meta-package builder engine on Windows shared by `build_deb.cmd`, `build_rpm.cmd`, and `build_apk.cmd`.
::
:: ## Usage
:: call synthesis\linux\_build_stack_common.cmd --format <deb|rpm|apk> <TARGET_DIR_OR_PACKAGING_JSON> [OPTIONS]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "FMT=deb"
set "TARGET_SPEC="
set "OUT_PKG="
set "OUT_DIR="
set "VARIANT=online"
set "ONLINE_REMOTE_REPO=0"
set "REPO_BASE_URL=https://releases.libscript.org/linux"
set "CACHE_DIR="
set "SOURCE_DIR="
set "APP_NAME_OVR="
set "APP_VER_OVR="
set "ARCH_OVR=x86_64"
set "WITH_REPO=0"
set "MULTI_PKG=1"
set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"
goto :parse_args

:: ## parse_args
:: Parses CLI flags for _build_stack_common.cmd.
:parse_args
if "%~1"=="" goto :run_stack
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="--format" ( set "FMT=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--format=" ( set "FMT=!_A:~9!" & shift & goto :parse_args )
if /i "!_A!"=="--out" ( set "OUT_PKG=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--output" ( set "OUT_PKG=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,6!"=="--out=" ( set "OUT_PKG=!_A:~6!" & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--output=" ( set "OUT_PKG=!_A:~9!" & shift & goto :parse_args )
if /i "!_A!"=="--out-dir" ( set "OUT_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--out-dir=" ( set "OUT_DIR=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--online" ( set "VARIANT=online" & shift & goto :parse_args )
if /i "!_A!"=="--offline" ( set "VARIANT=offline" & set "ONLINE_REMOTE_REPO=0" & shift & goto :parse_args )
if /i "!_A!"=="--variant" (
    if /i "%~2"=="online" ( set "VARIANT=online" ) else if /i "%~2"=="offline" ( set "VARIANT=offline" & set "ONLINE_REMOTE_REPO=0" ) else ( set "LIBSCRIPT_CLI_VARIANT=%~2" & set "LIBSCRIPT_VARIANT=%~2" )
    shift & shift & goto :parse_args
)
if /i "!_A:~0,10!"=="--variant=" (
    set "_VV=!_A:~10!"
    if /i "!_VV!"=="online" ( set "VARIANT=online" ) else if /i "!_VV!"=="offline" ( set "VARIANT=offline" & set "ONLINE_REMOTE_REPO=0" ) else ( set "LIBSCRIPT_CLI_VARIANT=!_VV!" & set "LIBSCRIPT_VARIANT=!_VV!" )
    shift & goto :parse_args
)
if /i "!_A!"=="--prefer-distro" ( set "LIBSCRIPT_CLI_VARIANT=distro" & set "LIBSCRIPT_VARIANT=distro" & shift & goto :parse_args )
if /i "!_A!"=="--prefer-libscript" ( set "LIBSCRIPT_CLI_VARIANT=libscript" & set "LIBSCRIPT_VARIANT=libscript" & shift & goto :parse_args )
if /i "!_A!"=="--distro-components" ( set "LIBSCRIPT_DISTRO_COMPONENTS=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,20!"=="--distro-components=" ( set "LIBSCRIPT_DISTRO_COMPONENTS=!_A:~20!" & shift & goto :parse_args )
if /i "!_A!"=="--libscript-components" ( set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,23!"=="--libscript-components=" ( set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!_A:~23!" & shift & goto :parse_args )
if /i "!_A!"=="--target-distro" ( set "LIBSCRIPT_TARGET_DISTRO=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,16!"=="--target-distro=" ( set "LIBSCRIPT_TARGET_DISTRO=!_A:~16!" & shift & goto :parse_args )
if /i "!_A!"=="--online-remote-repo" ( set "ONLINE_REMOTE_REPO=1" & set "VARIANT=online" & shift & goto :parse_args )
if /i "!_A!"=="--repo-base-url" ( set "REPO_BASE_URL=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--cache-dir" ( set "CACHE_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--source-dir" ( set "SOURCE_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--app-name" ( set "APP_NAME_OVR=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--app-version" ( set "APP_VER_OVR=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--arch" ( set "ARCH_OVR=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--with-repo" ( set "WITH_REPO=1" & shift & goto :parse_args )
if /i "!_A!"=="--monolithic" ( set "MULTI_PKG=0" & shift & goto :parse_args )
if /i "!_A!"=="--multi-package" ( set "MULTI_PKG=1" & shift & goto :parse_args )
if /i "!_A!"=="--fast-smoke" ( shift & goto :parse_args )
if /i "!_A!"=="--force-cross" ( shift & goto :parse_args )
if "!_A:~0,1!"=="-" ( shift & goto :parse_args )
if "!TARGET_SPEC!"=="" set "TARGET_SPEC=%~1"
shift
goto :parse_args

:: ## show_help
:: Displays usage instructions for _build_stack_common.cmd.
:show_help
echo Usage: %~nx0 --format ^<deb^|rpm^|apk^> ^<TARGET_DIR_OR_PACKAGING_JSON^> [OPTIONS]
exit /b 0

:: ## run_stack
:: Orchestrates branding, templates, 4-way offline split or online staging, and meta-package assembly.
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
for /f "usebackq delims=" %%I in (`jq -r ".name // .app_id // \"libscript-app\"" "!PKG_JSON!" 2^>nul`) do set "APP_ID=%%I"
set "APP_TITLE=!APP_NAME_OVR!"
if "!APP_TITLE!"=="" (
    for /f "usebackq delims=" %%T in (`jq -r ".title // .app_title // .name // \"LibScript Deployment\"" "!PKG_JSON!" 2^>nul`) do set "APP_TITLE=%%T"
)
set "CLEAN_VER=!APP_VER_OVR!"
if "!CLEAN_VER!"=="" (
    for /f "usebackq delims=" %%V in (`jq -r ".version // \"1.0.0\"" "!PKG_JSON!" 2^>nul`) do set "CLEAN_VER=%%V"
)
set "CLEAN_VER=!CLEAN_VER:-=.!"

if "!OUT_DIR!"=="" set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\dist\!FMT!"
if not "!OUT_PKG!"=="" (
    for %%O in ("!OUT_PKG!") do set "OUT_DIR=%%~dpO"
    if "!OUT_DIR:~-1!"=="\" set "OUT_DIR=!OUT_DIR:~0,-1!"
) else (
    if /i "!FMT!"=="deb" set "OUT_PKG=!OUT_DIR!\!APP_ID!_!CLEAN_VER!-!VARIANT!_amd64.deb"
    if /i "!FMT!"=="rpm" set "OUT_PKG=!OUT_DIR!\!APP_ID!-!CLEAN_VER!-1.!VARIANT!.x86_64.rpm"
    if /i "!FMT!"=="apk" set "OUT_PKG=!OUT_DIR!\!APP_ID!-!CLEAN_VER!-r1.x86_64.apk"
)
if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"

set "WORK_DIR=%TEMP%\ls_bld_!FMT!_!APP_ID!_%RANDOM%"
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
for /f "usebackq tokens=1,2 delims=:" %%C in (`jq -r ".chained_packages[]? | \"\(.id // (.component | split(\"/\") | last)):\(.version // \"latest\")\"" "!PKG_JSON!" 2^>nul`) do (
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
        call "!SCRIPT_DIR!\_pack_archive.cmd" --format "!FMT!" --out "!_POUT!" --name "!APP_ID!-%%P" --version "!CLEAN_VER!" --arch "!ARCH_OVR!" --summary "!APP_TITLE! Offline Layer ^(%%P^)" --root-dir "!_PR!" --hooks-dir "!WORK_DIR!\tpl\hooks"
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

:: ## process_chained_comp
:: Resolves distro vs libscript variant for component (%1, %2) and appends native or libscript-<comp> dependencies.
:process_chained_comp
set "_PCC_C=%~1"
set "_PCC_V=%~2"
set "_SV_OS=!LIBSCRIPT_TARGET_OS!"
set "_SV_DS=!LIBSCRIPT_TARGET_DISTRO!"
set "LIBSCRIPT_TARGET_OS=!_BSC_PLAT!"
set "LIBSCRIPT_TARGET_DISTRO=!_BSC_PLAT!"
call "!VR_CMD!" :libscript_resolve_variant "!_PCC_C!" "!_PCC_V!" "package"
if /i "!LIBSCRIPT_WINNING_VARIANT!"=="distro" (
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
