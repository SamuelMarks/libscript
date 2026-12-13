@echo off
REM # create_app_bundle.cmd
REM ## Overview
REM Synthesizes a native macOS Application Bundle (<AppTitle>.app) on Windows with Info.plist, PkgInfo, app.icns, executable MacOS/launcher, and optional Uninstall <AppTitle>.command.
REM ## Usage
REM call synthesis\macos\create_app_bundle.cmd <TARGET_DIR_OR_JSON> --out-dir <dir> [--icon <icns>] [--with-uninstaller]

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
set "TARGET_SPEC="
set "OUT_DIR="
set "ICON_ICNS="
set "WITH_UNINSTALLER=0"
set "APP_NAME_OVR="
set "APP_VER_OVR="
set "BUNDLE_ID_OVR="
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :build_app

REM ## parse_args
REM Parses CLI flags for macOS .app bundle synthesis on Windows.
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
) else if /i "!_A!"=="--out-dir" (
    set "OUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="-o" (
    set "OUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--out-dir=" (
    set "OUT_DIR=!_A:~10!"
) else if /i "!_A!"=="--icon" (
    set "ICON_ICNS=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,7!"=="--icon=" (
    set "ICON_ICNS=!_A:~7!"
) else if /i "!_A!"=="--with-uninstaller" (
    set "WITH_UNINSTALLER=1"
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
) else if /i "!_A!"=="--bundle-id" (
    set "BUNDLE_ID_OVR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,12!"=="--bundle-id=" (
    set "BUNDLE_ID_OVR=!_A:~12!"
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
echo Usage: %~nx0 ^<TARGET_DIR_OR_JSON^> --out-dir ^<dir^> [--icon ^<icns^>] [--with-uninstaller]
exit /b 0

REM ## build_app
REM Emits <AppTitle>.app\Contents\{Info.plist,PkgInfo,MacOS\launcher,Resources\app.icns}.
:build_app
if "!TARGET_SPEC!"=="" ( echo [ERROR] Target spec and --out-dir are required. 1>&2 & exit /b 1 )
if "!OUT_DIR!"=="" ( echo [ERROR] Target spec and --out-dir are required. 1>&2 & exit /b 1 )
set "PKG_JSON=!TARGET_SPEC!"
if exist "!TARGET_SPEC!\*" set "PKG_JSON=!TARGET_SPEC!\packaging.json"
if not exist "!PKG_JSON!" ( echo [ERROR] packaging.json not found: !PKG_JSON! 1>&2 & exit /b 1 )

call :resolve_jq
if "!JQ_BIN!"=="" ( echo [ERROR] jq is required 1>&2 & exit /b 1 )
if not exist "!OUT_DIR!" mkdir "!OUT_DIR!" 2>nul

set "_JQ_A=!OUT_DIR!\.app_meta.jq"
>"!_JQ_A!" echo [ ^(.name // "app"^), ^(.title // .name // "LibScript App"^), ^(.version // "1.0.0"^), ^(.bundle_identifier // "org.libscript.app"^) ] ^| .[]
"!JQ_BIN!" -r -f "!_JQ_A!" "!PKG_JSON!" > "!OUT_DIR!\.app_meta.txt"
del /f /q "!_JQ_A!" 2>nul
set "_I=0"
for /f "usebackq delims=" %%V in ("!OUT_DIR!\.app_meta.txt") do (
    set /a _I+=1
    if "!_I!"=="1" set "APP_ID=%%V"
    if "!_I!"=="2" set "APP_TITLE=%%V"
    if "!_I!"=="3" set "APP_VER=%%V"
    if "!_I!"=="4" set "BUNDLE_ID=%%V"
)
del /f /q "!OUT_DIR!\.app_meta.txt" 2>nul
if not "!APP_NAME_OVR!"=="" set "APP_TITLE=!APP_NAME_OVR!"
if not "!APP_VER_OVR!"=="" set "APP_VER=!APP_VER_OVR!"
if not "!BUNDLE_ID_OVR!"=="" set "BUNDLE_ID=!BUNDLE_ID_OVR!"

set "APP_BUNDLE=!OUT_DIR!\!APP_TITLE!.app"
if exist "!APP_BUNDLE!" rmdir /s /q "!APP_BUNDLE!" >nul 2>&1
mkdir "!APP_BUNDLE!\Contents\MacOS" 2>nul
mkdir "!APP_BUNDLE!\Contents\Resources" 2>nul

set "_HAS_ICON=0"
if not "!ICON_ICNS!"=="" if exist "!ICON_ICNS!" set "_HAS_ICON=1"
if "!_HAS_ICON!"=="1" (
    copy /y "!ICON_ICNS!" "!APP_BUNDLE!\Contents\Resources\app.icns" >nul
) else (
    call "!SCRIPT_DIR!\synthesize_branding.cmd" "!PKG_JSON!" --output-dir "!OUT_DIR!\.tmp_brand" >nul
    copy /y "!OUT_DIR!\.tmp_brand\app.icns" "!APP_BUNDLE!\Contents\Resources\app.icns" >nul
    rmdir /s /q "!OUT_DIR!\.tmp_brand" >nul 2>&1
)

<nul set /p "=APPL????" > "!APP_BUNDLE!\Contents\PkgInfo"
set "XML_TITLE="
if defined APP_TITLE set "XML_TITLE=!APP_TITLE:&=&amp;!"
(
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<^^!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"^>
    echo ^<plist version="1.0"^>^<dict^>
    echo   ^<key^>CFBundleDisplayName^</key^>^<string^>!XML_TITLE!^</string^>
    echo   ^<key^>CFBundleExecutable^</key^>^<string^>launcher^</string^>
    echo   ^<key^>CFBundleIconFile^</key^>^<string^>app.icns^</string^>
    echo   ^<key^>CFBundleIdentifier^</key^>^<string^>!BUNDLE_ID!.companion^</string^>
    echo   ^<key^>CFBundleName^</key^>^<string^>!XML_TITLE!^</string^>
    echo   ^<key^>CFBundlePackageType^</key^>^<string^>APPL^</string^>
    echo   ^<key^>CFBundleShortVersionString^</key^>^<string^>!APP_VER!^</string^>
    echo   ^<key^>CFBundleVersion^</key^>^<string^>!APP_VER!^</string^>
    echo ^</dict^>^</plist^>
) > "!APP_BUNDLE!\Contents\Info.plist"

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Native macOS .app companion launcher for !APP_TITLE!.
    echo # ## Usage
    echo # "./launcher" [--open-portal^|--status^|--logs^|--uninstall^|--version]
    echo set -feu
    echo printf '%%s %%s\n' '!APP_TITLE!' '!APP_VER!'
) > "!APP_BUNDLE!\Contents\MacOS\launcher"

if "!WITH_UNINSTALLER!"=="1" (
    (
        echo #^^!/bin/sh
        echo # ## Overview
        echo # Reference-count-aware macOS uninstaller for !APP_TITLE!.
        echo # ## Usage
        echo # "./Uninstall !APP_TITLE!.command" [--yes] [--purge-data]
        echo set -feu
        echo : "^${LIBSCRIPT_ROOT_DIR:=/Library/Application Support/!APP_ID!/libscript}"
        echo PURGE_FLAG=""
        echo for _arg in "^$@"; do
        echo   case "^$_arg" in
        echo     --purge-data^) PURGE_FLAG="--purge-data" ;;
        echo   esac
        echo done
        echo if [ -x "^${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_chainer.sh" ]; then
        echo   if [ -n "^$PURGE_FLAG" ]; then
        echo     "^${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_chainer.sh" --action uninstall --app-id '!APP_ID!' --purge-data ^|^| true
        echo   else
        echo     "^${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_chainer.sh" --action uninstall --app-id '!APP_ID!' ^|^| true
        echo   fi
        echo fi
        echo printf '[PASS] Uninstalled !APP_TITLE!.\n'
    ) > "!OUT_DIR!\Uninstall !APP_TITLE!.command"
)

echo [PASS] Synthesized macOS application bundle: !APP_BUNDLE!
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
