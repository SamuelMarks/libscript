@echo off
REM # _common_installer_args.cmd
REM ## Overview
REM Shared argument parser and deterministic identifier generator for package installers (.msi, .pkg, .dmg, .deb, .rpm, .apk, .exe).
REM ## Usage
REM call synthesis\formats\_common_installer_args.cmd [OPTIONS] [ARGS...]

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
if "!pkg_type!"=="" set "pkg_type="
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="
if "!MACOS_INSTALLER_IDENTITY!"=="" set "MACOS_INSTALLER_IDENTITY="
if "!MACOS_APP_IDENTITY!"=="" set "MACOS_APP_IDENTITY="
if "!MACOS_NOTARIZE_PROFILE!"=="" set "MACOS_NOTARIZE_PROFILE="
if "!LINUX_GPG_KEY_ID!"=="" set "LINUX_GPG_KEY_ID="
if "!LINUX_APK_PRIVATE_KEY!"=="" set "LINUX_APK_PRIVATE_KEY="
if "!LINUX_APK_KEY_NAME!"=="" set "LINUX_APK_KEY_NAME="
if "!LIBSCRIPT_FORCE_CROSS_LINUX_PKG!"=="" set "LIBSCRIPT_FORCE_CROSS_LINUX_PKG="

set "install_scope=perMachine"
set "inno_priv=admin"
set "nsis_admin=admin"
set "APP_NAME=LibScript Deployment"
set "APP_VERSION=1.0.0.0"
set "APP_PUBLISHER=LibScript"
set "APP_URL="
set "UPGRADE_CODE=PUT-GUID-HERE"
set "OUT_FILE=LibScriptInstaller"
set "OUT_DIR="
set "_DEFAULT_OUT_SET=0"
if defined pkg_type (
    if /i "%pkg_type%"=="msi" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\msi\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="exe" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\exe\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="inno" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\exe\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="innosetup" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\exe\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="nsis" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\exe\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="pkg" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\pkg\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="dmg" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\dmg\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="deb" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\deb\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="rpm" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\rpm\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="apk" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\apk\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="txz" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\txz\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="p5p" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\p5p\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
    if /i "%pkg_type%"=="ips" ( set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\p5p\LibScriptInstaller" & set "_DEFAULT_OUT_SET=1" )
)
set "ICON_PATH="
set "IMAGE_PATH="
set "LOGO_PATH="
set "BANNER_TOP_PATH="
set "BANNER_SIDE_PATH="
set "LICENSE_PATH="
set "LICENSE_TYPE=text"
set "REQUIRE_AGREE=1"
set "AGREEMENT_TEXT="
set "WELCOME_TITLE="
set "WELCOME_TEXT=Welcome to the LibScript Deployment Installer"
set "FINISH_TITLE="
set "FINISH_TEXT="
set "OFFLINE=0"
if "%LIBSCRIPT_OFFLINE%"=="1" set "OFFLINE=1"
if "!OFFLINE!"=="1" (
    set "VARIANT=offline"
) else (
    set "VARIANT=online"
)
set "ONLINE_REMOTE_PKGS=0"
set "PKG_BASE_URL="
set "ONLINE_REMOTE_REPO=0"
set "REPO_BASE_URL="
set "CACHE_DIR="
set "INSTALLER_PROFILE="
set "INSTALLER_FORMAT=%pkg_type%"
set "TARGET_ARCH=x64"
if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "TARGET_ARCH=arm64"
set "BUNDLE_ID="
set "DMG_BACKGROUND="
set "DMG_LAYOUT=pkg-suite"
set "SIGN_IDENTITY=%MACOS_INSTALLER_IDENTITY%"
set "APP_SIGN_IDENTITY=%MACOS_APP_IDENTITY%"
set "NOTARIZE_PROFILE=%MACOS_NOTARIZE_PROFILE%"
set "USE_REMOTE_MACOS=0"
set "GPG_KEY=%LINUX_GPG_KEY_ID%"
set "APK_KEY=%LINUX_APK_PRIVATE_KEY%"
set "APK_KEY_NAME=%LINUX_APK_KEY_NAME%"
if "!APK_KEY_NAME!"=="" set "APK_KEY_NAME=libscript-alpine.rsa.pub"
set "WITH_REPO=0"
set "EMIT_SCRIPT=0"
set "MULTI_PACKAGE=1"
set "APP_PAYLOAD_DIR="
set "USE_REMOTE_LINUX=0"
set "FORCE_CROSS=0"
if "%LIBSCRIPT_FORCE_CROSS_LINUX_PKG%"=="1" set "FORCE_CROSS=1"
set "PURGE_ON_UNINSTALL=0"
set "EMIT_JAILFILE=0"
set "JAILFILE_OUT="
set "JAIL_FORMAT=ocijail"
set "_OUT_EXPLICIT=0"
set "pos_args="
call :args_loop %*
if errorlevel 1 exit /b 1
goto :args_done

REM ## args_loop
REM Iterates through command-line arguments and populates installer configuration options.
:args_loop
if "%~1"=="" exit /b 0
call :parse_one_arg "%~1" "%~2"
if errorlevel 1 exit /b 1
shift
if "!_SHIFT!"=="2" shift
goto :args_loop

REM ## parse_one_arg
REM Evaluates a single CLI option token (%1) and optional value (%2), setting _SHIFT to 1 or 2.
:parse_one_arg
set "_A=%~1"
set "_A2=%~2"
set "_SHIFT=1"
if /i "!_A!"=="--user-mode" ( set "install_scope=perUser" & set "inno_priv=lowest" & set "nsis_admin=user" & exit /b 0 )
if /i "!_A!"=="--elevated-mode" ( set "install_scope=perMachine" & set "inno_priv=admin" & set "nsis_admin=admin" & exit /b 0 )
if /i "!_A!"=="--app-name" ( set "APP_NAME=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,11!"=="--app-name=" ( set "APP_NAME=!_A:~11!" & exit /b 0 )
if /i "!_A!"=="--app-version" ( set "APP_VERSION=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,14!"=="--app-version=" ( set "APP_VERSION=!_A:~14!" & exit /b 0 )
if /i "!_A!"=="--app-publisher" ( set "APP_PUBLISHER=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,16!"=="--app-publisher=" ( set "APP_PUBLISHER=!_A:~16!" & exit /b 0 )
if /i "!_A!"=="--app-url" ( set "APP_URL=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,10!"=="--app-url=" ( set "APP_URL=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--upgrade-code" ( set "UPGRADE_CODE=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,15!"=="--upgrade-code=" ( set "UPGRADE_CODE=!_A:~15!" & exit /b 0 )
if /i "!_A!"=="--out" ( set "OUT_FILE=!_A2!" & set "_OUT_EXPLICIT=1" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,6!"=="--out=" ( set "OUT_FILE=!_A:~6!" & set "_OUT_EXPLICIT=1" & exit /b 0 )
if /i "!_A!"=="--output" ( set "OUT_FILE=!_A2!" & set "_OUT_EXPLICIT=1" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,9!"=="--output=" ( set "OUT_FILE=!_A:~9!" & set "_OUT_EXPLICIT=1" & exit /b 0 )
if /i "!_A!"=="--out-file" ( set "OUT_FILE=!_A2!" & set "_OUT_EXPLICIT=1" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,11!"=="--out-file=" ( set "OUT_FILE=!_A:~11!" & set "_OUT_EXPLICIT=1" & exit /b 0 )
if /i "!_A!"=="--out-dir" ( set "OUT_DIR=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,10!"=="--out-dir=" ( set "OUT_DIR=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--cache-dir" ( set "CACHE_DIR=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,12!"=="--cache-dir=" ( set "CACHE_DIR=!_A:~12!" & exit /b 0 )
if /i "!_A!"=="--profile" ( set "INSTALLER_PROFILE=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,10!"=="--profile=" ( set "INSTALLER_PROFILE=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--format" ( set "INSTALLER_FORMAT=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,9!"=="--format=" ( set "INSTALLER_FORMAT=!_A:~9!" & exit /b 0 )
if /i "!_A!"=="--arch" ( set "TARGET_ARCH=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,7!"=="--arch=" ( set "TARGET_ARCH=!_A:~7!" & exit /b 0 )
if /i "!_A!"=="--bundle-id" ( set "BUNDLE_ID=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,12!"=="--bundle-id=" ( set "BUNDLE_ID=!_A:~12!" & exit /b 0 )
if /i "!_A!"=="--dmg-background" ( set "DMG_BACKGROUND=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,17!"=="--dmg-background=" ( set "DMG_BACKGROUND=!_A:~17!" & exit /b 0 )
if /i "!_A!"=="--dmg-layout" ( set "DMG_LAYOUT=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,13!"=="--dmg-layout=" ( set "DMG_LAYOUT=!_A:~13!" & exit /b 0 )
if /i "!_A!"=="--sign-identity" ( set "SIGN_IDENTITY=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,16!"=="--sign-identity=" ( set "SIGN_IDENTITY=!_A:~16!" & exit /b 0 )
if /i "!_A!"=="--app-sign-identity" ( set "APP_SIGN_IDENTITY=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,20!"=="--app-sign-identity=" ( set "APP_SIGN_IDENTITY=!_A:~20!" & exit /b 0 )
if /i "!_A!"=="--notarize-profile" ( set "NOTARIZE_PROFILE=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,19!"=="--notarize-profile=" ( set "NOTARIZE_PROFILE=!_A:~19!" & exit /b 0 )
if /i "!_A!"=="--use-remote-macos" ( set "USE_REMOTE_MACOS=1" & exit /b 0 )
if /i "!_A!"=="--icon" ( set "ICON_PATH=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,7!"=="--icon=" ( set "ICON_PATH=!_A:~7!" & exit /b 0 )
if /i "!_A!"=="--image" ( set "IMAGE_PATH=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,8!"=="--image=" ( set "IMAGE_PATH=!_A:~8!" & exit /b 0 )
if /i "!_A!"=="--logo" ( set "LOGO_PATH=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,7!"=="--logo=" ( set "LOGO_PATH=!_A:~7!" & exit /b 0 )
if /i "!_A!"=="--banner-top" ( set "BANNER_TOP_PATH=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,13!"=="--banner-top=" ( set "BANNER_TOP_PATH=!_A:~13!" & exit /b 0 )
if /i "!_A!"=="--banner-side" ( set "BANNER_SIDE_PATH=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,14!"=="--banner-side=" ( set "BANNER_SIDE_PATH=!_A:~14!" & exit /b 0 )
if /i "!_A!"=="--license" ( set "LICENSE_PATH=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,10!"=="--license=" ( set "LICENSE_PATH=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--license-file" ( set "LICENSE_PATH=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,15!"=="--license-file=" ( set "LICENSE_PATH=!_A:~15!" & exit /b 0 )
if /i "!_A!"=="--license-type" ( set "LICENSE_TYPE=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,15!"=="--license-type=" ( set "LICENSE_TYPE=!_A:~15!" & exit /b 0 )
if /i "!_A!"=="--require-agree" ( set "REQUIRE_AGREE=1" & exit /b 0 )
if /i "!_A!"=="--no-require-agree" ( set "REQUIRE_AGREE=0" & exit /b 0 )
if /i "!_A!"=="--agreement-text" ( set "AGREEMENT_TEXT=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,17!"=="--agreement-text=" ( set "AGREEMENT_TEXT=!_A:~17!" & exit /b 0 )
if /i "!_A!"=="--welcome-title" ( set "WELCOME_TITLE=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,16!"=="--welcome-title=" ( set "WELCOME_TITLE=!_A:~16!" & exit /b 0 )
if /i "!_A!"=="--welcome" ( set "WELCOME_TEXT=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,10!"=="--welcome=" ( set "WELCOME_TEXT=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--welcome-body" ( set "WELCOME_TEXT=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,15!"=="--welcome-body=" ( set "WELCOME_TEXT=!_A:~15!" & exit /b 0 )
if /i "!_A!"=="--welcome-text" ( set "WELCOME_TEXT=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,15!"=="--welcome-text=" ( set "WELCOME_TEXT=!_A:~15!" & exit /b 0 )
if /i "!_A!"=="--finish-title" ( set "FINISH_TITLE=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,15!"=="--finish-title=" ( set "FINISH_TITLE=!_A:~15!" & exit /b 0 )
if /i "!_A!"=="--finish-body" ( set "FINISH_TEXT=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,14!"=="--finish-body=" ( set "FINISH_TEXT=!_A:~14!" & exit /b 0 )
if /i "!_A!"=="--offline" ( set "OFFLINE=1" & set "VARIANT=offline" & set "ONLINE_REMOTE_PKGS=0" & set "ONLINE_REMOTE_REPO=0" & exit /b 0 )
if /i "!_A!"=="--online" ( set "OFFLINE=0" & set "VARIANT=online" & exit /b 0 )
if /i "!_A!"=="--variant" (
    set "_CIA_V=!_A2!"
    if /i "!_CIA_V!"=="offline" (
        set "VARIANT=offline" & set "OFFLINE=1" & set "ONLINE_REMOTE_PKGS=0" & set "ONLINE_REMOTE_REPO=0"
    ) else if /i "!_CIA_V!"=="online" (
        set "VARIANT=online" & set "OFFLINE=0"
    ) else (
        set "LIBSCRIPT_CLI_VARIANT=!_CIA_V!" & set "LIBSCRIPT_VARIANT=!_CIA_V!"
    )
    set "_SHIFT=2"
    exit /b 0
)
if /i "!_A:~0,10!"=="--variant=" (
    set "_CIA_V=!_A:~10!"
    if /i "!_CIA_V!"=="offline" (
        set "VARIANT=offline" & set "OFFLINE=1" & set "ONLINE_REMOTE_PKGS=0" & set "ONLINE_REMOTE_REPO=0"
    ) else if /i "!_CIA_V!"=="online" (
        set "VARIANT=online" & set "OFFLINE=0"
    ) else (
        set "LIBSCRIPT_CLI_VARIANT=!_CIA_V!" & set "LIBSCRIPT_VARIANT=!_CIA_V!"
    )
    exit /b 0
)
if /i "!_A!"=="--prefer-distro" ( set "LIBSCRIPT_CLI_VARIANT=distro" & set "LIBSCRIPT_VARIANT=distro" & exit /b 0 )
if /i "!_A!"=="--choose-official" ( set "LIBSCRIPT_CLI_VARIANT=distro" & set "LIBSCRIPT_VARIANT=distro" & exit /b 0 )
if /i "!_A!"=="--prefer-libscript" ( set "LIBSCRIPT_CLI_VARIANT=libscript" & set "LIBSCRIPT_VARIANT=libscript" & exit /b 0 )
if /i "!_A!"=="--distro-components" ( set "LIBSCRIPT_DISTRO_COMPONENTS=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,20!"=="--distro-components=" ( set "LIBSCRIPT_DISTRO_COMPONENTS=!_A:~20!" & exit /b 0 )
if /i "!_A!"=="--libscript-components" ( set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,23!"=="--libscript-components=" ( set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!_A:~23!" & exit /b 0 )
if /i "!_A!"=="--version-policy" ( set "LIBSCRIPT_CLI_VERSION_POLICY=!_A2!" & set "LIBSCRIPT_VERSION_POLICY=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,17!"=="--version-policy=" ( set "LIBSCRIPT_CLI_VERSION_POLICY=!_A:~17!" & set "LIBSCRIPT_VERSION_POLICY=!_A:~17!" & exit /b 0 )
if /i "!_A!"=="--strict-variant" ( set "LIBSCRIPT_STRICT_VARIANT=1" & set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error" & set "LIBSCRIPT_VARIANT_FALLBACK=error" & exit /b 0 )
if /i "!_A!"=="--no-variant-fallback" ( set "LIBSCRIPT_STRICT_VARIANT=1" & set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error" & set "LIBSCRIPT_VARIANT_FALLBACK=error" & exit /b 0 )
if /i "!_A!"=="--target-distro" ( set "LIBSCRIPT_TARGET_DISTRO=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,16!"=="--target-distro=" ( set "LIBSCRIPT_TARGET_DISTRO=!_A:~16!" & exit /b 0 )
if /i "!_A!"=="--pkg-mgr" ( set "LIBSCRIPT_PKG_MGR=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,10!"=="--pkg-mgr=" ( set "LIBSCRIPT_PKG_MGR=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--docker-runtime-reuse" ( set "DOCKER_RUNTIME_REUSE=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,23!"=="--docker-runtime-reuse=" ( set "DOCKER_RUNTIME_REUSE=!_A:~23!" & exit /b 0 )
if /i "!_A!"=="--online-remote-pkgs" ( set "ONLINE_REMOTE_PKGS=1" & set "OFFLINE=0" & set "VARIANT=online" & exit /b 0 )
if /i "!_A!"=="--pkg-base-url" ( set "PKG_BASE_URL=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,15!"=="--pkg-base-url=" ( set "PKG_BASE_URL=!_A:~15!" & exit /b 0 )
if /i "!_A!"=="--online-remote-repo" ( set "ONLINE_REMOTE_REPO=1" & set "OFFLINE=0" & set "VARIANT=online" & exit /b 0 )
if /i "!_A!"=="--repo-base-url" ( set "REPO_BASE_URL=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,16!"=="--repo-base-url=" ( set "REPO_BASE_URL=!_A:~16!" & exit /b 0 )
if /i "!_A!"=="--gpg-key" ( set "GPG_KEY=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,10!"=="--gpg-key=" ( set "GPG_KEY=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--apk-key" ( set "APK_KEY=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,10!"=="--apk-key=" ( set "APK_KEY=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--apk-key-name" ( set "APK_KEY_NAME=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,15!"=="--apk-key-name=" ( set "APK_KEY_NAME=!_A:~15!" & exit /b 0 )
if /i "!_A!"=="--with-repo" ( set "WITH_REPO=1" & exit /b 0 )
if /i "!_A!"=="--emit-script" ( set "EMIT_SCRIPT=1" & exit /b 0 )
if /i "!_A!"=="--multi-package" ( set "MULTI_PACKAGE=1" & set "DOCKER_TOPOLOGY=compose" & exit /b 0 )
if /i "!_A!"=="--multi-dockerfile" ( set "MULTI_PACKAGE=1" & set "DOCKER_TOPOLOGY=compose" & exit /b 0 )
if /i "!_A!"=="--compose" ( set "MULTI_PACKAGE=1" & set "DOCKER_TOPOLOGY=compose" & exit /b 0 )
if /i "!_A!"=="--monolithic" ( set "MULTI_PACKAGE=0" & set "DOCKER_TOPOLOGY=monolithic" & exit /b 0 )
if /i "!_A!"=="--mega-dockerfile" ( set "MULTI_PACKAGE=0" & set "DOCKER_TOPOLOGY=monolithic" & exit /b 0 )
if /i "!_A!"=="--single-dockerfile" ( set "MULTI_PACKAGE=0" & set "DOCKER_TOPOLOGY=monolithic" & exit /b 0 )
if /i "!_A!"=="--topology" ( set "DOCKER_TOPOLOGY=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,11!"=="--topology=" ( set "DOCKER_TOPOLOGY=!_A:~11!" & exit /b 0 )
if /i "!_A!"=="--image-strategy" ( set "DOCKER_IMAGE_STRATEGY=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,17!"=="--image-strategy=" ( set "DOCKER_IMAGE_STRATEGY=!_A:~17!" & exit /b 0 )
if /i "!_A!"=="--reuse-official-images" ( set "DOCKER_IMAGE_STRATEGY=official-backing" & exit /b 0 )
if /i "!_A!"=="--no-official-images" ( set "DOCKER_IMAGE_STRATEGY=all-custom" & exit /b 0 )
if /i "!_A!"=="--all-custom" ( set "DOCKER_IMAGE_STRATEGY=all-custom" & exit /b 0 )
if /i "!_A!"=="--official-components" ( set "DOCKER_OFFICIAL_COMPONENTS=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,22!"=="--official-components=" ( set "DOCKER_OFFICIAL_COMPONENTS=!_A:~22!" & exit /b 0 )
if /i "!_A!"=="--custom-components" ( set "DOCKER_CUSTOM_COMPONENTS=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,20!"=="--custom-components=" ( set "DOCKER_CUSTOM_COMPONENTS=!_A:~20!" & exit /b 0 )
if /i "!_A!"=="--add-checksum" ( set "DOCKER_ADD_CHECKSUM=1" & exit /b 0 )
if /i "!_A!"=="--no-add-checksum" ( set "DOCKER_ADD_CHECKSUM=0" & exit /b 0 )
if /i "!_A!"=="--app-payload-dir" ( set "APP_PAYLOAD_DIR=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,18!"=="--app-payload-dir=" ( set "APP_PAYLOAD_DIR=!_A:~18!" & exit /b 0 )
if /i "!_A!"=="--use-remote-linux" ( set "USE_REMOTE_LINUX=1" & exit /b 0 )
if /i "!_A!"=="--force-cross" ( set "FORCE_CROSS=1" & exit /b 0 )
if /i "!_A!"=="--fast-smoke" ( set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1" & exit /b 0 )
if /i "!_A!"=="--purge-on-uninstall" ( set "PURGE_ON_UNINSTALL=1" & exit /b 0 )
if /i "!_A!"=="--jailfile" ( set "EMIT_JAILFILE=1" & exit /b 0 )
if /i "!_A!"=="--with-jailfile" ( set "EMIT_JAILFILE=1" & exit /b 0 )
if /i "!_A:~0,11!"=="--jailfile=" ( set "EMIT_JAILFILE=1" & set "JAILFILE_OUT=!_A:~11!" & exit /b 0 )
if /i "!_A:~0,16!"=="--with-jailfile=" ( set "EMIT_JAILFILE=1" & set "JAILFILE_OUT=!_A:~16!" & exit /b 0 )
if /i "!_A!"=="--jail-format" ( set "EMIT_JAILFILE=1" & set "JAIL_FORMAT=!_A2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,14!"=="--jail-format=" ( set "EMIT_JAILFILE=1" & set "JAIL_FORMAT=!_A:~14!" & exit /b 0 )
if /i "!_A!"=="--ocijail" ( set "EMIT_JAILFILE=1" & set "JAIL_FORMAT=ocijail" & exit /b 0 )
if /i "!_A!"=="--bastillefile" ( set "EMIT_JAILFILE=1" & set "JAIL_FORMAT=bastille" & exit /b 0 )
if "!_A:~0,1!"=="-" (
    echo Error: Unknown option !_A! 1>&2
    exit /b 1
)
if defined pos_args (
    set "pos_args=!pos_args! !_A!"
) else (
    set "pos_args=!_A!"
)
exit /b 0

REM ## args_done
REM Finalizes output paths, reverse-DNS BUNDLE_ID, and deterministic UUIDv5 GUIDs.
:args_done
if not "!OUT_DIR!"=="" (
    if not exist "!OUT_DIR!" mkdir "!OUT_DIR!" 2>nul
    if "!_OUT_EXPLICIT!"=="0" (
        if "!_DEFAULT_OUT_SET!"=="1" set "OUT_FILE=!OUT_DIR!\LibScriptInstaller"
    ) else (
        for %%O in ("!OUT_FILE!") do if "%%~nxO"=="!OUT_FILE!" set "OUT_FILE=!OUT_DIR!\!OUT_FILE!"
    )
)
if not "!OUT_FILE!"=="" if not "!EMIT_SCRIPT!"=="1" (
    for %%O in ("!OUT_FILE!") do (
        if not "%%~nxO"=="!OUT_FILE!" (
            set "_OUT_P=%%~dpO"
            if defined _OUT_P if "!_OUT_P:~-1!"=="\" set "_OUT_P=!_OUT_P:~0,-1!"
            if not "!_OUT_P!"=="" if not exist "!_OUT_P!" mkdir "!_OUT_P!" 2>nul
        )
    )
)

if "!BUNDLE_ID!"=="" (
    call :sanitize_bundle_slug "!APP_NAME!"
    set "BUNDLE_ID=org.libscript.pkg.!_BUNDLE_SLUG!"
)

set "PRODUCT_CODE=*"
set "_SVC_NAME=%APP_NAME: =_%"
set "_UPGRADE_ID=%APP_NAME%|%_SVC_NAME%|x64"
set "_PRODUCT_ID=%APP_NAME%|%_SVC_NAME%|x64|%APP_VERSION%"

if "%UPGRADE_CODE%"=="PUT-GUID-HERE" (
    for /f "usebackq tokens=*" %%G in (`call "!LIBSCRIPT_ROOT_DIR!\engine\common\uuid_gen.cmd" "6ba7b810-9dad-11d1-80b4-00c04fd430c8" "!_UPGRADE_ID!"`) do set "UPGRADE_CODE=%%G"
)
if /i "%pkg_type%"=="msi" (
    for /f "usebackq tokens=*" %%G in (`call "!LIBSCRIPT_ROOT_DIR!\engine\common\uuid_gen.cmd" "6ba7b810-9dad-11d1-80b4-00c04fd430c8" "!_PRODUCT_ID!"`) do set "PRODUCT_CODE=%%G"
)
goto :export_common_installer_args

REM ## sanitize_bundle_slug
REM Converts an arbitrary application name into a lowercase reverse-DNS slug in _BUNDLE_SLUG.
:sanitize_bundle_slug
set "_SLUG=%~1"
if defined _SLUG (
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
    set "_SLUG=!_SLUG:.=-!"
    set "_SLUG=!_SLUG:--=-!"
)
if "!_SLUG!"=="" set "_SLUG=deployment"
set "_BUNDLE_SLUG=!_SLUG!"
exit /b 0

REM ## export_common_installer_args
REM Exports parsed installer configuration variables into the caller scope via endlocal tunneling.
:export_common_installer_args
endlocal & (
    set "install_scope=%install_scope%"
    set "inno_priv=%inno_priv%"
    set "nsis_admin=%nsis_admin%"
    set "APP_NAME=%APP_NAME%"
    set "APP_VERSION=%APP_VERSION%"
    set "APP_PUBLISHER=%APP_PUBLISHER%"
    set "APP_URL=%APP_URL%"
    set "UPGRADE_CODE=%UPGRADE_CODE%"
    set "PRODUCT_CODE=%PRODUCT_CODE%"
    set "BUNDLE_ID=%BUNDLE_ID%"
    set "OUT_FILE=%OUT_FILE%"
    set "OUT_DIR=%OUT_DIR%"
    set "ICON_PATH=%ICON_PATH%"
    set "IMAGE_PATH=%IMAGE_PATH%"
    set "LOGO_PATH=%LOGO_PATH%"
    set "BANNER_TOP_PATH=%BANNER_TOP_PATH%"
    set "BANNER_SIDE_PATH=%BANNER_SIDE_PATH%"
    set "LICENSE_PATH=%LICENSE_PATH%"
    set "LICENSE_TYPE=%LICENSE_TYPE%"
    set "REQUIRE_AGREE=%REQUIRE_AGREE%"
    set "AGREEMENT_TEXT=%AGREEMENT_TEXT%"
    set "WELCOME_TITLE=%WELCOME_TITLE%"
    set "WELCOME_TEXT=%WELCOME_TEXT%"
    set "FINISH_TITLE=%FINISH_TITLE%"
    set "FINISH_TEXT=%FINISH_TEXT%"
    set "OFFLINE=%OFFLINE%"
    set "VARIANT=%VARIANT%"
    set "ONLINE_REMOTE_PKGS=%ONLINE_REMOTE_PKGS%"
    set "PKG_BASE_URL=%PKG_BASE_URL%"
    set "ONLINE_REMOTE_REPO=%ONLINE_REMOTE_REPO%"
    set "REPO_BASE_URL=%REPO_BASE_URL%"
    set "CACHE_DIR=%CACHE_DIR%"
    set "INSTALLER_PROFILE=%INSTALLER_PROFILE%"
    set "INSTALLER_FORMAT=%INSTALLER_FORMAT%"
    set "TARGET_ARCH=%TARGET_ARCH%"
    set "DMG_BACKGROUND=%DMG_BACKGROUND%"
    set "DMG_LAYOUT=%DMG_LAYOUT%"
    set "SIGN_IDENTITY=%SIGN_IDENTITY%"
    set "APP_SIGN_IDENTITY=%APP_SIGN_IDENTITY%"
    set "NOTARIZE_PROFILE=%NOTARIZE_PROFILE%"
    set "USE_REMOTE_MACOS=%USE_REMOTE_MACOS%"
    set "GPG_KEY=%GPG_KEY%"
    set "APK_KEY=%APK_KEY%"
    set "APK_KEY_NAME=%APK_KEY_NAME%"
    set "WITH_REPO=%WITH_REPO%"
    set "EMIT_SCRIPT=%EMIT_SCRIPT%"
    set "MULTI_PACKAGE=%MULTI_PACKAGE%"
    set "APP_PAYLOAD_DIR=%APP_PAYLOAD_DIR%"
    set "USE_REMOTE_LINUX=%USE_REMOTE_LINUX%"
    set "FORCE_CROSS=%FORCE_CROSS%"
    set "PURGE_ON_UNINSTALL=%PURGE_ON_UNINSTALL%"
    set "EMIT_JAILFILE=%EMIT_JAILFILE%"
    set "JAILFILE_OUT=%JAILFILE_OUT%"
    set "JAIL_FORMAT=%JAIL_FORMAT%"
    set "DOCKER_TOPOLOGY=%DOCKER_TOPOLOGY%"
    set "DOCKER_IMAGE_STRATEGY=%DOCKER_IMAGE_STRATEGY%"
    set "DOCKER_OFFICIAL_COMPONENTS=%DOCKER_OFFICIAL_COMPONENTS%"
    set "DOCKER_CUSTOM_COMPONENTS=%DOCKER_CUSTOM_COMPONENTS%"
    set "DOCKER_ADD_CHECKSUM=%DOCKER_ADD_CHECKSUM%"
    set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=%LIBSCRIPT_FAST_SMOKE_PAYLOAD%"
    set "LIBSCRIPT_CLI_VARIANT=%LIBSCRIPT_CLI_VARIANT%"
    set "LIBSCRIPT_VARIANT=%LIBSCRIPT_VARIANT%"
    set "LIBSCRIPT_DISTRO_COMPONENTS=%LIBSCRIPT_DISTRO_COMPONENTS%"
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%LIBSCRIPT_LIBSCRIPT_COMPONENTS%"
    set "LIBSCRIPT_CLI_VERSION_POLICY=%LIBSCRIPT_CLI_VERSION_POLICY%"
    set "LIBSCRIPT_VERSION_POLICY=%LIBSCRIPT_VERSION_POLICY%"
    set "LIBSCRIPT_STRICT_VARIANT=%LIBSCRIPT_STRICT_VARIANT%"
    set "LIBSCRIPT_CLI_VARIANT_FALLBACK=%LIBSCRIPT_CLI_VARIANT_FALLBACK%"
    set "LIBSCRIPT_VARIANT_FALLBACK=%LIBSCRIPT_VARIANT_FALLBACK%"
    set "LIBSCRIPT_TARGET_DISTRO=%LIBSCRIPT_TARGET_DISTRO%"
    set "LIBSCRIPT_PKG_MGR=%LIBSCRIPT_PKG_MGR%"
    set "DOCKER_RUNTIME_REUSE=%DOCKER_RUNTIME_REUSE%"
    set "pos_args=%pos_args%"
)
exit /b 0
