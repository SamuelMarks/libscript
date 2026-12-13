@echo off
REM # template_pkg.cmd
REM ## Overview
REM Generates Apple Distribution.xml, normalized macOS directory mappings, and companion <out>_choices.xml (ChoiceChangesXML) on Windows from packaging.json for online, online-remote-pkgs, and 4-subpackage offline macOS .pkg installers.
REM ## Usage
REM call synthesis\macos\template_pkg.cmd <TARGET_DIR_OR_JSON> --out-xml <Distribution.xml> [--choices-xml <choices.xml>] [OPTIONS]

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
if "!LIBSCRIPT_DISTRO_COMPONENTS!"=="" set "LIBSCRIPT_DISTRO_COMPONENTS="
if "!LIBSCRIPT_LIBSCRIPT_COMPONENTS!"=="" set "LIBSCRIPT_LIBSCRIPT_COMPONENTS="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "TARGET_SPEC="
set "OUT_XML="
set "CHOICES_XML="
set "STAGE_DIR="
set "VARIANT=online"
set "VARIANT_POLICY=libscript"
if not "!LIBSCRIPT_VARIANT!"=="" set "VARIANT_POLICY=!LIBSCRIPT_VARIANT!"
set "MACOS_PKG_MGR=brew"
if not "!LIBSCRIPT_PKG_MGR!"=="" set "MACOS_PKG_MGR=!LIBSCRIPT_PKG_MGR!"
set "ONLINE_REMOTE_PKGS=0"
set "PKG_BASE_URL="
set "BUNDLE_ID_OVR="
set "APP_NAME_OVR="
set "APP_VER_OVR="
set "USER_MODE=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_template

