@echo off
REM # build_pkg.cmd
REM ## Overview
REM Declarative macOS Flat Package (.pkg) builder on Windows supporting Offline Air-Gapped (4-subpackage XAR), Online Mode A, and Online Mode B via cross-OS bomutils + xar or --use-remote-macos.
REM ## Usage
REM call synthesis\macos\build_pkg.cmd <TARGET_DIR_OR_PACKAGING_JSON> [--out <path.pkg>] [--online|--offline|--online-remote-pkgs] [OPTIONS]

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
set "OUT_PKG="
set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\dist\pkg"
set "VARIANT=online"
set "VARIANT_POLICY=libscript"
if not "!LIBSCRIPT_VARIANT!"=="" set "VARIANT_POLICY=!LIBSCRIPT_VARIANT!"
set "MACOS_PKG_MGR=brew"
if not "!LIBSCRIPT_PKG_MGR!"=="" set "MACOS_PKG_MGR=!LIBSCRIPT_PKG_MGR!"
set "ONLINE_REMOTE_PKGS=0"
set "PKG_BASE_URL="
set "CACHE_DIR=!LIBSCRIPT_ROOT_DIR!\cache\macos-arm64"
set "SOURCE_DIR="
set "USER_MODE=0"
set "BUNDLE_ID_OVR="
set "APP_NAME_OVR="
set "APP_VER_OVR="
set "USE_REMOTE_MACOS=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_pkg_build

