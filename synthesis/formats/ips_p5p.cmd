@echo off
:: # ips_p5p.cmd
::
:: ## Overview
:: Format driver on Windows for `libscript.cmd package-as p5p` (alias `ips`), synthesizing OmniOS/illumos
:: IPS `.p5p` archives and `.p5m` manifests with `--variant=distro` / `--variant=distro-backing` native `ooce/*` dependencies.
::
:: ## Usage
:: call synthesis\formats\ips_p5p.cmd [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]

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
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help
if /i "%~1"=="/?" goto :show_help
if /i "%~1"=="-?" goto :show_help

set "pkg_type=p5p"
call "!SCRIPT_DIR!\_common_installer_args.cmd" %*
if errorlevel 1 exit /b 1

set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"
set "DEPS_COUNT=0"
set "STACK_JSON="
goto :parse_pos

:: ## show_help
:: Displays CLI usage help for the OmniOS IPS .p5p format driver.
:show_help
echo Usage: ips_p5p.cmd [STACK_OR_JSON] [--variant ^<libscript^|distro^|distro-backing^>] [--out FILE.p5p] [--out-dir DIR] [COMPONENT VERSION ...]
exit /b 0

:: ## parse_pos
:: Parses positional stack JSON or component/version pairs from pos_args.
:parse_pos
if defined INSTALLER_PROFILE if exist "!INSTALLER_PROFILE!" set "STACK_JSON=!INSTALLER_PROFILE!"
set "_REM_POS=!pos_args!"
call :consume_pos !_REM_POS!
goto :after_pos

:: ## consume_pos
:: Iterates through remaining positional tokens to populate DEPS_COUNT and DEP_PKG_*/DEP_VER_*.
:consume_pos
if "%~1"=="" exit /b 0
set "_TOK1=%~1"
if "!STACK_JSON!"=="" (
    if /i "!_TOK1:~-5!"==".json" if exist "!_TOK1!" (
        set "STACK_JSON=!_TOK1!"
        shift
        goto :consume_pos
    )
    if exist "!_TOK1!\packaging.json" (
        set "STACK_JSON=!_TOK1!\packaging.json"
        shift
        goto :consume_pos
    )
    if exist "!_TOK1!\libscript.json" (
        set "STACK_JSON=!_TOK1!\libscript.json"
        shift
        goto :consume_pos
    )
)
set /a DEPS_COUNT+=1
set "DEP_PKG_!DEPS_COUNT!=%~1"
set "_TOK2=%~2"
if "!_TOK2!"=="" (
    set "DEP_VER_!DEPS_COUNT!=latest"
    shift
    goto :consume_pos
)
set "DEP_VER_!DEPS_COUNT!=%~2"
shift
shift
goto :consume_pos

:: ## after_pos
:: Resolves stack JSON dependencies when provided and builds IPS .p5m/.p5p artifacts.
:after_pos
if not "!STACK_JSON!"=="" (
    set "LIBSCRIPT_MANIFEST_JSON=!STACK_JSON!"
    where jq >nul 2>&1
    if not errorlevel 1 (
        for /f "usebackq delims=" %%N in (`jq -r ".app_id // .name // empty" "!STACK_JSON!" 2^>nul`) do (
            if /i "!APP_NAME!"=="LibScript Deployment" set "APP_NAME=%%N"
        )
        for /f "usebackq delims=" %%V in (`jq -r ".version // empty" "!STACK_JSON!" 2^>nul`) do (
            if "!APP_VERSION!"=="1.0.0.0" set "APP_VERSION=%%V"
        )
        if "!DEPS_COUNT!"=="0" (
            for /f "usebackq tokens=1,2 delims=:" %%A in (`jq -r "if (.chained_packages ^| type)==\"array\" then .chained_packages[] ^| \"\(.component // .id):\(.version // \"latest\")\" elif (.deps ^| type)==\"object\" then .deps ^| to_entries[] ^| \"\(.key):\(if (.value ^| type)==\"object\" then (.value.version // \"latest\") else (.value ^| tostring) end)\" elif (.dependencies ^| type)==\"object\" then .dependencies ^| to_entries[] ^| \"\(.key):\(if (.value ^| type)==\"object\" then (.value.version // \"latest\") else (.value ^| tostring) end)\" else empty end" "!STACK_JSON!" 2^>nul`) do (
                set /a DEPS_COUNT+=1
                set "DEP_PKG_!DEPS_COUNT!=%%A"
                set "DEP_VER_!DEPS_COUNT!=%%B"
            )
        )
    )
)
if "!DEPS_COUNT!"=="0" (
    set "DEPS_COUNT=1"
    set "DEP_PKG_1=sqlite"
    set "DEP_VER_1=latest"
)

