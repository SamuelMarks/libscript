@echo off
REM # click_button.cmd
REM ## Overview
REM Automates finding and clicking UI controls by text in Windows GUI sessions or remote macOS WindowServer sessions.
REM ## Usage
REM call "%~dp0click_button.cmd" [--macos-host user@host] [button_text]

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
goto :setup_target

REM ## setup_target
REM Configures target button text and log location, or delegates to macOS System Events over SSH.
:setup_target
if /I "%~1"=="--macos-host" (
    if "%~2"=="" (
        echo [ERROR] --macos-host requires an SSH target. 1>&2
        exit /b 1
    )
    if "%~3"=="" (
        echo [ERROR] Button label required after --macos-host. 1>&2
        exit /b 1
    )
    ssh "%~2" "osascript -e 'on run argv' -e 'tell application (item 1 of argv) to click button (item 2 of argv) of window 1 of (first process whose frontmost is true)' -e 'end run' 'System Events' '%~3'"
    exit /b !ERRORLEVEL!
)
set "PS_SCRIPT=!SCRIPT_DIR!\click_button.ps1"
if not exist "%PS_SCRIPT%" set "PS_SCRIPT=C:\libscript\click_button.ps1"

set "LOG_FILE=!_LS_TMP!\libscript_click.log"
if not exist "%TEMP%" set "LOG_FILE=!SCRIPT_DIR!\click.log"

if not "%~1"=="" (
  echo %~1> "!_LS_TMP!\target_btn.txt"
)
goto :run_click

REM ## run_click
REM Executes the click automation via PowerShell Win32 API bridge.
:run_click
powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%PS_SCRIPT%" > "%LOG_FILE%" 2>&1
exit /b %ERRORLEVEL%