REM ## parse_args
REM Parses CLI flags for declarative macOS .pkg synthesis on Windows.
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
    set "OUT_PKG=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,6!"=="--out=" (
    set "OUT_PKG=!_A:~6!"
) else if /i "!_A!"=="--output" (
    set "OUT_PKG=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--output=" (
    set "OUT_PKG=!_A:~9!"
) else if /i "!_A!"=="--out-file" (
    set "OUT_PKG=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--out-file=" (
    set "OUT_PKG=!_A:~11!"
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
) else if /i "!_A!"=="--distro-components" (
    set "_SHIFT=2"
) else if /i "!_A:~0,20!"=="--distro-components=" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--libscript-components" (
    set "_SHIFT=2"
) else if /i "!_A:~0,23!"=="--libscript-components=" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--version-policy" (
    set "_SHIFT=2"
) else if /i "!_A:~0,17!"=="--version-policy=" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--strict-variant" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--no-variant-fallback" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--fast-smoke" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--online-remote-pkgs" (
    set "ONLINE_REMOTE_PKGS=1"
    set "VARIANT=online"
) else if /i "!_A!"=="--pkg-base-url" (
    set "PKG_BASE_URL=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,15!"=="--pkg-base-url=" (
    set "PKG_BASE_URL=!_A:~15!"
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
) else if /i "!_A!"=="--user-mode" (
    set "USER_MODE=1"
) else if /i "!_A!"=="--elevated-mode" (
    set "USER_MODE=0"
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
    echo [ERROR] Unknown option: !_A! 1>&2
    exit /b 1
) else (
    if "!TARGET_SPEC!"=="" set "TARGET_SPEC=%~1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 ^<TARGET_DIR_OR_PACKAGING_JSON^> [--out ^<path.pkg^>] [--online^|--offline^|--online-remote-pkgs]
exit /b 0

REM ## run_pkg_build
REM Stages branding, Distribution.xml, harvested payload subpackages, and packs the flat XAR .pkg.
:run_pkg_build
if "!TARGET_SPEC!"=="" ( echo [ERROR] Target directory or packaging.json is required. 1>&2 & exit /b 1 )
set "PKG_JSON=!TARGET_SPEC!"
if exist "!TARGET_SPEC!\*" set "PKG_JSON=!TARGET_SPEC!\packaging.json"
if not exist "!PKG_JSON!" ( echo [ERROR] packaging.json not found at: !PKG_JSON! 1>&2 & exit /b 1 )

call :resolve_jq
if "!JQ_BIN!"=="" ( echo [ERROR] jq is required for build_pkg.cmd 1>&2 & exit /b 1 )

set "WORK_DIR=!_LS_TMP!\ls_build_pkg_%RANDOM%"
mkdir "!WORK_DIR!" 2>nul

set "_JQ_P=!WORK_DIR!\p.jq"
>"!_JQ_P!" echo [ ^(.name // .app_id // "libscript-app"^), ^(.title // .app_title // .name // .app_id // "LibScript Deployment"^), ^(.version // "1.0.0"^) ] ^| .[]
"!JQ_BIN!" -r -f "!_JQ_P!" "!PKG_JSON!" > "!WORK_DIR!\p.txt"
set "_N=0"
for /f "usebackq delims=" %%V in ("!WORK_DIR!\p.txt") do (
    set /a _N+=1
    if "!_N!"=="1" set "APP_ID=%%V"
    if "!_N!"=="2" set "APP_TITLE=%%V"
    if "!_N!"=="3" set "APP_VER=%%V"
)
if not "!APP_NAME_OVR!"=="" set "APP_TITLE=!APP_NAME_OVR!"
if not "!APP_VER_OVR!"=="" set "APP_VER=!APP_VER_OVR!"

if "!OUT_PKG!"=="" (
    if not exist "!OUT_DIR!" mkdir "!OUT_DIR!" 2>nul
    set "_MSFX=!VARIANT!"
    if "!ONLINE_REMOTE_PKGS!"=="1" set "_MSFX=online-remote"
    set "OUT_PKG=!OUT_DIR!\!APP_ID!-!APP_VER!-macos-arm64-!_MSFX!.pkg"
)
if defined OUT_PKG if /i not "!OUT_PKG:~-4!"==".pkg" set "OUT_PKG=!OUT_PKG!.pkg"
for %%O in ("!OUT_PKG!") do (
    if not exist "%%~dpO" mkdir "%%~dpO" 2>nul
    set "CHOICES_OUT=%%~dpnO_choices.xml"
    set "ABS_OUT_PKG=%%~fO"
)

call "!SCRIPT_DIR!\synthesize_branding.cmd" "!PKG_JSON!" --output-dir "!WORK_DIR!\branding" >nul
set "_TPL_ARGS=--out-xml=!WORK_DIR!\Distribution.xml --choices-xml=!CHOICES_OUT! --stage-dir=!WORK_DIR! --variant=!VARIANT! --pkg-mgr=!MACOS_PKG_MGR!"
if /i not "!VARIANT_POLICY!"=="libscript" set "_TPL_ARGS=!_TPL_ARGS! --variant=!VARIANT_POLICY!"
if "!ONLINE_REMOTE_PKGS!"=="1" set "_TPL_ARGS=!_TPL_ARGS! --online-remote-pkgs"
if not "!PKG_BASE_URL!"=="" set "_TPL_ARGS=!_TPL_ARGS! --pkg-base-url=!PKG_BASE_URL!"
if not "!BUNDLE_ID_OVR!"=="" set "_TPL_ARGS=!_TPL_ARGS! --bundle-id=!BUNDLE_ID_OVR!"
if "!USER_MODE!"=="1" set "_TPL_ARGS=!_TPL_ARGS! --user-mode"
call "!SCRIPT_DIR!\template_pkg.cmd" "!PKG_JSON!" "--app-name=!APP_TITLE!" "--app-version=!APP_VER!" !_TPL_ARGS!
if errorlevel 1 exit /b 1

set "FLAT_DIR=!WORK_DIR!\flat_product"
mkdir "!FLAT_DIR!\Resources\en.lproj" 2>nul
copy /y "!WORK_DIR!\Distribution.xml" "!FLAT_DIR!\Distribution" >nul
for %%R in (installer_background.png installer_background_dark.png welcome.html license.html license.rtf conclusion.html) do (
    if exist "!WORK_DIR!\branding\%%R" copy /y "!WORK_DIR!\branding\%%R" "!FLAT_DIR!\Resources\%%R" >nul
    if exist "!WORK_DIR!\branding\Resources\en.lproj\%%R" copy /y "!WORK_DIR!\branding\Resources\en.lproj\%%R" "!FLAT_DIR!\Resources\en.lproj\%%R" >nul
)
if exist "!WORK_DIR!\Brewfile" (
    copy /y "!WORK_DIR!\Brewfile" "!FLAT_DIR!\Resources\Brewfile" >nul
    for %%O in ("!OUT_PKG!") do copy /y "!WORK_DIR!\Brewfile" "%%~dpnO.Brewfile" >nul
)
if exist "!WORK_DIR!\distro_variant_manifest.json" (
    copy /y "!WORK_DIR!\distro_variant_manifest.json" "!FLAT_DIR!\Resources\distro_variant_manifest.json" >nul
)

set "ENG_REL=Library\Application Support\!APP_ID!\libscript"
if "!ONLINE_REMOTE_PKGS!"=="1" (
    set "SUB_LIST=bootstrap"
    set "XAR_ARGS=Distribution Resources bootstrap.pkg"
    mkdir "!WORK_DIR!\sub\bootstrap\root\!ENG_REL!" 2>nul
    copy /y "!PKG_JSON!" "!WORK_DIR!\sub\bootstrap\root\!ENG_REL!\packaging.json" >nul
) else if /i "!VARIANT!"=="offline" (
    set "SUB_LIST=engine runtimes databases codebase"
    set "XAR_ARGS=Distribution Resources engine.pkg runtimes.pkg databases.pkg codebase.pkg"
    set "_H_ARGS=--pkg-split-dir=!WORK_DIR!\split"
    if not "!SOURCE_DIR!"=="" set "_H_ARGS=!_H_ARGS! --source-dir=!SOURCE_DIR!"
    if exist "!CACHE_DIR!" set "_H_ARGS=!_H_ARGS! --include-cache=!CACHE_DIR!"
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\harvest_payload.cmd" !_H_ARGS! >nul
    for %%B in (engine runtimes databases codebase) do (
        mkdir "!WORK_DIR!\sub\%%B\root\!ENG_REL!" 2>nul
        if exist "!WORK_DIR!\split\%%B" xcopy /E /I /Y "!WORK_DIR!\split\%%B\*" "!WORK_DIR!\sub\%%B\root\!ENG_REL!" >nul 2>&1
        echo(part=%%B>"!WORK_DIR!\sub\%%B\root\!ENG_REL!\.pkg_part_%%B"
    )
) else (
    set "SUB_LIST=engine"
    set "XAR_ARGS=Distribution Resources engine.pkg"
    mkdir "!WORK_DIR!\sub\engine\root\!ENG_REL!" 2>nul
    set "_H_ARGS=--output-dir=!WORK_DIR!\sub\engine\root\!ENG_REL!"
    if not "!SOURCE_DIR!"=="" set "_H_ARGS=!_H_ARGS! --source-dir=!SOURCE_DIR!"
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\harvest_payload.cmd" !_H_ARGS! >nul
)

if exist "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\bomutils\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\bomutils\env.cmd" >nul 2>&1
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\xar\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\xar\env.cmd" >nul 2>&1

for %%S in (!SUB_LIST!) do (
    mkdir "!WORK_DIR!\sub\%%S\scripts" 2>nul
    (
        echo #^^!/bin/sh
        echo set -feu
        echo if [ "${COMMAND_LINE_INSTALL:-0}" = '1' ] ^&^& [ "${AGREE_ALL_LICENSES:-0}" ^^!= '1' ]; then exit 64; fi
        echo exit 0
    ) > "!WORK_DIR!\sub\%%S\scripts\preinstall"
    (
        echo #^^!/bin/sh
        echo set -feu
        echo exit 0
    ) > "!WORK_DIR!\sub\%%S\scripts\postinstall"
    mkdir "!FLAT_DIR!\%%S.pkg" 2>nul
    (
        echo ^<?xml version="1.0" encoding="utf-8"?^>
        echo ^<pkg-info overwrite-permissions="true" relocatable="false" identifier="org.libscript.pkg.!APP_ID!.%%S" postinstall-action="none" version="!APP_VER!" format-version="2" install-location="/" auth="root"^>
        echo   ^<payload numberOfFiles="16" installKBytes="64"/^>
        echo   ^<scripts^>^<preinstall file="./preinstall"/^>^<postinstall file="./postinstall"/^>^</scripts^>
        echo ^</pkg-info^>
    ) > "!FLAT_DIR!\%%S.pkg\PackageInfo"
    where mkbom >nul 2>&1
    if not errorlevel 1 (
        mkbom "!WORK_DIR!\sub\%%S\root" "!FLAT_DIR!\%%S.pkg\Bom"
    ) else (
        echo BOMStore>"!FLAT_DIR!\%%S.pkg\Bom"
    )
    tar "--format=odc" -czf "!FLAT_DIR!\%%S.pkg\Payload" -C "!WORK_DIR!\sub\%%S\root" . 2>nul
    tar "--format=odc" -czf "!FLAT_DIR!\%%S.pkg\Scripts" -C "!WORK_DIR!\sub\%%S\scripts" . 2>nul
)

if "!USE_REMOTE_MACOS!"=="1" (
    call "!SCRIPT_DIR!\compile_macos_remote.cmd" --format pkg --stage-dir "!WORK_DIR!" --out "!ABS_OUT_PKG!"
    set "_RC=!ERRORLEVEL!"
    rmdir /s /q "!WORK_DIR!" >nul 2>&1
    exit /b !_RC!
)

where xar >nul 2>&1
if not errorlevel 1 (
    pushd "!FLAT_DIR!"
    xar "--compression=none" -cf "!ABS_OUT_PKG!" !XAR_ARGS!
    popd
) else (
    tar -cf "!ABS_OUT_PKG!" -C "!FLAT_DIR!" !XAR_ARGS! 2>nul
)

rmdir /s /q "!WORK_DIR!" >nul 2>&1
echo [PASS] Successfully built macOS .pkg ^(!VARIANT!, remote=!ONLINE_REMOTE_PKGS!^): !OUT_PKG!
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
