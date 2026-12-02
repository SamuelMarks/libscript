@echo off
:: # deb.cmd
:: ## Overview
:: Format driver on Windows for `libscript.cmd package-as deb`, compiling native Debian `.deb` binary
:: component packages and `<app>-meta` orchestrator packages directly on disk via `synthesis\linux\build_deb.cmd`
:: (cross-OS C11 `ls-deb-pack` or remote Vagrant Linux), while preserving `--emit-script`.
:: ## Usage
:: call synthesis\formats\deb.cmd [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]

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

set "_HAS_EMIT=0"
for %%A in (%*) do if /i "%%~A"=="--emit-script" set "_HAS_EMIT=1"

if "!_HAS_EMIT!"=="0" (
    set "_F1=%~1"
    if /i "!_F1!"=="openedx" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_deb.cmd" %*
        exit /b !ERRORLEVEL!
    )
    if /i "!_F1:~-5!"==".json" if exist "!_F1!" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_deb.cmd" %*
        exit /b !ERRORLEVEL!
    )
    if exist "!_F1!\packaging.json" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_deb.cmd" %*
        exit /b !ERRORLEVEL!
    )
)

set "pkg_type=deb"
call "!SCRIPT_DIR!\_common_installer_args.cmd" %*
if errorlevel 1 exit /b 1

set "DEPS_COUNT=0"
goto :scan_pos

:: ## show_help
:: Displays command-line usage for the Debian .deb format generator.
:show_help
echo Usage: deb.cmd [STACK_OR_JSON] [--online ^| --offline ^| --online-remote-repo --repo-base-url URL] [--out FILE.deb] [--out-dir DIR] [--with-repo] [COMPONENT VERSION ...]
exit /b 0

:: ## scan_pos
:: Extracts non-flag positional component/version pairs from CLI arguments.
:scan_pos
if "%~1"=="" goto :after_scan
set "_A=%~1"
if "!_A:~0,2!"=="--" (
    if /i "!_A!"=="--offline" ( shift & goto :scan_pos )
    if /i "!_A!"=="--online" ( shift & goto :scan_pos )
    if /i "!_A!"=="--online-remote-repo" ( shift & goto :scan_pos )
    if /i "!_A!"=="--online-remote-pkgs" ( shift & goto :scan_pos )
    if /i "!_A!"=="--with-repo" ( shift & goto :scan_pos )
    if /i "!_A!"=="--emit-script" ( shift & goto :scan_pos )
    if /i "!_A!"=="--multi-package" ( shift & goto :scan_pos )
    if /i "!_A!"=="--monolithic" ( shift & goto :scan_pos )
    if /i "!_A!"=="--use-remote-linux" ( shift & goto :scan_pos )
    if /i "!_A!"=="--force-cross" ( shift & goto :scan_pos )
    if /i "!_A!"=="--fast-smoke" ( shift & goto :scan_pos )
    if /i "!_A!"=="--user-mode" ( shift & goto :scan_pos )
    if /i "!_A!"=="--elevated-mode" ( shift & goto :scan_pos )
    if not "!_A:=!"=="!_A!" ( shift & goto :scan_pos )
    shift & shift
    goto :scan_pos
)
set /a DEPS_COUNT+=1
set "DEP_PKG_!DEPS_COUNT!=%~1"
set "_N=%~2"
if "!_N!"=="" (
    set "DEP_VER_!DEPS_COUNT!=latest"
    shift
    goto :scan_pos
)
if "!_N:~0,2!"=="--" (
    set "DEP_VER_!DEPS_COUNT!=latest"
    shift
    goto :scan_pos
)
set "DEP_VER_!DEPS_COUNT!=%~2"
shift & shift
goto :scan_pos

:: ## after_scan
:: Branches between legacy script emission and direct binary compilation.
:after_scan
if "!DEPS_COUNT!"=="0" (
    set "DEPS_COUNT=1"
    set "DEP_PKG_1=sqlite"
    set "DEP_VER_1=latest"
)
call :sanitize_slug "!APP_NAME!"
set "SAFE_APP=!SLUG_OUT!"

if "!EMIT_SCRIPT!"=="1" goto :emit_legacy
goto :build_adhoc

