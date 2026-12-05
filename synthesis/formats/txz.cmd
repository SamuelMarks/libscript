@echo off
:: # txz.cmd
::
:: ## Overview
:: Format driver on Windows for `libscript.cmd package-as txz`, synthesizing FreeBSD `pkg(8)` `.txz`/`.pkg`
:: archives, `+MANIFEST` metadata with `--variant=distro` / `--variant=distro-backing` FreeBSD `deps`, and optional `ocijail` / `Jailfile` / `Bastillefile` specifications.
::
:: ## Usage
:: call synthesis\formats\txz.cmd [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]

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
if /I "%~1"=="--help" goto :show_help
if /I "%~1"=="-h" goto :show_help
if /I "%~1"=="/?" goto :show_help
if /I "%~1"=="-?" goto :show_help

set "pkg_type=txz"
call "!SCRIPT_DIR!\_common_installer_args.cmd" %*
if errorlevel 1 exit /b 1

set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"
set "DEPS_COUNT=0"
set "STACK_JSON="
goto :parse_pos

:: ## show_help
:: Displays command-line usage for this FreeBSD packaging format generator.
:show_help
echo Usage: txz.cmd [STACK_OR_JSON] [--variant ^<libscript^|distro^|distro-backing^>] [--out FILE.txz] [--out-dir DIR] [--jailfile] [PKG VERSION ...]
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
    if /I "!_TOK1:~-5!"==".json" if exist "!_TOK1!" (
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
:: Resolves stack JSON dependencies and synthesizes FreeBSD +MANIFEST, .txz, and optional Jailfile.
:after_pos
if not "!STACK_JSON!"=="" (
    set "LIBSCRIPT_MANIFEST_JSON=!STACK_JSON!"
    where jq >nul 2>&1
    if not errorlevel 1 (
        for /f "usebackq delims=" %%N in (`jq -r ".app_id // .name // empty" "!STACK_JSON!" 2^>nul`) do (
            if /I "!APP_NAME!"=="LibScript Deployment" set "APP_NAME=%%N"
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
set "PKG_VER="
if defined APP_VERSION set "PKG_VER=!APP_VERSION:v=!"
if "!PKG_VER!"=="" set "PKG_VER=1.0.0"
set "WWW_URL=!APP_URL!"
if "!WWW_URL!"=="" set "WWW_URL=https://github.com/SamuelMarks/libscript"

for %%F in ("!OUT_FILE!") do set "_BASE_OUT=%%~nxF"
set "_USE_DIR_DEFAULT=0"
if not "!OUT_DIR!"=="" if /I "!_BASE_OUT!"=="LibScriptInstaller" set "_USE_DIR_DEFAULT=1"
if "!_USE_DIR_DEFAULT!"=="1" (
    set "FINAL_TXZ=!OUT_DIR!\!APP_SLUG!-meta-!PKG_VER!.txz"
    set "TARGET_OUT_DIR=!OUT_DIR!"
) else (
    set "FINAL_TXZ=!OUT_FILE!"
    set "_HAS_EXT=0"
    if /I "!FINAL_TXZ:~-4!"==".txz" set "_HAS_EXT=1"
    if /I "!FINAL_TXZ:~-4!"==".pkg" set "_HAS_EXT=1"
    if "!_HAS_EXT!"=="0" set "FINAL_TXZ=!FINAL_TXZ!.txz"
    if not "!OUT_DIR!"=="" (
        set "TARGET_OUT_DIR=!OUT_DIR!"
    ) else (
        for %%D in ("!FINAL_TXZ!") do set "TARGET_OUT_DIR=%%~dpD"
        if "!TARGET_OUT_DIR:~-1!"=="\" set "TARGET_OUT_DIR=!TARGET_OUT_DIR:~0,-1!"
    )
)
if not exist "!TARGET_OUT_DIR!" mkdir "!TARGET_OUT_DIR!" 2>nul

set "WORK_DIR=%TEMP%\ls_txz_%RANDOM%"
if not exist "!WORK_DIR!\stage\var\db\libscript" mkdir "!WORK_DIR!\stage\var\db\libscript" 2>nul

set "_SAVED_TOS=!LIBSCRIPT_TARGET_OS!"
set "_SAVED_TARGET_DISTRO=!LIBSCRIPT_TARGET_DISTRO!"
set "LIBSCRIPT_TARGET_OS=freebsd"
set "LIBSCRIPT_TARGET_DISTRO=freebsd"
set "_TXZ_PM=!LIBSCRIPT_PKG_MGR!"
if "!_TXZ_PM!"=="" set "_TXZ_PM=pkg-freebsd"
if /I "!_TXZ_PM!"=="pkg" set "_TXZ_PM=pkg-freebsd"

set "DEPS_JSON={}"
set "DISTRO_PKGS_FLAT="
set "HAS_DISTRO_PG=0"

for /L %%I in (1,1,!DEPS_COUNT!) do (
    set "_C=!DEP_PKG_%%I!"
    set "_V=!DEP_VER_%%I!"
    call :process_txz_dep "!_C!" "!_V!"
)

set "LIBSCRIPT_TARGET_OS=!_SAVED_TOS!"
set "LIBSCRIPT_TARGET_DISTRO=!_SAVED_TARGET_DISTRO!"

set "MANIFEST_TMP=!WORK_DIR!\+MANIFEST"
where jq >nul 2>&1
if not errorlevel 1 (
    jq -n --arg name "!APP_SLUG!-meta" --arg version "!PKG_VER!" --arg origin "misc/!APP_SLUG!-meta" --arg comment "!APP_NAME! deployment metapackage" --arg desc "!APP_NAME! FreeBSD pkg(8) deployment metapackage" --arg maintainer "!APP_PUBLISHER!" --arg www "!WWW_URL!" --argjson deps "!DEPS_JSON!" "{name:$name,version:$version,origin:$origin,comment:$comment,desc:$desc,maintainer:$maintainer,www:$www,prefix:\"/usr/local\",deps:$deps}" > "!MANIFEST_TMP!"
) else (
    (
        echo name: "!APP_SLUG!-meta"
        echo version: "!PKG_VER!"
        echo origin: "misc/!APP_SLUG!-meta"
        echo prefix: "/usr/local"
    ) > "!MANIFEST_TMP!"
)

if "!EMIT_SCRIPT!"=="1" (
    echo #^^!/bin/sh
    echo set -eu
    type "!MANIFEST_TMP!"
    rmdir /s /q "!WORK_DIR!" >nul 2>&1
    exit /b 0
)

copy /y "!MANIFEST_TMP!" "!WORK_DIR!\stage\+MANIFEST" >nul
copy /y "!MANIFEST_TMP!" "!WORK_DIR!\stage\+COMPACT_MANIFEST" >nul
copy /y "!MANIFEST_TMP!" "!WORK_DIR!\manifest_out.tmp" >nul
call :write_if_changed "!WORK_DIR!\manifest_out.tmp" "!TARGET_OUT_DIR!\+MANIFEST"
copy /y "!MANIFEST_TMP!" "!WORK_DIR!\meta_manifest_out.tmp" >nul
call :write_if_changed "!WORK_DIR!\meta_manifest_out.tmp" "!TARGET_OUT_DIR!\!APP_SLUG!-meta.+MANIFEST"

if "!EMIT_JAILFILE!"=="1" (
    set "_JF_DEST=!JAILFILE_OUT!"
    if "!_JF_DEST!"=="" (
        if /I "!JAIL_FORMAT!"=="bastille" (
            set "_JF_DEST=!TARGET_OUT_DIR!\Bastillefile"
        ) else if /I "!JAIL_FORMAT!"=="jailfile" (
            set "_JF_DEST=!TARGET_OUT_DIR!\Jailfile"
        ) else (
            set "_JF_DEST=!TARGET_OUT_DIR!\Containerfile.freebsd"
        )
    )
    (
        echo # Generated by LibScript ^(FreeBSD official pkg reuse^)
        echo FROM ghcr.io/freebsd/freebsd-runtime:14.2
        if defined DISTRO_PKGS_FLAT echo RUN env ASSUME_ALWAYS_YES=yes pkg update -f ^&^& pkg install -y !DISTRO_PKGS_FLAT! ^&^& pkg clean -ay
    ) > "!WORK_DIR!\jailfile.tmp"
    call :write_if_changed "!WORK_DIR!\jailfile.tmp" "!_JF_DEST!"
)

where tar >nul 2>&1
if not errorlevel 1 (
    pushd "!WORK_DIR!\stage"
    tar -cf "!WORK_DIR!\out.txz" +COMPACT_MANIFEST +MANIFEST
    popd
) else (
    copy /y "!TARGET_OUT_DIR!\+MANIFEST" "!WORK_DIR!\out.txz" >nul
)
call :write_if_changed "!WORK_DIR!\out.txz" "!FINAL_TXZ!"

rmdir /s /q "!WORK_DIR!" >nul 2>&1
echo [OK]       FreeBSD pkg archive ready: !FINAL_TXZ!
exit /b 0

:: ## process_txz_dep
:: Resolves variant for component (%1, %2) and records official FreeBSD deps or isolated LibScript subpackage.
:process_txz_dep
set "_TD_COMP=%~1"
set "_TD_VER=%~2"
if "!_TD_VER!"=="" set "_TD_VER=latest"
call "!VR_CMD!" :libscript_resolve_variant "!_TD_COMP!" "!_TD_VER!" "package"
if /I "!LIBSCRIPT_WINNING_VARIANT!"=="distro" (
    call "!VR_CMD!" :libscript_resolve_distro_pkg_spec "!_TD_COMP!" "!_TD_VER!" "freebsd" "!_TXZ_PM!"
    if "!RESOLVED_DISTRO_PKGS!"=="" set "RESOLVED_DISTRO_PKGS=!_TD_COMP!"
    for %%P in (!RESOLVED_DISTRO_PKGS!) do (
        call :freebsd_origin "%%P"
        if defined DISTRO_PKGS_FLAT (
            set "DISTRO_PKGS_FLAT=!DISTRO_PKGS_FLAT! %%P"
        ) else (
            set "DISTRO_PKGS_FLAT=%%P"
        )
        where jq >nul 2>&1
        if not errorlevel 1 (
            for /f "usebackq delims=" %%J in (`echo !DEPS_JSON! ^| jq -c --arg k "%%P" --arg o "!FBSD_ORIGIN!" ". + {($k): {origin: $o}}"`) do set "DEPS_JSON=%%J"
        )
    )
    exit /b 0
)
call :sanitize_slug "!_TD_COMP!"
set "_COMP_PKG=!APP_SLUG!-!SLUG_OUT!"
set "_COMP_VER=!_TD_VER:v=!"
if /I "!_TD_VER!"=="latest" set "_COMP_VER=!PKG_VER!"
set "_COMP_STAGE=!WORK_DIR!\comp_!SLUG_OUT!"
if not exist "!_COMP_STAGE!" mkdir "!_COMP_STAGE!" 2>nul
(
    echo {"name":"!_COMP_PKG!","version":"!_COMP_VER!","origin":"misc/!_COMP_PKG!","prefix":"/opt/libscript"}
) > "!_COMP_STAGE!\+MANIFEST"
copy /y "!_COMP_STAGE!\+MANIFEST" "!_COMP_STAGE!\+COMPACT_MANIFEST" >nul
where tar >nul 2>&1
if not errorlevel 1 (
    pushd "!_COMP_STAGE!"
    tar -cf "!WORK_DIR!\!_COMP_PKG!.txz" +COMPACT_MANIFEST +MANIFEST
    popd
) else (
    copy /y "!_COMP_STAGE!\+MANIFEST" "!WORK_DIR!\!_COMP_PKG!.txz" >nul
)
call :write_if_changed "!WORK_DIR!\!_COMP_PKG!.txz" "!TARGET_OUT_DIR!\!_COMP_PKG!-!_COMP_VER!.txz"
where jq >nul 2>&1
if not errorlevel 1 (
    for /f "usebackq delims=" %%J in (`echo !DEPS_JSON! ^| jq -c --arg k "!_COMP_PKG!" --arg o "misc/!_COMP_PKG!" --arg v "!_COMP_VER!" ". + {($k): {origin: $o, version: $v}}"`) do set "DEPS_JSON=%%J"
)
exit /b 0

:: ## freebsd_origin
:: Maps a FreeBSD package name (%1) to its ports origin in FBSD_ORIGIN.
:freebsd_origin
set "_FO_P=%~1"
set "FBSD_ORIGIN=misc/!_FO_P!"
if /I "!_FO_P:~0,4!"=="node" set "FBSD_ORIGIN=www/!_FO_P!"
if /I "!_FO_P:~0,3!"=="npm" set "FBSD_ORIGIN=www/!_FO_P!"
if /I "!_FO_P!"=="nginx" set "FBSD_ORIGIN=www/nginx"
if /I "!_FO_P!"=="caddy" set "FBSD_ORIGIN=www/caddy"
if /I "!_FO_P!"=="apache24" set "FBSD_ORIGIN=www/apache24"
if /I "!_FO_P:~0,10!"=="postgresql" set "FBSD_ORIGIN=databases/!_FO_P!"
if /I "!_FO_P:~0,5!"=="mysql" set "FBSD_ORIGIN=databases/!_FO_P!"
if /I "!_FO_P:~0,7!"=="mariadb" set "FBSD_ORIGIN=databases/!_FO_P!"
if /I "!_FO_P!"=="redis" set "FBSD_ORIGIN=databases/redis"
if /I "!_FO_P!"=="valkey" set "FBSD_ORIGIN=databases/valkey"
if /I "!_FO_P!"=="memcached" set "FBSD_ORIGIN=databases/memcached"
if /I "!_FO_P:~0,6!"=="python" set "FBSD_ORIGIN=lang/!_FO_P!"
if /I "!_FO_P:~0,2!"=="go" set "FBSD_ORIGIN=lang/!_FO_P!"
if /I "!_FO_P!"=="rust" set "FBSD_ORIGIN=lang/rust"
if /I "!_FO_P!"=="meilisearch" set "FBSD_ORIGIN=textproc/meilisearch"
if /I "!_FO_P!"=="rabbitmq" set "FBSD_ORIGIN=net/rabbitmq"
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
:: Converts an arbitrary identifier into a lowercase package-safe slug in SLUG_OUT.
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