call :sanitize_slug "!APP_NAME!"
set "APP_SLUG=!SLUG_OUT!"
set "IPS_VER="
if defined APP_VERSION set "IPS_VER=!APP_VERSION:v=!"
if "!IPS_VER!"=="" set "IPS_VER=1.0.0"

for %%F in ("!OUT_FILE!") do set "_BASE_OUT=%%~nxF"
set "_USE_DIR_DEFAULT=0"
if not "!OUT_DIR!"=="" if /i "!_BASE_OUT!"=="LibScriptInstaller" set "_USE_DIR_DEFAULT=1"
if "!_USE_DIR_DEFAULT!"=="1" (
    set "FINAL_P5P=!OUT_DIR!\!APP_SLUG!_!IPS_VER!.p5p"
    set "TARGET_OUT_DIR=!OUT_DIR!"
) else (
    set "FINAL_P5P=!OUT_FILE!"
    if /i not "!FINAL_P5P:~-4!"==".p5p" set "FINAL_P5P=!FINAL_P5P!.p5p"
    if not "!OUT_DIR!"=="" (
        set "TARGET_OUT_DIR=!OUT_DIR!"
    ) else (
        for %%D in ("!FINAL_P5P!") do set "TARGET_OUT_DIR=%%~dpD"
        if "!TARGET_OUT_DIR:~-1!"=="\" set "TARGET_OUT_DIR=!TARGET_OUT_DIR:~0,-1!"
    )
)
if not exist "!TARGET_OUT_DIR!" mkdir "!TARGET_OUT_DIR!" 2>nul

set "WORK_DIR=%TEMP%\ls_p5p_%RANDOM%"
if not exist "!WORK_DIR!\archive\publisher\libscript\pkg" mkdir "!WORK_DIR!\archive\publisher\libscript\pkg" 2>nul

set "_SAVED_TOS=!LIBSCRIPT_TARGET_OS!"
set "_SAVED_TARGET_DISTRO=!LIBSCRIPT_TARGET_DISTRO!"
set "LIBSCRIPT_TARGET_OS=omnios"
set "LIBSCRIPT_TARGET_DISTRO=omnios"
set "_P5P_PM=!LIBSCRIPT_PKG_MGR!"
if "!_P5P_PM!"=="" set "_P5P_PM=pkg-ips"
if /i "!_P5P_PM!"=="pkg" set "_P5P_PM=pkg-ips"
if /i "!_P5P_PM!"=="ips" set "_P5P_PM=pkg-ips"

set "META_TMP=!WORK_DIR!\!APP_SLUG!-meta.p5m"
(
    echo set name=pkg.fmri value=pkg://libscript/!APP_SLUG!-meta@!IPS_VER!
    echo set name=pkg.summary value="!APP_NAME! deployment metapackage"
    echo set name=pkg.description value="!APP_NAME! OmniOS IPS metapackage"
    echo set name=info.classification value="org.opensolaris.category.2008:System/Administration and Configuration"
    echo set name=variant.arch value=i386 value=sparc
    if "%LIBSCRIPT_OMNIOS_EXTRA_PUBLISHER%"=="0" (
        echo set name=org.libscript.extra_publisher value="disabled"
    ) else (
        echo set name=org.libscript.extra_publisher value="extra.omnios"
    )
) > "!META_TMP!"

