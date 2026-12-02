@echo off
:: # launch_browser_macos.cmd
:: ## Overview
:: Windows Batch companion for macOS .webloc XML plist shortcut generation during cross-platform .dmg/.pkg staging.
:: ## Usage
:: call synthesis\macos\launch_browser_macos.cmd --app-title <title> --url <url> [--shortcut-dir <dir>] [--headless]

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
set "APP_TITLE=LibScript Portal"
set "TARGET_URL=http://localhost:8000/"
set "SHORTCUT_DIR=%TEMP%"
goto :parse_args

:: ## parse_args
:: Parses CLI flags for cross-OS .webloc shortcut generation.
:parse_args
if "%~1"=="" goto :emit_webloc
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="--app-title" ( set "APP_TITLE=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,12!"=="--app-title=" ( set "APP_TITLE=!_A:~12!" & shift & goto :parse_args )
if /i "!_A!"=="--url" ( set "TARGET_URL=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,6!"=="--url=" ( set "TARGET_URL=!_A:~6!" & shift & goto :parse_args )
if /i "!_A!"=="--shortcut-dir" ( set "SHORTCUT_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,15!"=="--shortcut-dir=" ( set "SHORTCUT_DIR=!_A:~15!" & shift & goto :parse_args )
if /i "!_A!"=="--headless" ( shift & goto :parse_args )
shift
goto :parse_args

:: ## show_help
:: Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 --app-title ^<title^> --url ^<url^> [--shortcut-dir ^<dir^>] [--headless]
exit /b 0

:: ## emit_webloc
:: Writes a valid macOS .webloc XML plist into SHORTCUT_DIR.
:emit_webloc
if not exist "!SHORTCUT_DIR!" mkdir "!SHORTCUT_DIR!" 2>nul
set "XML_URL=!TARGET_URL:&=&amp;!"
(
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<^^!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"^>
    echo ^<plist version="1.0"^>^<dict^>^<key^>URL^</key^>^<string^>!XML_URL!^</string^>^</dict^>^</plist^>
) > "!SHORTCUT_DIR!\!APP_TITLE!.webloc"
echo [OK] Wrote macOS Internet Location shortcut: !SHORTCUT_DIR!\!APP_TITLE!.webloc
exit /b 0
