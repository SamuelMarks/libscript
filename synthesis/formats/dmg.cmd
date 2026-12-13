@echo off
REM # dmg.cmd
REM ## Overview
REM Format driver on Windows for `libscript.cmd package-as dmg`, routing stack `packaging.json` targets
REM and ad-hoc component lists through `synthesis\macos\build_dmg.cmd` (cross-OS libdmg-hfsplus/xorriso or remote macOS).
REM ## Usage
REM call synthesis\formats\dmg.cmd [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]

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
if "!OUT_FILE!"=="" set "OUT_FILE="
if "!APP_NAME!"=="" set "APP_NAME="
if "!APP_VERSION!"=="" set "APP_VERSION="
if "!APP_PUBLISHER!"=="" set "APP_PUBLISHER="
if "!APP_URL!"=="" set "APP_URL="
if "!BUNDLE_ID!"=="" set "BUNDLE_ID="
if "!DMG_LAYOUT!"=="" set "DMG_LAYOUT="
if "!DMG_FORMAT!"=="" set "DMG_FORMAT="
if "!OFFLINE!"=="" set "OFFLINE="
if "!ONLINE_REMOTE_PKGS!"=="" set "ONLINE_REMOTE_PKGS="
if "!PKG_BASE_URL!"=="" set "PKG_BASE_URL="
if "!LIBSCRIPT_CLI_VARIANT!"=="" set "LIBSCRIPT_CLI_VARIANT="
if "!LIBSCRIPT_PKG_MGR!"=="" set "LIBSCRIPT_PKG_MGR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-?" (call :show_help & exit /b !errorlevel!)

set "_F1=%~1"
if /i "!_F1!"=="openedx" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" %*
    exit /b !ERRORLEVEL!
)
if /i "!_F1:~-5!"==".json" if exist "!_F1!" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" %*
    exit /b !ERRORLEVEL!
)
if exist "!_F1!\packaging.json" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" %*
    exit /b !ERRORLEVEL!
)

call "!SCRIPT_DIR!\_common_installer_args.cmd" %*
if errorlevel 1 exit /b 1

set "DEPS_COUNT=0"
call :scan_pos %*
goto :build_adhoc

REM ## show_help
REM Displays command-line usage for the macOS .dmg format generator.
:show_help
echo Usage: dmg.cmd [STACK_OR_JSON] [--online ^| --offline ^| --online-remote-pkgs --pkg-base-url URL] [--dmg-layout pkg-suite^|app-dragdrop] [--out FILE.dmg] [COMPONENT VERSION ...]
exit /b 0

REM ## scan_pos
REM Extracts non-flag positional component/version pairs from CLI arguments.
:scan_pos
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if "!_A:~0,2!"=="--" (
    set "_SHIFT=2"
    if /i "!_A!"=="--offline" set "_SHIFT=1"
    if /i "!_A!"=="--online" set "_SHIFT=1"
    if /i "!_A!"=="--online-remote-pkgs" set "_SHIFT=1"
    if /i "!_A!"=="--use-remote-macos" set "_SHIFT=1"
    if not "!_A:=!"=="!_A!" set "_SHIFT=1"
) else (
    set /a DEPS_COUNT+=1
    REM wincheck disable=CMD2013
    set "DEP_PKG_!DEPS_COUNT!=%~1"
    set "_N=%~2"
    if "!_N!"=="" (
        REM wincheck disable=CMD2013
        set "DEP_VER_!DEPS_COUNT!=latest"
        set "_SHIFT=1"
    ) else if "!_N:~0,2!"=="--" (
        REM wincheck disable=CMD2013
        set "DEP_VER_!DEPS_COUNT!=latest"
        set "_SHIFT=1"
    ) else (
        REM wincheck disable=CMD2013
        set "DEP_VER_!DEPS_COUNT!=%~2"
        set "_SHIFT=2"
    )
)
shift
if "!_SHIFT!"=="2" shift
goto :scan_pos

REM ## build_adhoc
REM Synthesizes a temporary packaging.json and invokes build_dmg.cmd.
:build_adhoc
if "!DEPS_COUNT!"=="0" (
    set "DEPS_COUNT=1"
    REM wincheck disable=CMD2013
    set "DEP_PKG_1=sqlite"
    REM wincheck disable=CMD2013
    set "DEP_VER_1=latest"
)
set "FINAL_DMG=!OUT_FILE!"
if /i not "!FINAL_DMG:~-4!"==".dmg" set "FINAL_DMG=!FINAL_DMG!.dmg"

set "ADHOC_DIR=!_LS_TMP!\ls_adhoc_dmg_%RANDOM%"
if not exist "!ADHOC_DIR!" mkdir "!ADHOC_DIR!" 2>nul

(
    echo {
    echo   "app_id": "libscript-deployment",
    echo   "app_title": "!APP_NAME!",
    echo   "version": "!APP_VERSION!",
    echo   "manufacturer": "!APP_PUBLISHER!",
    echo   "website": "!APP_URL!",
    echo   "macos_bundle_id": "!BUNDLE_ID!",
    echo   "install_dir_default": "/Library/LibScript/!APP_NAME!",
    echo   "dmg": { "layout": "!DMG_LAYOUT!", "format": "!DMG_FORMAT!" },
    echo   "features": [
    for /L %%I in (1,1,!DEPS_COUNT!) do (
        REM wincheck disable=CMD2012
        set "_C=!DEP_PKG_%%I!"
        REM wincheck disable=CMD2012
        set "_V=!DEP_VER_%%I!"
        set "_COMMA=,"
        if "%%I"=="!DEPS_COUNT!" set "_COMMA="
        echo     {"id":"feat_!_C!","title":"Install !_C! (!_V!)","default_enabled":true}!_COMMA!
    )
    echo   ],
    echo   "chained_packages": [
    for /L %%I in (1,1,!DEPS_COUNT!) do (
        REM wincheck disable=CMD2012
        set "_C=!DEP_PKG_%%I!"
        REM wincheck disable=CMD2012
        set "_V=!DEP_VER_%%I!"
        set "_COMMA=,"
        if "%%I"=="!DEPS_COUNT!" set "_COMMA="
        echo     {"id":"!_C!","component":"!_C!","version":"!_V!","title":"!_C! (!_V!)"}!_COMMA!
    )
    echo   ]
    echo }
) > "!ADHOC_DIR!\packaging.json"

set "_MODE_FLAGS=--online"
if "!OFFLINE!"=="1" set "_MODE_FLAGS=--offline"
if "!ONLINE_REMOTE_PKGS!"=="1" set "_MODE_FLAGS=--online-remote-pkgs --pkg-base-url !PKG_BASE_URL!"
if not "!LIBSCRIPT_CLI_VARIANT!"=="" set "_MODE_FLAGS=!_MODE_FLAGS! --variant !LIBSCRIPT_CLI_VARIANT!"
if not "!LIBSCRIPT_PKG_MGR!"=="" set "_MODE_FLAGS=!_MODE_FLAGS! --pkg-mgr !LIBSCRIPT_PKG_MGR!"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" "!ADHOC_DIR!\packaging.json" --out "!FINAL_DMG!" --bundle-id "!BUNDLE_ID!" --dmg-layout "!DMG_LAYOUT!" --dmg-format "!DMG_FORMAT!" !_MODE_FLAGS!
set "_RC=!ERRORLEVEL!"
rmdir /s /q "!ADHOC_DIR!" >nul 2>&1
if not "!_RC!"=="0" exit /b !_RC!
echo Created !FINAL_DMG!
exit /b 0
