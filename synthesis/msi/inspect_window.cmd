@echo off
REM # inspect_window.cmd
REM ## Overview
REM Diagnostic utility to inspect UI automation element hierarchy and button properties on Windows or remote macOS guests.
REM ## Usage
REM call "%~dp0inspect_window.cmd" [--macos-host user@host]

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
goto :run_inspect

REM ## run_inspect
REM Invokes UIAutomation inspection PowerShell script or remote macOS osascript System Events bridge.
:run_inspect
if /I "%~1"=="--macos-host" (
    if "%~2"=="" (
        echo [ERROR] --macos-host requires an SSH target. 1>&2
        exit /b 1
    )
    ssh "%~2" "osascript -e 'on run argv' -e 'tell application (item 1 of argv) to get {name, title of every window} of (every process whose background only is false)' -e 'end run' 'System Events'"
    exit /b !ERRORLEVEL!
)
set "PS_SCRIPT=!SCRIPT_DIR!\inspect_window.ps1"
if not exist "%PS_SCRIPT%" set "PS_SCRIPT=C:\libscript\inspect_window.ps1"

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" %*
exit /b %ERRORLEVEL%