REM ## parse_args
REM Parses CLI flags for Distribution.xml & ChoiceChangesXML synthesis on Windows.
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
) else if /i "!_A!"=="--out-xml" (
    set "OUT_XML=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--out-xml=" (
    set "OUT_XML=!_A:~10!"
) else if /i "!_A!"=="--out" (
    set "OUT_XML=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="-o" (
    set "OUT_XML=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,6!"=="--out=" (
    set "OUT_XML=!_A:~6!"
) else if /i "!_A!"=="--choices-xml" (
    set "CHOICES_XML=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,14!"=="--choices-xml=" (
    set "CHOICES_XML=!_A:~14!"
) else if /i "!_A!"=="--stage-dir" (
    set "STAGE_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,12!"=="--stage-dir=" (
    set "STAGE_DIR=!_A:~12!"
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
    set "LIBSCRIPT_DISTRO_COMPONENTS=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,20!"=="--distro-components=" (
    set "LIBSCRIPT_DISTRO_COMPONENTS=!_A:~20!"
) else if /i "!_A!"=="--libscript-components" (
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,23!"=="--libscript-components=" (
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!_A:~23!"
) else if /i "!_A!"=="--version-policy" (
    set "_SHIFT=2"
) else if /i "!_A:~0,17!"=="--version-policy=" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--strict-variant" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--no-variant-fallback" (
    set "_SHIFT=1"
) else if /i "!_A!"=="--online" (
    set "VARIANT=online"
) else if /i "!_A!"=="--offline" (
    set "VARIANT=offline"
    set "ONLINE_REMOTE_PKGS=0"
) else if /i "!_A!"=="--online-remote-pkgs" (
    set "ONLINE_REMOTE_PKGS=1"
    set "VARIANT=online"
) else if /i "!_A!"=="--pkg-base-url" (
    set "PKG_BASE_URL=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,15!"=="--pkg-base-url=" (
    set "PKG_BASE_URL=!_A:~15!"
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
) else if /i "!_A!"=="--user-mode" (
    set "USER_MODE=1"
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
echo Usage: %~nx0 ^<TARGET_DIR_OR_JSON^> --out-xml ^<Distribution.xml^> [--choices-xml ^<choices.xml^>] [OPTIONS]
exit /b 0

REM ## run_template
REM Extracts packaging.json properties via jq and writes Distribution.xml + ChoiceChangesXML.
:run_template
if "!TARGET_SPEC!"=="" ( echo [ERROR] Target and --out-xml are required. 1>&2 & exit /b 1 )
if "!OUT_XML!"=="" ( echo [ERROR] Target and --out-xml are required. 1>&2 & exit /b 1 )

set "PKG_JSON=!TARGET_SPEC!"
if exist "!TARGET_SPEC!\*" set "PKG_JSON=!TARGET_SPEC!\packaging.json"
if not exist "!PKG_JSON!" (
    echo [ERROR] packaging.json not found at: !PKG_JSON! 1>&2
    exit /b 1
)
call :resolve_jq
if "!JQ_BIN!"=="" ( echo [ERROR] jq is required for template_pkg.cmd 1>&2 & exit /b 1 )

for %%O in ("!OUT_XML!") do (
    if not exist "%%~dpO" mkdir "%%~dpO" 2>nul
    if "!STAGE_DIR!"=="" set "STAGE_DIR=%%~dpO"
    if "!CHOICES_XML!"=="" set "CHOICES_XML=%%~dpnO_choices.xml"
)
if not exist "!STAGE_DIR!" mkdir "!STAGE_DIR!" 2>nul

set "TMP_W=!_LS_TMP!\ls_tpl_pkg_%RANDOM%"
if not exist "!TMP_W!" mkdir "!TMP_W!" 2>nul
set "JQ_EXT=!TMP_W!\ext.jq"
(
    echo [
    echo   ^(.name // .app_id // "libscript-app"^),
    echo   ^(.title // .app_title // .name // .app_id // "LibScript Deployment"^),
    echo   ^(.version // "1.0.0"^),
    echo   ^(.bundle_identifier // .macos_bundle_id // ""^),
    echo   ^(.online_remote_pkg_base_url // "https://releases.libscript.org/macos/pkg"^),
    echo   ^(.topology // "standalone"^),
    echo   ^(.directories.macos_app_default // .directories.app_default // "/Library/LibScript/[ProductName]"^),
    echo   ^(.directories.macos_data_default // .directories.data_default // "/Library/Application Support/[ProductName]/data"^)
    echo ] ^| .[]
) > "!JQ_EXT!"
"!JQ_BIN!" -r -f "!JQ_EXT!" "!PKG_JSON!" > "!TMP_W!\vals.txt"

set "APP_ID=libscript-app"
set "APP_TITLE=LibScript Deployment"
set "APP_VER=1.0.0"
set "BUNDLE_ID="
set "TOPOLOGY=standalone"
set "RAW_APP_DIR=/Library/LibScript/[ProductName]"
set "RAW_DATA_DIR=/Library/Application Support/[ProductName]/data"
set "_I=0"
for /f "usebackq delims=" %%V in ("!TMP_W!\vals.txt") do (
    set /a _I+=1
    if "!_I!"=="1" set "APP_ID=%%V"
    if "!_I!"=="2" set "APP_TITLE=%%V"
    if "!_I!"=="3" set "APP_VER=%%V"
    if "!_I!"=="4" set "BUNDLE_ID=%%V"
    if "!_I!"=="5" if "!PKG_BASE_URL!"=="" set "PKG_BASE_URL=%%V"
    if "!_I!"=="6" set "TOPOLOGY=%%V"
    if "!_I!"=="7" set "RAW_APP_DIR=%%V"
    if "!_I!"=="8" set "RAW_DATA_DIR=%%V"
)
if not "!APP_NAME_OVR!"=="" set "APP_TITLE=!APP_NAME_OVR!"
if not "!APP_VER_OVR!"=="" set "APP_VER=!APP_VER_OVR!"
if not "!BUNDLE_ID_OVR!"=="" set "BUNDLE_ID=!BUNDLE_ID_OVR!"
if "!BUNDLE_ID!"=="" set "BUNDLE_ID=org.libscript.pkg.!APP_ID!"

set "MACOS_APP_DIR=/Library/LibScript/!APP_ID!"
if defined RAW_APP_DIR set "MACOS_APP_DIR=!RAW_APP_DIR:[ProgramFiles64Folder]=/Library/LibScript/!"
if defined MACOS_APP_DIR set "MACOS_APP_DIR=!MACOS_APP_DIR:[ProgramFilesFolder]=/Library/LibScript/!"
if defined MACOS_APP_DIR set "MACOS_APP_DIR=!MACOS_APP_DIR:[ProductName]=%APP_ID%!"
if defined MACOS_APP_DIR set "MACOS_APP_DIR=!MACOS_APP_DIR:\=/!"
if defined MACOS_APP_DIR set "MACOS_APP_DIR=!MACOS_APP_DIR://=/!"

set "MACOS_DATA_DIR=/Library/Application Support/!APP_ID!/data"
if defined RAW_DATA_DIR set "MACOS_DATA_DIR=!RAW_DATA_DIR:[CommonAppDataFolder]=/Library/Application Support/!"
if defined MACOS_DATA_DIR set "MACOS_DATA_DIR=!MACOS_DATA_DIR:[ProductName]=%APP_ID%!"
if defined MACOS_DATA_DIR set "MACOS_DATA_DIR=!MACOS_DATA_DIR:\=/!"
if defined MACOS_DATA_DIR set "MACOS_DATA_DIR=!MACOS_DATA_DIR://=/!"

set "MACOS_LOGS_DIR=/Library/Logs/!APP_ID!"
set "ROOT_VOL_BOOL=true"
set "USER_HOME_BOOL=false"
set "AUTH_ATTR=Root"
if "!USER_MODE!"=="1" (
    set "MACOS_APP_DIR=/Users/Shared/LibScript/!APP_ID!"
    set "MACOS_DATA_DIR=/Users/Shared/LibScript/!APP_ID!/data"
    set "MACOS_LOGS_DIR=/Users/Shared/LibScript/!APP_ID!/logs"
    set "ROOT_VOL_BOOL=false"
    set "USER_HOME_BOOL=true"
    set "AUTH_ATTR=None"
)

set "XML_TITLE="
if defined APP_TITLE set "XML_TITLE=!APP_TITLE:&=&amp;!"
if defined XML_TITLE set "XML_TITLE=!XML_TITLE:<=&lt;!"
if defined XML_TITLE set "XML_TITLE=!XML_TITLE:>=&gt;!"

(
    echo APP_ID='!APP_ID!'
    echo BUNDLE_ID='!BUNDLE_ID!'
    echo TOPOLOGY='!TOPOLOGY!'
    echo MACOS_APP_DIR='!MACOS_APP_DIR!'
    echo MACOS_DATA_DIR='!MACOS_DATA_DIR!'
    echo MACOS_LOGS_DIR='!MACOS_LOGS_DIR!'
    echo VARIANT_POLICY='!VARIANT_POLICY!'
    echo MACOS_PKG_MGR='!MACOS_PKG_MGR!'
) > "!STAGE_DIR!\directories.env"

set "_EMIT_DISTRO=0"
if /i not "!VARIANT_POLICY!"=="libscript" set "_EMIT_DISTRO=1"
if not "!LIBSCRIPT_DISTRO_COMPONENTS!"=="" set "_EMIT_DISTRO=1"
if "!_EMIT_DISTRO!"=="1" (
    set "JQ_BF=!TMP_W!\bf.jq"
    (
        echo ^([.chained_packages[]? ^| ^(.id // .component^)]^) as $cs
        echo ^| {
        echo     app_id: "!APP_ID!",
        echo     version: "!APP_VER!",
        echo     variant_policy: "!VARIANT_POLICY!",
        echo     pkg_mgr: "!MACOS_PKG_MGR!",
        echo     distro_components: ^(if ^($dc == "" ^| not^) then ^($dc ^| split^(","^)^) else $cs end^),
        echo     libscript_components: ^(if ^($lc == "" ^| not^) then ^($lc ^| split^(","^)^) else [] end^),
        echo     brew_formulas: ^(if ^($dc == "" ^| not^) then ^($dc ^| split^(","^)^) else $cs end^)
        echo   }
    ) > "!JQ_BF!"
    "!JQ_BIN!" --arg dc "!LIBSCRIPT_DISTRO_COMPONENTS!" --arg lc "!LIBSCRIPT_LIBSCRIPT_COMPONENTS!" -f "!JQ_BF!" "!PKG_JSON!" > "!STAGE_DIR!\distro_variant_manifest.json"
    (
        echo # Deterministic companion Brewfile synthesized by LibScript
        echo # stack: !APP_ID! ^(!APP_VER!^) ^| variant_policy: !VARIANT_POLICY! ^| pkg_mgr: !MACOS_PKG_MGR!
        for /f "usebackq delims=" %%B in (`"!JQ_BIN!" -r ".chained_packages[]? | (.id // .component)" "!PKG_JSON!" 2^>nul`) do (
            echo brew "%%B"
        )
    ) > "!STAGE_DIR!\Brewfile"
)

(
    echo ^<?xml version="1.0" encoding="utf-8"?^>
    echo ^<installer-gui-script minSpecVersion="2"^>
    echo   ^<title^>!XML_TITLE! ^(!APP_VER!^)^</title^>
    echo   ^<options customize="allow" require-scripts="true" rootVolumeOnly="!ROOT_VOL_BOOL!" hostArchitectures="x86_64,arm64"/^>
    echo   ^<domains enable_anywhere="false" enable_currentUserHome="!USER_HOME_BOOL!" enable_localSystem="true"/^>
    echo   ^<background file="installer_background.png" alignment="bottomleft" scaling="tofit"/^>
    echo   ^<background-darkAqua file="installer_background_dark.png" alignment="bottomleft" scaling="tofit"/^>
    echo   ^<welcome file="welcome.html" mime-type="text/html"/^>
    echo   ^<license file="license.html" mime-type="text/html"/^>
    echo   ^<conclusion file="conclusion.html" mime-type="text/html"/^>
    echo   ^<script^>^<^^![CDATA[
    echo var LS_TOPOLOGY = '!TOPOLOGY!';
    echo function ls_should_install_local_db^(^) { return ^(typeof system === 'undefined' ^|^| ^!system.env ^|^| system.env['USER_DB_STRATEGY'] !== 'remote'^); }
    echo ]]^>^</script^>
    if "!ONLINE_REMOTE_PKGS!"=="1" (
        echo   ^<choices-outline^>^<line choice="choice_bootstrap"/^>^<line choice="choice_remote_runtime"/^>^</choices-outline^>
        echo   ^<choice id="choice_bootstrap" visible="true" enabled="false" selected="true" title="!XML_TITLE! Bootstrap"^>^<pkg-ref id="!BUNDLE_ID!.bootstrap"/^>^</choice^>
        echo   ^<choice id="choice_remote_runtime" visible="true" selected="true" title="Remote Runtime Stream"^>^<pkg-ref id="org.libscript.component.python"/^>^</choice^>
        echo   ^<pkg-ref id="!BUNDLE_ID!.bootstrap" version="!APP_VER!" installKBytes="64" auth="!AUTH_ATTR!"^>#bootstrap.pkg^</pkg-ref^>
        echo   ^<pkg-ref id="org.libscript.component.python" version="!APP_VER!" installKBytes="20480" archiveKBytes="8192" auth="!AUTH_ATTR!"^>!PKG_BASE_URL!/libscript-python-!APP_VER!-online.pkg^</pkg-ref^>
    ) else if /i "!VARIANT!"=="offline" (
        echo   ^<choices-outline^>^<line choice="choice_engine"/^>^<line choice="choice_runtimes"/^>^<line choice="choice_databases"/^>^<line choice="choice_codebase"/^>^</choices-outline^>
        echo   ^<choice id="choice_engine" visible="true" enabled="false" selected="true" title="Core Engine"^>^<pkg-ref id="!BUNDLE_ID!.engine"/^>^</choice^>
        echo   ^<choice id="choice_runtimes" visible="true" selected="true" title="Air-Gapped Runtimes"^>^<pkg-ref id="!BUNDLE_ID!.runtimes"/^>^</choice^>
        echo   ^<choice id="choice_databases" visible="true" selected="true" title="Air-Gapped Databases"^>^<pkg-ref id="!BUNDLE_ID!.databases"/^>^</choice^>
        echo   ^<choice id="choice_codebase" visible="true" enabled="false" selected="true" title="Codebase"^>^<pkg-ref id="!BUNDLE_ID!.codebase"/^>^</choice^>
        echo   ^<pkg-ref id="!BUNDLE_ID!.engine" version="!APP_VER!" installKBytes="4096" auth="!AUTH_ATTR!"^>#engine.pkg^</pkg-ref^>
        echo   ^<pkg-ref id="!BUNDLE_ID!.runtimes" version="!APP_VER!" installKBytes="4096" auth="!AUTH_ATTR!"^>#runtimes.pkg^</pkg-ref^>
        echo   ^<pkg-ref id="!BUNDLE_ID!.databases" version="!APP_VER!" installKBytes="4096" auth="!AUTH_ATTR!"^>#databases.pkg^</pkg-ref^>
        echo   ^<pkg-ref id="!BUNDLE_ID!.codebase" version="!APP_VER!" installKBytes="4096" auth="!AUTH_ATTR!"^>#codebase.pkg^</pkg-ref^>
    ) else (
        echo   ^<choices-outline^>^<line choice="choice_engine"/^>^</choices-outline^>
        echo   ^<choice id="choice_engine" visible="true" enabled="false" selected="true" title="!XML_TITLE! Core Engine"^>^<pkg-ref id="!BUNDLE_ID!.engine"/^>^</choice^>
        echo   ^<pkg-ref id="!BUNDLE_ID!.engine" version="!APP_VER!" installKBytes="4096" auth="!AUTH_ATTR!"^>#engine.pkg^</pkg-ref^>
    )
    echo ^</installer-gui-script^>
) > "!OUT_XML!"

(
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<^^!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"^>
    echo ^<plist version="1.0"^>^<array^>
    echo   ^<dict^>^<key^>attributeSetting^</key^>^<integer^>1^</integer^>^<key^>choiceAttribute^</key^>^<string^>selected^</string^>^<key^>choiceIdentifier^</key^>^<string^>choice_engine^</string^>^</dict^>
    echo ^</array^>^</plist^>
) > "!CHOICES_XML!"

rmdir /s /q "!TMP_W!" >nul 2>&1
echo [PASS] Generated Distribution.xml ^(!VARIANT!, remote=!ONLINE_REMOTE_PKGS!^) -^> !OUT_XML!
echo [PASS] Generated ChoiceChangesXML -^> !CHOICES_XML!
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
