@echo off
:: # dmg.cmd
:: ## Overview
:: Format driver on Windows for `libscript.cmd package-as dmg`, routing stack `packaging.json` targets
:: and ad-hoc component lists through `synthesis\macos\build_dmg.cmd` (cross-OS libdmg-hfsplus/xorriso or remote macOS).
:: ## Usage
:: call synthesis\formats\dmg.cmd [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]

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
goto :scan_pos

:: ## show_help
:: Displays command-line usage for the macOS .dmg format generator.
:show_help
echo Usage: dmg.cmd [STACK_OR_JSON] [--online ^| --offline ^| --online-remote-pkgs --pkg-base-url URL] [--dmg-layout pkg-suite^|app-dragdrop] [--out FILE.dmg] [COMPONENT VERSION ...]
exit /b 0

:: ## scan_pos
:: Extracts non-flag positional component/version pairs from CLI arguments.
:scan_pos
if "%~1"=="" goto :build_adhoc
set "_A=%~1"
if "!_A:~0,2!"=="--" (
    if /i "!_A!"=="--offline" ( shift & goto :scan_pos )
    if /i "!_A!"=="--online" ( shift & goto :scan_pos )
    if /i "!_A!"=="--online-remote-pkgs" ( shift & goto :scan_pos )
    if /i "!_A!"=="--use-remote-macos" ( shift & goto :scan_pos )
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

:: ## build_adhoc
:: Synthesizes a temporary packaging.json and invokes build_dmg.cmd.
:build_adhoc
if "!DEPS_COUNT!"=="0" (
    set "DEPS_COUNT=1"
    set "DEP_PKG_1=sqlite"
    set "DEP_VER_1=latest"
)
set "FINAL_DMG=!OUT_FILE!"
if /i not "!FINAL_DMG:~-4!"==".dmg" set "FINAL_DMG=!FINAL_DMG!.dmg"

set "ADHOC_DIR=%TEMP%\ls_adhoc_dmg_%RANDOM%"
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

set "_MODE_FLAGS=--online"
if "!OFFLINE!"=="1" set "_MODE_FLAGS=--offline"
if "!ONLINE_REMOTE_PKGS!"=="1" set "_MODE_FLAGS=--online-remote-pkgs --pkg-base-url !PKG_BASE_URL!"
if not "!LIBSCRIPT_CLI_VARIANT!"=="" set "_MODE_FLAGS=!_MODE_FLAGS! --variant !LIBSCRIPT_CLI_VARIANT!"
if not "!LIBSCRIPT_PKG_MGR!"=="" set "_MODE_FLAGS=!_MODE_FLAGS! --pkg-mgr !LIBSCRIPT_PKG_MGR!"
if not "!LIBSCRIPT_CLI_VARIANT!"=="" set "_MODE_FLAGS=!_MODE_FLAGS! --variant !LIBSCRIPT_CLI_VARIANT!"
if not "!LIBSCRIPT_PKG_MGR!"=="" set "_MODE_FLAGS=!_MODE_FLAGS! --pkg-mgr !LIBSCRIPT_PKG_MGR!"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" "!ADHOC_DIR!\packaging.json" --out "!FINAL_DMG!" --bundle-id "!BUNDLE_ID!" --dmg-layout "!DMG_LAYOUT!" --dmg-format "!DMG_FORMAT!" !_MODE_FLAGS!
set "_RC=!ERRORLEVEL!"
rmdir /s /q "!ADHOC_DIR!" >nul 2>&1
if not "!_RC!"=="0" exit /b !_RC!
echo Created !FINAL_DMG!
exit /b 0
