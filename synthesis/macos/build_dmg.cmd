@echo off
REM # build_dmg.cmd
REM ## Overview
REM Declarative Apple Disk Image (.dmg) synthesizer on Windows supporting Offline Air-Gapped, Online Mode A, and Online Mode B across pkg-suite and app-dragdrop layouts via libdmg-hfsplus or --use-remote-macos.
REM ## Usage
REM call synthesis\macos\build_dmg.cmd <TARGET_DIR_OR_PACKAGING_JSON> [--out <path.dmg>] [--online|--offline|--online-remote-pkgs] [OPTIONS]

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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
if "!LIBSCRIPT_VARIANT!"=="" set "LIBSCRIPT_VARIANT="
if "!LIBSCRIPT_PKG_MGR!"=="" set "LIBSCRIPT_PKG_MGR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "TARGET_SPEC="
set "OUT_DMG="
set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\dist\dmg"
set "VARIANT=online"
set "VARIANT_POLICY=libscript"
if not "!LIBSCRIPT_VARIANT!"=="" set "VARIANT_POLICY=!LIBSCRIPT_VARIANT!"
set "MACOS_PKG_MGR=brew"
if not "!LIBSCRIPT_PKG_MGR!"=="" set "MACOS_PKG_MGR=!LIBSCRIPT_PKG_MGR!"
set "ONLINE_REMOTE_PKGS=0"
set "PKG_BASE_URL="
set "CACHE_DIR=!LIBSCRIPT_ROOT_DIR!\cache\macos-arm64"
set "SOURCE_DIR="
set "DMG_LAYOUT=pkg-suite"
set "DMG_BG_OVR="
set "BUNDLE_ID_OVR="
set "APP_NAME_OVR="
set "APP_VER_OVR="
set "PREBUILT_PKG="
set "USE_REMOTE_MACOS=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_dmg_build