for /L %%I in (1,1,!DEPS_COUNT!) do (
    set "_C=!DEP_PKG_%%I!"
    set "_V=!DEP_VER_%%I!"
    call :process_p5p_dep "!_C!" "!_V!"
)

set "LIBSCRIPT_TARGET_OS=!_SAVED_TOS!"
set "LIBSCRIPT_TARGET_DISTRO=!_SAVED_TARGET_DISTRO!"

call :write_if_changed "!META_TMP!" "!TARGET_OUT_DIR!\!APP_SLUG!-meta.p5m"

if "!EMIT_SCRIPT!"=="1" (
    echo #^^!/bin/sh
    echo set -eu
    echo pkgrepo create "$TMP_REPO"
    echo pkgsend -s "file://${TMP_REPO}" publish "!TARGET_OUT_DIR!\!APP_SLUG!-meta.p5m"
    echo pkgrecv -s "file://${TMP_REPO}" -a -d "!FINAL_P5P!" "*"
    rmdir /s /q "!WORK_DIR!" >nul 2>&1
    exit /b 0
)

if not exist "!WORK_DIR!\archive\publisher\libscript\pkg\!APP_SLUG!-meta" mkdir "!WORK_DIR!\archive\publisher\libscript\pkg\!APP_SLUG!-meta" 2>nul
copy /y "!TARGET_OUT_DIR!\!APP_SLUG!-meta.p5m" "!WORK_DIR!\archive\publisher\libscript\pkg\!APP_SLUG!-meta\!IPS_VER!%%2C5.11-0" >nul
(
    echo [info]
    echo version = 1
) > "!WORK_DIR!\archive\pkg5.image"

where tar >nul 2>&1
if not errorlevel 1 (
    pushd "!WORK_DIR!\archive"
    tar -cf "!WORK_DIR!\out.p5p" pkg5.image publisher
    popd
) else (
    copy /y "!TARGET_OUT_DIR!\!APP_SLUG!-meta.p5m" "!WORK_DIR!\out.p5p" >nul
)
call :write_if_changed "!WORK_DIR!\out.p5p" "!FINAL_P5P!"

rmdir /s /q "!WORK_DIR!" >nul 2>&1
echo [OK]       IPS .p5p archive ready: !FINAL_P5P!
exit /b 0

