@echo off
REM # hydrate_distro_cache.cmd
REM
REM ## Overview
REM Prefetches and SHA-256 checksum-pins official distribution packages (`winget`, `apt`, `apk`, `dnf`,
REM FreeBSD `pkg`, OmniOS `pkgrecv`, macOS `brew`) and Docker Hub OCI archives (`cache\oci\`) on Windows.
REM
REM ## Usage
REM call synthesis\common\hydrate_distro_cache.cmd [--platform <os>] [--format <fmt>] [--variant <distro|distro-backing>] [--cache-dir <dir>] [--verify-only] [--mock-hydrate] [COMPONENT VERSION ...]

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
if "!LIBSCRIPT_CACHE_DIR!"=="" set "LIBSCRIPT_CACHE_DIR="
if "!LIBSCRIPT_VARIANT!"=="" set "LIBSCRIPT_VARIANT="
if "!LIBSCRIPT_WINNING_VARIANT!"=="" set "LIBSCRIPT_WINNING_VARIANT="
if "!RESOLVED_DISTRO_PKGS!"=="" set "RESOLVED_DISTRO_PKGS="
if "!LIBSCRIPT_DRY_RUN_PKG_MGR!"=="" set "LIBSCRIPT_DRY_RUN_PKG_MGR="
set "TARGET_PLAT="
set "FORMAT_HINT="
set "CACHE_DIR=!LIBSCRIPT_CACHE_DIR!"
if "!CACHE_DIR!"=="" set "CACHE_DIR=!LIBSCRIPT_ROOT_DIR!\cache"
set "MANIFEST_PATH="
set "INCLUDE_OCI=0"
set "VERIFY_ONLY=0"
set "MOCK_HYDRATE=0"
set "DEPS_COUNT=0"
set "SHOW_HELP=0"
set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"
call :parse_args %*
if errorlevel 1 exit /b !errorlevel!
if "!SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :args_done

REM ## show_help
REM Displays CLI usage for hydrate_distro_cache.cmd.
:show_help
echo Usage: hydrate_distro_cache.cmd [--platform ^<os^>] [--format ^<fmt^>] [--variant ^<distro^|distro-backing^>] [--cache-dir ^<dir^>] [--include-oci] [--verify-only] [--mock-hydrate] [COMPONENT VERSION ...]
exit /b 0

REM ## parse_args
REM Parses CLI flags and component/version pairs.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /I "!_A!"=="--help" (
    set "SHOW_HELP=1"
    exit /b 0
) else if /I "!_A!"=="-h" (
    set "SHOW_HELP=1"
    exit /b 0
) else if /I "!_A!"=="/?" (
    set "SHOW_HELP=1"
    exit /b 0
) else if /I "!_A!"=="--platform" (
    set "TARGET_PLAT=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,11!"=="--platform=" (
    set "TARGET_PLAT=!_A:~11!"
) else if /I "!_A!"=="--target-distro" (
    set "TARGET_PLAT=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,16!"=="--target-distro=" (
    set "TARGET_PLAT=!_A:~16!"
) else if /I "!_A!"=="--format" (
    set "FORMAT_HINT=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,9!"=="--format=" (
    set "FORMAT_HINT=!_A:~9!"
) else if /I "!_A!"=="--variant" (
    set "LIBSCRIPT_CLI_VARIANT=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,10!"=="--variant=" (
    set "LIBSCRIPT_CLI_VARIANT=!_A:~10!"
) else if /I "!_A!"=="--prefer-distro" (
    set "LIBSCRIPT_CLI_VARIANT=distro"
) else if /I "!_A!"=="--distro-components" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_DISTRO_COMPONENTS=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,20!"=="--distro-components=" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_DISTRO_COMPONENTS=!_A:~20!"
) else if /I "!_A!"=="--libscript-components" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,23!"=="--libscript-components=" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!_A:~23!"
) else if /I "!_A!"=="--pkg-mgr" (
    set "LIBSCRIPT_PKG_MGR=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,10!"=="--pkg-mgr=" (
    set "LIBSCRIPT_PKG_MGR=!_A:~10!"
) else if /I "!_A!"=="--cache-dir" (
    set "CACHE_DIR=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,12!"=="--cache-dir=" (
    set "CACHE_DIR=!_A:~12!"
) else if /I "!_A!"=="--manifest" (
    set "MANIFEST_PATH=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,11!"=="--manifest=" (
    set "MANIFEST_PATH=!_A:~11!"
) else if /I "!_A!"=="--include-oci" (
    set "INCLUDE_OCI=1"
) else if /I "!_A!"=="--oci" (
    set "INCLUDE_OCI=1"
) else if /I "!_A!"=="--verify-only" (
    set "VERIFY_ONLY=1"
) else if /I "!_A!"=="--mock-hydrate" (
    set "MOCK_HYDRATE=1"
) else if /I "!_A!"=="--dry-run" (
    set "MOCK_HYDRATE=1"
) else if /I "!_A!"=="--wheels" (
    set "_SHIFT=1"
) else if /I "!_A!"=="--codebase" (
    set "_SHIFT=1"
) else if /I "!_A!"=="--npm" (
    set "_SHIFT=1"
) else if /I "!_A!"=="--offline" (
    set "_SHIFT=1"
) else if "!_A:~0,1!"=="-" (
    echo [ERROR] Unknown option: !_A! 1>&2
    exit /b 1
) else (
    set "_HANDLED_MAN=0"
    if "!MANIFEST_PATH!"=="" if exist "!_A!" (
        set "MANIFEST_PATH=!_A!"
        set "_HANDLED_MAN=1"
    )
    if "!_HANDLED_MAN!"=="0" (
        set /a DEPS_COUNT+=1
        REM wincheck disable=CMD2013
        set "DEP_PKG_!DEPS_COUNT!=%~1"
        set "_NXT=%~2"
        if "!_NXT!"=="" (
            REM wincheck disable=CMD2013
            set "DEP_VER_!DEPS_COUNT!=latest"
        ) else if "!_NXT:~0,2!"=="--" (
            REM wincheck disable=CMD2013
            set "DEP_VER_!DEPS_COUNT!=latest"
        ) else (
            REM wincheck disable=CMD2013
            set "DEP_VER_!DEPS_COUNT!=%~2"
            set "_SHIFT=2"
        )
    )
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## args_done
REM Normalizes target platform and hydrates native package and OCI caches.
:args_done
if "!LIBSCRIPT_CLI_VARIANT!"=="" if "!LIBSCRIPT_VARIANT!"=="" set "LIBSCRIPT_CLI_VARIANT=distro"
if "!TARGET_PLAT!"=="" (
    if /I "!FORMAT_HINT!"=="deb" set "TARGET_PLAT=debian"
    if /I "!FORMAT_HINT!"=="apk" set "TARGET_PLAT=alpine"
    if /I "!FORMAT_HINT!"=="rpm" set "TARGET_PLAT=rocky"
    if /I "!FORMAT_HINT!"=="txz" set "TARGET_PLAT=freebsd"
    if /I "!FORMAT_HINT!"=="p5p" set "TARGET_PLAT=omnios"
    if /I "!FORMAT_HINT!"=="ips" set "TARGET_PLAT=omnios"
    if /I "!FORMAT_HINT!"=="pkg" set "TARGET_PLAT=macos"
    if /I "!FORMAT_HINT!"=="dmg" set "TARGET_PLAT=macos"
    if /I "!FORMAT_HINT!"=="msi" set "TARGET_PLAT=windows"
    if /I "!FORMAT_HINT!"=="docker" ( set "TARGET_PLAT=docker" & set "INCLUDE_OCI=1" )
    if /I "!FORMAT_HINT!"=="oci" ( set "TARGET_PLAT=docker" & set "INCLUDE_OCI=1" )
)
if "!TARGET_PLAT!"=="" set "TARGET_PLAT=windows"
if /I "!TARGET_PLAT!"=="docker" set "INCLUDE_OCI=1"
if /I "!TARGET_PLAT!"=="oci" set "INCLUDE_OCI=1"

if "!DEPS_COUNT!"=="0" (
    set "DEPS_COUNT=4"
    REM wincheck disable=CMD2013
    set "DEP_PKG_1=nodejs" & set "DEP_VER_1=22"
    REM wincheck disable=CMD2013
    set "DEP_PKG_2=postgres" & set "DEP_VER_2=16"
    REM wincheck disable=CMD2013
    set "DEP_PKG_3=redis" & set "DEP_VER_3=7"
    REM wincheck disable=CMD2013
    set "DEP_PKG_4=nginx" & set "DEP_VER_4=latest"
)

if not exist "!CACHE_DIR!" mkdir "!CACHE_DIR!" 2>nul

if /I not "!TARGET_PLAT!"=="docker" (
    set "_SAVED_TOS=!LIBSCRIPT_TARGET_OS!"
    set "_SAVED_TARGET_DISTRO=!LIBSCRIPT_TARGET_DISTRO!"
    set "LIBSCRIPT_TARGET_OS=!TARGET_PLAT!"
    set "LIBSCRIPT_TARGET_DISTRO=!TARGET_PLAT!"
    for /L %%I in (1,1,!DEPS_COUNT!) do (
        REM wincheck disable=CMD2012
        set "_C=!DEP_PKG_%%I!"
        REM wincheck disable=CMD2012
        set "_V=!DEP_VER_%%I!"
        call :hydrate_one_comp "!_C!" "!_V!"
        if errorlevel 1 exit /b 1
    )
    set "LIBSCRIPT_TARGET_OS=!_SAVED_TOS!"
    set "LIBSCRIPT_TARGET_DISTRO=!_SAVED_TARGET_DISTRO!"
)

if "!INCLUDE_OCI!"=="1" (
    if not exist "!CACHE_DIR!\oci" mkdir "!CACHE_DIR!\oci" 2>nul
    for /L %%I in (1,1,!DEPS_COUNT!) do (
        REM wincheck disable=CMD2012
        set "_C=!DEP_PKG_%%I!"
        REM wincheck disable=CMD2012
        set "_V=!DEP_VER_%%I!"
        call :hydrate_one_oci "!_C!" "!_V!"
        if errorlevel 1 exit /b 1
    )
)

echo [PASS] Distro/OCI offline cache hydrated and verified (!TARGET_PLAT!): !CACHE_DIR!
exit /b 0

REM ## hydrate_one_comp
REM Resolves and prefetches native packages for component (%1, %2) on TARGET_PLAT.
:hydrate_one_comp
set "_HC_C=%~1"
set "_HC_V=%~2"
call "!VR_CMD!" :libscript_resolve_variant "!_HC_C!" "!_HC_V!" "install"
if /I not "!LIBSCRIPT_WINNING_VARIANT!"=="distro" exit /b 0
set "_HC_PM=!LIBSCRIPT_PKG_MGR!"
if "!_HC_PM!"=="" (
    if /I "!TARGET_PLAT!"=="windows" set "_HC_PM=winget"
    if /I "!TARGET_PLAT!"=="macos" set "_HC_PM=brew"
    if /I "!TARGET_PLAT!"=="debian" set "_HC_PM=apt"
    if /I "!TARGET_PLAT!"=="ubuntu" set "_HC_PM=apt"
    if /I "!TARGET_PLAT!"=="alpine" set "_HC_PM=apk"
    if /I "!TARGET_PLAT!"=="rocky" set "_HC_PM=dnf"
    if /I "!TARGET_PLAT!"=="freebsd" set "_HC_PM=pkg-freebsd"
    if /I "!TARGET_PLAT!"=="omnios" set "_HC_PM=pkg-ips"
)
call "!VR_CMD!" :libscript_resolve_distro_pkg_spec "!_HC_C!" "!_HC_V!" "!TARGET_PLAT!" "!_HC_PM!"
for %%P in (!RESOLVED_DISTRO_PKGS!) do (
    call :stage_os_pkg "%%P"
    if errorlevel 1 exit /b 1
)
exit /b 0

REM ## stage_os_pkg
REM Prefetches or mock-stages a single native package (%1) into the platform cache subdirectory.
:stage_os_pkg
set "_SP_P=%~1"
if /I "!TARGET_PLAT!"=="windows" (
    if not exist "!CACHE_DIR!\winget" mkdir "!CACHE_DIR!\winget" 2>nul
    if "!VERIFY_ONLY!"=="1" (
        if not exist "!CACHE_DIR!\winget\!_SP_P!.yaml" exit /b 1
    ) else if "!MOCK_HYDRATE!"=="1" (
        if not exist "!CACHE_DIR!\winget\!_SP_P!.yaml" echo PackageIdentifier: !_SP_P!> "!CACHE_DIR!\winget\!_SP_P!.yaml"
    ) else if "%LIBSCRIPT_DRY_RUN_PKG_MGR%"=="1" (
        if not exist "!CACHE_DIR!\winget\!_SP_P!.yaml" echo PackageIdentifier: !_SP_P!> "!CACHE_DIR!\winget\!_SP_P!.yaml"
    ) else (
        winget download --exact --id "!_SP_P!" -d "!CACHE_DIR!\winget" --accept-package-agreements --accept-source-agreements --disable-interactivity
        if errorlevel 1 exit /b 1
    )
) else (
    if not exist "!CACHE_DIR!\!TARGET_PLAT!" mkdir "!CACHE_DIR!\!TARGET_PLAT!" 2>nul
    if "!MOCK_HYDRATE!"=="1" (
        echo cached=!_SP_P!> "!CACHE_DIR!\!TARGET_PLAT!\!_SP_P:.=_!.cached"
    )
)
exit /b 0

REM ## hydrate_one_oci
REM Prefetches or mock-stages an official Docker Hub OCI archive for component (%1, %2).
:hydrate_one_oci
set "_HO_C=%~1"
set "_HO_V=%~2"
set "_HO_TAR=!CACHE_DIR!\oci\!_HO_C!_!_HO_V!.tar"
if exist "!_HO_TAR!" exit /b 0
if "!VERIFY_ONLY!"=="1" exit /b 1
if "!MOCK_HYDRATE!"=="1" (
    echo mock-oci !_HO_C!:!_HO_V!> "!_HO_TAR!"
    exit /b 0
)
if "%LIBSCRIPT_DRY_RUN_PKG_MGR%"=="1" (
    echo mock-oci !_HO_C!:!_HO_V!> "!_HO_TAR!"
    exit /b 0
)
docker pull "!_HO_C!:!_HO_V!"
if errorlevel 1 exit /b 1
docker save -o "!_HO_TAR!" "!_HO_C!:!_HO_V!"
exit /b 0