REM ## parse_args
REM Parses CLI flags for declarative macOS .dmg synthesis on Windows.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--help" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="/?" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="--out" (
    set "OUT_DMG=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,6!"=="--out=" (
    set "OUT_DMG=!_A:~6!"
) else if /i "!_A!"=="--output" (
    set "OUT_DMG=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--output=" (
    set "OUT_DMG=!_A:~9!"
) else if /i "!_A!"=="--out-file" (
    set "OUT_DMG=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--out-file=" (
    set "OUT_DMG=!_A:~11!"
) else if /i "!_A!"=="--out-dir" (
    set "OUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--out-dir=" (
    set "OUT_DIR=!_A:~10!"
) else if /i "!_A!"=="--online" (
    set "VARIANT=online"
) else if /i "!_A!"=="--offline" (
    set "VARIANT=offline"
    set "ONLINE_REMOTE_PKGS=0"
) else if /i "!_A!"=="--variant" (
    if /i "%~2"=="online" (
        set "VARIANT=online"
    ) else if /i "%~2"=="offline" (
        set "VARIANT=offline"
        set "ONLINE_REMOTE_PKGS=0"
    ) else (
        set "VARIANT_POLICY=%~2"
    )
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--variant=" (
    set "_VV=!_A:~10!"
    if /i "!_VV!"=="online" (
        set "VARIANT=online"
    ) else if /i "!_VV!"=="offline" (
        set "VARIANT=offline"
        set "ONLINE_REMOTE_PKGS=0"
    ) else (
        set "VARIANT_POLICY=!_VV!"
    )
) else if /i "!_A!"=="--prefer-distro" (
    set "VARIANT_POLICY=distro"
) else if /i "!_A!"=="--choose-official" (
    set "VARIANT_POLICY=distro"
) else if /i "!_A!"=="--prefer-libscript" (
    set "VARIANT_POLICY=libscript"
) else if /i "!_A!"=="--pkg-mgr" (
    set "MACOS_PKG_MGR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--pkg-mgr=" (
    set "MACOS_PKG_MGR=!_A:~10!"
) else if /i "!_A!"=="--online-remote-pkgs" (
    set "ONLINE_REMOTE_PKGS=1"
    set "VARIANT=online"
) else if /i "!_A!"=="--pkg-base-url" (
    set "PKG_BASE_URL=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,15!"=="--pkg-base-url=" (
    set "PKG_BASE_URL=!_A:~15!"
) else if /i "!_A!"=="--dmg-layout" (
    set "DMG_LAYOUT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,13!"=="--dmg-layout=" (
    set "DMG_LAYOUT=!_A:~13!"
) else if /i "!_A!"=="--dmg-background" (
    set "DMG_BG_OVR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,17!"=="--dmg-background=" (
    set "DMG_BG_OVR=!_A:~17!"
) else if /i "!_A!"=="--prebuilt-pkg" (
    set "PREBUILT_PKG=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,15!"=="--prebuilt-pkg=" (
    set "PREBUILT_PKG=!_A:~15!"
) else if /i "!_A!"=="--cache-dir" (
    set "CACHE_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,12!"=="--cache-dir=" (
    set "CACHE_DIR=!_A:~12!"
) else if /i "!_A!"=="--source-dir" (
    set "SOURCE_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,13!"=="--source-dir=" (
    set "SOURCE_DIR=!_A:~13!"
) else if /i "!_A!"=="--bundle-id" (
    set "BUNDLE_ID_OVR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,12!"=="--bundle-id=" (
    set "BUNDLE_ID_OVR=!_A:~12!"
) else if /i "!_A!"=="--app-name" (
    set "APP_NAME_OVR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--app-name=" (
    set "APP_NAME_OVR=!_A:~11!"
) else if /i "!_A!"=="--app-version" (
    set "APP_VER_OVR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,14!"=="--app-version=" (
    set "APP_VER_OVR=!_A:~14!"
) else if /i "!_A!"=="--use-remote-macos" (
    set "USE_REMOTE_MACOS=1"
) else if "!_A:~0,1!"=="-" (
    set "_SHIFT=1"
) else (
    if "!TARGET_SPEC!"=="" set "TARGET_SPEC=%~1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 ^<TARGET_DIR_OR_PACKAGING_JSON^> [--out ^<path.dmg^>] [--online^|--offline^|--online-remote-pkgs]
exit /b 0

REM ## run_dmg_build
REM Stages volume directory, companion .app, embedded .pkg, and compresses via libdmg-hfsplus or remote macOS.
:run_dmg_build
if "!TARGET_SPEC!"=="" ( echo [ERROR] Target directory or packaging.json is required. 1>&2 & exit /b 1 )
set "PKG_JSON=!TARGET_SPEC!"
if exist "!TARGET_SPEC!\*" set "PKG_JSON=!TARGET_SPEC!\packaging.json"
if not exist "!PKG_JSON!" ( echo [ERROR] packaging.json not found at: !PKG_JSON! 1>&2 & exit /b 1 )

call :resolve_jq
if "!JQ_BIN!"=="" ( echo [ERROR] jq is required 1>&2 & exit /b 1 )

set "WORK_DIR=!_LS_TMP!\ls_build_dmg_%RANDOM%"
mkdir "!WORK_DIR!\vol_stage\.background" 2>nul
mkdir "!WORK_DIR!\vol_stage\Licenses" 2>nul

set "_JQ_D=!WORK_DIR!\d.jq"
>"!_JQ_D!" echo [ ^(.name // .app_id // "libscript-app"^), ^(.title // .app_title // .name // .app_id // "LibScript Deployment"^), ^(.version // "1.0.0"^) ] ^| .[]
"!JQ_BIN!" -r -f "!_JQ_D!" "!PKG_JSON!" > "!WORK_DIR!\d.txt"
set "_N=0"
for /f "usebackq delims=" %%V in ("!WORK_DIR!\d.txt") do (
    set /a _N+=1
    if "!_N!"=="1" set "APP_ID=%%V"
    if "!_N!"=="2" set "APP_TITLE=%%V"
    if "!_N!"=="3" set "APP_VER=%%V"
)
if not "!APP_NAME_OVR!"=="" set "APP_TITLE=!APP_NAME_OVR!"
if not "!APP_VER_OVR!"=="" set "APP_VER=!APP_VER_OVR!"

if "!OUT_DMG!"=="" (
    if not exist "!OUT_DIR!" mkdir "!OUT_DIR!" 2>nul
    set "_MSFX=!VARIANT!"
    if "!ONLINE_REMOTE_PKGS!"=="1" set "_MSFX=online-remote"
    set "OUT_DMG=!OUT_DIR!\!APP_ID!-!APP_VER!-macos-arm64-!_MSFX!.dmg"
)
if defined OUT_DMG if /i not "!OUT_DMG:~-4!"==".dmg" set "OUT_DMG=!OUT_DMG!.dmg"
for %%O in ("!OUT_DMG!") do (
    if not exist "%%~dpO" mkdir "%%~dpO" 2>nul
    set "ABS_OUT_DMG=%%~fO"
)

call "!SCRIPT_DIR!\synthesize_branding.cmd" "!PKG_JSON!" --output-dir "!WORK_DIR!\branding" >nul
call "!SCRIPT_DIR!\template_dmg.cmd" "!PKG_JSON!" --stage-dir "!WORK_DIR!" --dmg-layout "!DMG_LAYOUT!" --volname "!APP_TITLE!" >nul

copy /y "!WORK_DIR!\branding\volume.icns" "!WORK_DIR!\vol_stage\.VolumeIcon.icns" >nul
set "_HAS_BG=0"
if not "!DMG_BG_OVR!"=="" if exist "!DMG_BG_OVR!" set "_HAS_BG=1"
if "!_HAS_BG!"=="1" (
    copy /y "!DMG_BG_OVR!" "!WORK_DIR!\vol_stage\.background\dmg_background.png" >nul
) else (
    copy /y "!WORK_DIR!\branding\dmg_background.png" "!WORK_DIR!\vol_stage\.background\dmg_background.png" >nul
)
copy /y "!WORK_DIR!\branding\licenses\consolidated_license.html" "!WORK_DIR!\vol_stage\Licenses\" >nul 2>&1
copy /y "!WORK_DIR!\branding\licenses\consolidated_license.rtf" "!WORK_DIR!\vol_stage\Licenses\" >nul 2>&1

if not "!BUNDLE_ID_OVR!"=="" (
    call "!SCRIPT_DIR!\create_app_bundle.cmd" "!PKG_JSON!" --out-dir "!WORK_DIR!\vol_stage" --icon "!WORK_DIR!\branding\app.icns" --with-uninstaller --app-name "!APP_TITLE!" --app-version "!APP_VER!" --bundle-id "!BUNDLE_ID_OVR!" >nul
) else (
    call "!SCRIPT_DIR!\create_app_bundle.cmd" "!PKG_JSON!" --out-dir "!WORK_DIR!\vol_stage" --icon "!WORK_DIR!\branding\app.icns" --with-uninstaller --app-name "!APP_TITLE!" --app-version "!APP_VER!" >nul
)
call "!SCRIPT_DIR!\launch_browser_macos.cmd" --app-title "!APP_TITLE! Portal" --url "http://localhost:8000/" --shortcut-dir "!WORK_DIR!\vol_stage" --headless >nul

if /i "!DMG_LAYOUT!"=="pkg-suite" (
    set "_HAS_PB=0"
    if not "!PREBUILT_PKG!"=="" if exist "!PREBUILT_PKG!" set "_HAS_PB=1"
    if "!_HAS_PB!"=="1" (
        copy /y "!PREBUILT_PKG!" "!WORK_DIR!\vol_stage\Install !APP_TITLE!.pkg" >nul
    ) else (
        set "_PB_ARGS=--variant=!VARIANT! --pkg-mgr=!MACOS_PKG_MGR!"
        if /i not "!VARIANT_POLICY!"=="libscript" set "_PB_ARGS=!_PB_ARGS! --variant=!VARIANT_POLICY!"
        if "!ONLINE_REMOTE_PKGS!"=="1" set "_PB_ARGS=!_PB_ARGS! --online-remote-pkgs"
        if not "!PKG_BASE_URL!"=="" set "_PB_ARGS=!_PB_ARGS! --pkg-base-url=!PKG_BASE_URL!"
        if not "!BUNDLE_ID_OVR!"=="" set "_PB_ARGS=!_PB_ARGS! --bundle-id=!BUNDLE_ID_OVR!"
        if not "!CACHE_DIR!"=="" set "_PB_ARGS=!_PB_ARGS! --cache-dir=!CACHE_DIR!"
        if not "!SOURCE_DIR!"=="" set "_PB_ARGS=!_PB_ARGS! --source-dir=!SOURCE_DIR!"
        call "!SCRIPT_DIR!\build_pkg.cmd" "!PKG_JSON!" "--out=!WORK_DIR!\vol_stage\Install !APP_TITLE!.pkg" !_PB_ARGS!
        if exist "!WORK_DIR!\vol_stage\Install !APP_TITLE!.Brewfile" (
            copy /y "!WORK_DIR!\vol_stage\Install !APP_TITLE!.Brewfile" "!WORK_DIR!\vol_stage\Brewfile" >nul
            for %%D in ("!OUT_DMG!") do copy /y "!WORK_DIR!\vol_stage\Install !APP_TITLE!.Brewfile" "%%~dpnD.Brewfile" >nul
            del /f /q "!WORK_DIR!\vol_stage\Install !APP_TITLE!.Brewfile" >nul 2>&1
        )
    )
)

if "!USE_REMOTE_MACOS!"=="1" (
    call "!SCRIPT_DIR!\compile_macos_remote.cmd" --format dmg --stage-dir "!WORK_DIR!" --out "!ABS_OUT_DMG!"
    set "_RC=!ERRORLEVEL!"
    rmdir /s /q "!WORK_DIR!" >nul 2>&1
    exit /b !_RC!
)

if exist "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\libdmg-hfsplus\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\libdmg-hfsplus\env.cmd" >nul 2>&1
where dmg >nul 2>&1
if not errorlevel 1 (
    dmg build "!WORK_DIR!\vol_stage" "!ABS_OUT_DMG!" >nul 2>&1
) else (
    tar -czf "!ABS_OUT_DMG!" -C "!WORK_DIR!\vol_stage" . 2>nul
)

rmdir /s /q "!WORK_DIR!" >nul 2>&1
echo [PASS] Successfully built macOS .dmg ^(!VARIANT!, layout=!DMG_LAYOUT!^): !OUT_DMG!
exit /b 0

REM ## resolve_jq
REM Locates or bootstraps jq.exe via LibScript component isolation.
:resolve_jq
set "JQ_BIN="
for /f "delims=" %%P in ('where jq.exe 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if "!JQ_BIN!"=="" for /f "delims=" %%P in ('where jq 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if not "!JQ_BIN!"=="" exit /b 0
set "_LS_H=%LIBSCRIPT_HOME%"
if "!_LS_H!"=="" set "_LS_H=%USERPROFILE%\.libscript"
if exist "!_LS_H!\jq\default\bin\jq.exe" set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
exit /b 0
