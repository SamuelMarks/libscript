@echo off
:: # template_dmg.cmd
:: ## Overview
:: Generates declarative .dmg staging manifests and AppleScript Finder window geometry scripts on Windows from packaging.json.
:: ## Usage
:: call synthesis\macos\template_dmg.cmd <TARGET_DIR_OR_JSON> --stage-dir <dir> [--dmg-layout <pkg-suite|app-dragdrop>] [--volname <name>]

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
set "TARGET_SPEC="
set "STAGE_DIR="
set "DMG_LAYOUT=pkg-suite"
set "VOLNAME="
goto :parse_args

:: ## parse_args
:: Parses CLI flags for .dmg template synthesis on Windows.
:parse_args
if "%~1"=="" goto :emit_dmg_tpl
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="--stage-dir" ( set "STAGE_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,12!"=="--stage-dir=" ( set "STAGE_DIR=!_A:~12!" & shift & goto :parse_args )
if /i "!_A!"=="--dmg-layout" ( set "DMG_LAYOUT=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,13!"=="--dmg-layout=" ( set "DMG_LAYOUT=!_A:~13!" & shift & goto :parse_args )
if /i "!_A!"=="--volname" ( set "VOLNAME=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--volname=" ( set "VOLNAME=!_A:~10!" & shift & goto :parse_args )
if "!_A:~0,1!"=="-" ( shift & goto :parse_args )
if "!TARGET_SPEC!"=="" set "TARGET_SPEC=%~1"
shift
goto :parse_args

:: ## show_help
:: Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 ^<TARGET_DIR_OR_JSON^> --stage-dir ^<dir^> [--dmg-layout ^<pkg-suite^|app-dragdrop^>]
exit /b 0

:: ## emit_dmg_tpl
:: Writes dmg_manifest.json and finder_layout.applescript into STAGE_DIR.
:emit_dmg_tpl
if "!TARGET_SPEC!"=="" ( echo [ERROR] Target spec and --stage-dir are required. 1>&2 & exit /b 1 )
if "!STAGE_DIR!"=="" ( echo [ERROR] Target spec and --stage-dir are required. 1>&2 & exit /b 1 )
if not exist "!STAGE_DIR!" mkdir "!STAGE_DIR!" 2>nul
if "!VOLNAME!"=="" set "VOLNAME=LibScript Installer"

(
    echo {"volume_name":"!VOLNAME!","layout":"!DMG_LAYOUT!","filesystem":"HFS+","format":"UDZO","window_bounds":"100, 100, 700, 500","icon_size":96}
) > "!STAGE_DIR!\dmg_manifest.json"

(
    echo tell application "Finder"
    echo   tell disk "!VOLNAME!"
    echo     open
    echo     set current view of container window to icon view
    echo   end tell
    echo end tell
) > "!STAGE_DIR!\finder_layout.applescript"

echo [PASS] Generated .dmg layout manifest and AppleScript in !STAGE_DIR!
exit /b 0
