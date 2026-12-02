@echo off
:: # template_component_pkg.cmd
:: ## Overview
:: Generates the staging tree (root/, scripts/, PackageInfo, Distribution.xml, LaunchDaemon plist) on Windows for a standalone modular LibScript macOS component .pkg installer.
:: ## Usage
:: call synthesis\macos\template_component_pkg.cmd --component <name> --version <ver> --variant <online|offline> --stage-dir <dir> [--offline-source <dir>]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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
set "COMPONENT="
set "VERSION=1.0.0"
set "VARIANT=online"
set "STAGE_DIR="
set "OFFLINE_SOURCE="
set "REGISTRY_PATH=!SCRIPT_DIR!\pkg_receipt_registry.json"
goto :parse_args

:: ## parse_args
:: Parses CLI flags for standalone component .pkg template synthesis on Windows.
:parse_args
if "%~1"=="" goto :generate_stage
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="--component" ( set "COMPONENT=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,12!"=="--component=" ( set "COMPONENT=!_A:~12!" & shift & goto :parse_args )
if /i "!_A!"=="--version" ( set "VERSION=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--version=" ( set "VERSION=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--variant" ( set "VARIANT=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--variant=" ( set "VARIANT=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--stage-dir" ( set "STAGE_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,12!"=="--stage-dir=" ( set "STAGE_DIR=!_A:~12!" & shift & goto :parse_args )
if /i "!_A!"=="--offline-source" ( set "OFFLINE_SOURCE=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,17!"=="--offline-source=" ( set "OFFLINE_SOURCE=!_A:~17!" & shift & goto :parse_args )
echo [ERROR] Unknown option: !_A! 1>&2
exit /b 1

:: ## show_help
:: Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 --component ^<name^> --version ^<ver^> --variant ^<online^|offline^> --stage-dir ^<dir^> [--offline-source ^<dir^>]
exit /b 0

:: ## generate_stage
:: Emits root/, scripts/, PackageInfo, and Distribution.xml into STAGE_DIR.
:generate_stage
if "!COMPONENT!"=="" (
    echo [ERROR] --component and --stage-dir are required. 1>&2
    exit /b 1
)
if "!STAGE_DIR!"=="" (
    echo [ERROR] --component and --stage-dir are required. 1>&2
    exit /b 1
)
call :resolve_jq
if "!JQ_BIN!"=="" (
    echo [ERROR] jq is required for template_component_pkg.cmd 1>&2
    exit /b 1
)

if exist "!STAGE_DIR!" rmdir /s /q "!STAGE_DIR!" >nul 2>&1
if not exist "!STAGE_DIR!\scripts" mkdir "!STAGE_DIR!\scripts"
if not exist "!STAGE_DIR!\Resources\en.lproj" mkdir "!STAGE_DIR!\Resources\en.lproj"

set "JQ_META=!STAGE_DIR!\meta.jq"
(
    echo [
    echo   ^(.components[$c].pkg_identifier // ^("org.libscript.component." + $c^)^),
    echo   ^(.components[$c].title // $c^),
    echo   ^(.components[$c].category // "runtimes"^),
    echo   ^(.components[$c].launchd_label // "NONE"^),
    echo   ^(.components[$c].install_prefix // ^("/Library/LibScript/" + $c^)^),
    echo   ^(.components[$c].data_dir // "NONE"^)
    echo ] ^| .[]
) > "!JQ_META!"

set "_META_OUT=!STAGE_DIR!\meta.txt"
"!JQ_BIN!" -r --arg c "!COMPONENT!" -f "!JQ_META!" "!REGISTRY_PATH!" > "!_META_OUT!"
del /f /q "!JQ_META!" 2>nul

set "_M=0"
for /f "usebackq delims=" %%V in ("!_META_OUT!") do (
    set /a _M+=1
    if "!_M!"=="1" set "PKG_ID=%%V"
    if "!_M!"=="2" set "TITLE=%%V"
    if "!_M!"=="3" set "CATEGORY=%%V"
    if "!_M!"=="4" set "LAUNCHD_LABEL=%%V"
    if "!_M!"=="5" set "INSTALL_PREFIX=%%V"
    if "!_M!"=="6" set "DATA_DIR=%%V"
)
del /f /q "!_META_OUT!" 2>nul

set "REL_WIN=!INSTALL_PREFIX:/=\!"
if "!REL_WIN:~0,1!"=="\" set "REL_WIN=!REL_WIN:~1!"
mkdir "!STAGE_DIR!\root\!REL_WIN!\bin" 2>nul
mkdir "!STAGE_DIR!\root\!REL_WIN!\etc" 2>nul

(
    echo {"component":"!COMPONENT!","version":"!VERSION!","variant":"!VARIANT!","pkg_identifier":"!PKG_ID!","install_prefix":"!INSTALL_PREFIX!"}
) > "!STAGE_DIR!\root\!REL_WIN!\etc\component_receipt.json"

if /i "!VARIANT!"=="offline" if not "!OFFLINE_SOURCE!"=="" if exist "!OFFLINE_SOURCE!\!CATEGORY!" (
    mkdir "!STAGE_DIR!\root\!REL_WIN!\cache\!CATEGORY!" 2>nul
    for %%F in ("!OFFLINE_SOURCE!\!CATEGORY!\*!COMPONENT!*") do (
        if exist "%%~fF" if /i not "%%~xF"==".pruned" copy /y "%%~fF" "!STAGE_DIR!\root\!REL_WIN!\cache\!CATEGORY!\" >nul
    )
)

(
    echo #^^!/bin/sh
    echo set -feu
    echo printf '%%s %%s ^(%%s^)\n' '!COMPONENT!' '!VERSION!' '!VARIANT!'
) > "!STAGE_DIR!\root\!REL_WIN!\bin\libscript-!COMPONENT!-ctl"

if /i not "!LAUNCHD_LABEL!"=="NONE" (
    mkdir "!STAGE_DIR!\root\Library\LaunchDaemons" 2>nul
    (
        echo ^<?xml version="1.0" encoding="UTF-8"?^>
        echo ^<^^!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"^>
        echo ^<plist version="1.0"^>^<dict^>
        echo   ^<key^>Label^</key^>^<string^>!LAUNCHD_LABEL!^</string^>
        echo   ^<key^>ProgramArguments^</key^>^<array^>^<string^>!INSTALL_PREFIX!/bin/libscript-!COMPONENT!-ctl^</string^>^<string^>status^</string^>^</array^>
        echo   ^<key^>RunAtLoad^</key^>^<true/^>
        echo ^</dict^>^</plist^>
    ) > "!STAGE_DIR!\root\Library\LaunchDaemons\!LAUNCHD_LABEL!.plist"
)

(
    echo #^^!/bin/sh
    echo set -feu
    echo TARGET_VOL="${3:-/}"
    echo mkdir -p "${TARGET_VOL%%/}/Library/Logs/LibScript" 2^>/dev/null ^|^| true
    echo exit 0
) > "!STAGE_DIR!\scripts\preinstall"

(
    echo #^^!/bin/sh
    echo set -feu
    echo TARGET_VOL="${3:-/}"
    echo STATE_ROOT="${LIBSCRIPT_STATE_ROOT:-${TARGET_VOL%%/}/Library/Application Support/LibScript}"
    echo mkdir -p "${STATE_ROOT}/receipts/!COMPONENT!" 2^>/dev/null ^|^| true
    echo printf 'version=!VERSION!\nvariant=!VARIANT!\npkg_id=!PKG_ID!\n' ^> "${STATE_ROOT}/receipts/!COMPONENT!/${LIBSCRIPT_CALLER_APP_ID:-standalone}.ref"
    echo exit 0
) > "!STAGE_DIR!\scripts\postinstall"

(
    echo ^<?xml version="1.0" encoding="utf-8"?^>
    echo ^<pkg-info overwrite-permissions="true" relocatable="false" identifier="!PKG_ID!" postinstall-action="none" version="!VERSION!" format-version="2" install-location="/" auth="root"^>
    echo   ^<payload numberOfFiles="8" installKBytes="16"/^>
    echo   ^<scripts^>^<preinstall file="./preinstall"/^>^<postinstall file="./postinstall"/^>^</scripts^>
    echo ^</pkg-info^>
) > "!STAGE_DIR!\PackageInfo"

set "XML_TITLE=!TITLE:&=&amp;!"
set "XML_TITLE=!XML_TITLE:<=&lt;!"
set "XML_TITLE=!XML_TITLE:>=&gt;!"
(
    echo ^<?xml version="1.0" encoding="utf-8"?^>
    echo ^<installer-gui-script minSpecVersion="2"^>
    echo   ^<title^>!XML_TITLE! ^(!VERSION!^)^</title^>
    echo   ^<options customize="allow" require-scripts="true" rootVolumeOnly="true" hostArchitectures="x86_64,arm64"/^>
    echo   ^<domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/^>
    echo   ^<choices-outline^>^<line choice="choice_!COMPONENT!"/^>^</choices-outline^>
    echo   ^<choice id="choice_!COMPONENT!" visible="true" title="!XML_TITLE!"^>^<pkg-ref id="!PKG_ID!"/^>^</choice^>
    echo   ^<pkg-ref id="!PKG_ID!" version="!VERSION!" installKBytes="16" auth="Root"^>#!COMPONENT!-inner.pkg^</pkg-ref^>
    echo ^</installer-gui-script^>
) > "!STAGE_DIR!\Distribution.xml"

echo [PASS] Staged standalone component .pkg tree for !COMPONENT! ^(!VERSION!, !VARIANT!^) at !STAGE_DIR!
exit /b 0

:: ## resolve_jq
:: Locates or bootstraps jq.exe via LibScript component isolation.
:resolve_jq
set "JQ_BIN="
for /f "delims=" %%P in ('where jq.exe 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if "!JQ_BIN!"=="" for /f "delims=" %%P in ('where jq 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if not "!JQ_BIN!"=="" exit /b 0
set "_LS_H=%LIBSCRIPT_HOME%"
if "!_LS_H!"=="" set "_LS_H=%USERPROFILE%\.libscript"
if exist "!_LS_H!\jq\default\bin\jq.exe" set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
exit /b 0