:: ## process_p5p_dep
:: Resolves variant for component (%1, %2) and appends distro or libscript FMRI dependencies.
:process_p5p_dep
set "_PD_COMP=%~1"
set "_PD_VER=%~2"
if "!_PD_VER!"=="" set "_PD_VER=latest"
call "!VR_CMD!" :libscript_resolve_variant "!_PD_COMP!" "!_PD_VER!" "package"
if /i "!LIBSCRIPT_WINNING_VARIANT!"=="distro" (
    call "!VR_CMD!" :libscript_resolve_distro_pkg_spec "!_PD_COMP!" "!_PD_VER!" "omnios" "!_P5P_PM!"
    if "!RESOLVED_DISTRO_PKGS!"=="" set "RESOLVED_DISTRO_PKGS=ooce/!_PD_COMP!"
    for %%P in (!RESOLVED_DISTRO_PKGS!) do (
        set "_FMRI=%%P"
        findstr /C:"fmri=pkg:/!_FMRI!" "!META_TMP!" >nul 2>&1
        if errorlevel 1 (
            echo depend type=require fmri=pkg:/!_FMRI!>> "!META_TMP!"
        )
    )
    exit /b 0
)
call :sanitize_slug "!_PD_COMP!"
set "_COMP_PKG=!APP_SLUG!-!SLUG_OUT!"
set "_COMP_VER=!_PD_VER:v=!"
if /i "!_PD_VER!"=="latest" set "_COMP_VER=!IPS_VER!"
set "_COMP_P5M=!WORK_DIR!\!_COMP_PKG!.p5m"
(
    echo set name=pkg.fmri value=pkg://libscript/!_COMP_PKG!@!_COMP_VER!
    echo set name=pkg.summary value="!APP_NAME! - !_PD_COMP! ^(LibScript variant^)"
    echo set name=variant.arch value=i386 value=sparc
    echo dir mode=0755 owner=root group=sys path=opt
    echo dir mode=0755 owner=root group=bin path=opt/libscript
    echo dir mode=0755 owner=root group=bin path=opt/libscript/!SLUG_OUT!
) > "!_COMP_P5M!"
if not exist "!WORK_DIR!\archive\publisher\libscript\pkg\!_COMP_PKG!" mkdir "!WORK_DIR!\archive\publisher\libscript\pkg\!_COMP_PKG!" 2>nul
copy /y "!_COMP_P5M!" "!WORK_DIR!\archive\publisher\libscript\pkg\!_COMP_PKG!\!_COMP_VER!%%2C5.11-0" >nul
call :write_if_changed "!_COMP_P5M!" "!TARGET_OUT_DIR!\!_COMP_PKG!.p5m"
echo depend type=require fmri=pkg://libscript/!_COMP_PKG!@!_COMP_VER!>> "!META_TMP!"
exit /b 0

:: ## write_if_changed
:: Copies source (%1) to destination (%2) only when destination is missing or differs.
:write_if_changed
set "_WIC_SRC=%~1"
set "_WIC_DST=%~2"
if exist "!_WIC_DST!" (
    fc /b "!_WIC_SRC!" "!_WIC_DST!" >nul 2>&1
    if not errorlevel 1 (
        del /f /q "!_WIC_SRC!" >nul 2>&1
        exit /b 0
    )
)
move /y "!_WIC_SRC!" "!_WIC_DST!" >nul
exit /b 0

:: ## sanitize_slug
:: Converts an identifier (%1) into a lowercase hyphenated package slug in SLUG_OUT.
:sanitize_slug
set "_SLUG=%~1"
set "_SLUG=!_SLUG:A=a!"
set "_SLUG=!_SLUG:B=b!"
set "_SLUG=!_SLUG:C=c!"
set "_SLUG=!_SLUG:D=d!"
set "_SLUG=!_SLUG:E=e!"
set "_SLUG=!_SLUG:F=f!"
set "_SLUG=!_SLUG:G=g!"
set "_SLUG=!_SLUG:H=h!"
set "_SLUG=!_SLUG:I=i!"
set "_SLUG=!_SLUG:J=j!"
set "_SLUG=!_SLUG:K=k!"
set "_SLUG=!_SLUG:L=l!"
set "_SLUG=!_SLUG:M=m!"
set "_SLUG=!_SLUG:N=n!"
set "_SLUG=!_SLUG:O=o!"
set "_SLUG=!_SLUG:P=p!"
set "_SLUG=!_SLUG:Q=q!"
set "_SLUG=!_SLUG:R=r!"
set "_SLUG=!_SLUG:S=s!"
set "_SLUG=!_SLUG:T=t!"
set "_SLUG=!_SLUG:U=u!"
set "_SLUG=!_SLUG:V=v!"
set "_SLUG=!_SLUG:W=w!"
set "_SLUG=!_SLUG:X=x!"
set "_SLUG=!_SLUG:Y=y!"
set "_SLUG=!_SLUG:Z=z!"
set "_SLUG=!_SLUG:_=-!"
set "_SLUG=!_SLUG:/=-!"
set "_SLUG=!_SLUG:\=-!"
set "_SLUG=!_SLUG: =-!"
if "!_SLUG!"=="" set "_SLUG=libscript-deployment"
set "SLUG_OUT=!_SLUG!"
exit /b 0