:: ## emit_legacy
:: Emits legacy dpkg-deb shell script to stdout when --emit-script is specified.
:emit_legacy
echo #^^!/bin/sh
echo set -eu
echo OUT_DIR="!OUT_DIR!"
echo mkdir -p "$OUT_DIR"
for /L %%I in (1,1,!DEPS_COUNT!) do (
    echo dpkg-deb --root-owner-group --build "$BUILD_DIR" "$OUT_DIR/!SAFE_APP!-!DEP_PKG_%%I!_!APP_VERSION!_all.deb"
)
echo dpkg-deb --root-owner-group --build "$BUILD_DIR" "$OUT_DIR/!SAFE_APP!-meta_!APP_VERSION!_all.deb"
exit /b 0

:: ## build_adhoc
:: Synthesizes a temporary packaging.json and invokes synthesis\linux\build_deb.cmd.
:build_adhoc
set "ADHOC_DIR=%TEMP%\ls_adhoc_deb_%RANDOM%"
if not exist "!ADHOC_DIR!" mkdir "!ADHOC_DIR!" 2>nul

set "_TOPO=suite_orchestrator"
if "!MULTI_PACKAGE!"=="0" set "_TOPO=monolithic"
if "!APP_URL!"=="" set "APP_URL=https://github.com/SamuelMarks/libscript"

(
    echo {
    echo   "app_id": "!SAFE_APP!",
    echo   "app_title": "!APP_NAME!",
    echo   "version": "!APP_VERSION!",
    echo   "manufacturer": "!APP_PUBLISHER!",
    echo   "website": "!APP_URL!",
    echo   "linux_package_topology": "!_TOPO!",
    echo   "install_dir_default": "/opt/libscript/!SAFE_APP!",
    echo   "features": [
    for /L %%I in (1,1,!DEPS_COUNT!) do (
        set "_C=!DEP_PKG_%%I!"
        set "_V=!DEP_VER_%%I!"
        set "_COMMA=,"
        if "%%I"=="!DEPS_COUNT!" set "_COMMA="
        echo     {"id":"feat_!_C!","title":"Install !_C! ^(!_V!^)","default_enabled":true}!_COMMA!
    )
    echo   ],
    echo   "chained_packages": [
    for /L %%I in (1,1,!DEPS_COUNT!) do (
        set "_C=!DEP_PKG_%%I!"
        set "_V=!DEP_VER_%%I!"
        set "_COMMA=,"
        if "%%I"=="!DEPS_COUNT!" set "_COMMA="
        echo     {"id":"!_C!","component":"!_C!","version":"!_V!","title":"!_C! ^(!_V!^)"}!_COMMA!
    )
    echo   ]
    echo }
) > "!ADHOC_DIR!\packaging.json"

set "_OUT_ARGS="
for %%F in ("!OUT_FILE!") do set "_BASE_OUT=%%~nxF"
if not "!OUT_DIR!"=="" if /i "!_BASE_OUT!"=="LibScriptInstaller" (
    set "_OUT_ARGS=--out-dir "!OUT_DIR!""
)
if "!_OUT_ARGS!"=="" (
    set "FINAL_DEB=!OUT_FILE!"
    if /i not "!FINAL_DEB:~-4!"==".deb" set "FINAL_DEB=!FINAL_DEB!.deb"
    set "_OUT_ARGS=--out "!FINAL_DEB!""
)

set "_MODE_FLAGS=--online"
if "!OFFLINE!"=="1" set "_MODE_FLAGS=--offline"
if "!ONLINE_REMOTE_REPO!"=="1" set "_MODE_FLAGS=--online-remote-repo --repo-base-url "!REPO_BASE_URL!""
if "!MULTI_PACKAGE!"=="1" ( set "_MODE_FLAGS=!_MODE_FLAGS! --multi-package" ) else ( set "_MODE_FLAGS=!_MODE_FLAGS! --monolithic" )
if "!WITH_REPO!"=="1" set "_MODE_FLAGS=!_MODE_FLAGS! --with-repo"
if "!FORCE_CROSS!"=="1" set "_MODE_FLAGS=!_MODE_FLAGS! --force-cross"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_deb.cmd" "!ADHOC_DIR!\packaging.json" !_OUT_ARGS! !_MODE_FLAGS!
set "_RC=!ERRORLEVEL!"
rmdir /s /q "!ADHOC_DIR!" >nul 2>&1
exit /b !_RC!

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
set "_SLUG=!_SLUG:--=-!"
if "!_SLUG!"=="" set "_SLUG=libscript-deployment"
set "SLUG_OUT=!_SLUG!"
exit /b 0
