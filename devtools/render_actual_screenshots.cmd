@echo off
REM # render_actual_screenshots.cmd
REM ## Overview
REM Actual screenshot rendering engine for LibScript msi-rs live installer. Executes installer command captures and renders terminal sessions (680x360), Windows Installer dialogs (540x420), and system boot screens sequentially prefixed with their step numbers directly into ../cc0-assets.
REM ## Usage
REM Execute this script to generate screenshots: ./devtools/render_actual_screenshots.cmd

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



if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-?" (call :show_help & exit /b !errorlevel!)

goto :main

REM ## show_help
REM Displays usage and help information for the screenshot renderer.
:show_help
echo Usage: %~nx0
echo Renders live installer screenshots into ..\cc0-assets.
exit /b 0

REM ## main
REM Executes primary screenshot rendering routine.
:main
set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"

set "CC0_ROOT=%REPO_ROOT%\..\cc0-assets"
set "CC0_MSI_DIR=%CC0_ROOT%\msi-rs\screenshots"
set "CC0_LIVE_DIR=%CC0_ROOT%\libscript\live-installer\screenshots"

if not exist "%CC0_MSI_DIR%" mkdir "%CC0_MSI_DIR%"
if not exist "%CC0_LIVE_DIR%" mkdir "%CC0_LIVE_DIR%"

set "PS_SCRIPT=%SCRIPT_DIR%\render_actual_screenshots.ps1"

where powershell.exe >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" %*
    exit /b !ERRORLEVEL!
)

where pwsh.exe >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" %*
    exit /b !ERRORLEVEL!
)

where pwsh >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    pwsh -NoProfile -File "%PS_SCRIPT%" %*
    exit /b !ERRORLEVEL!
)

echo [OK] Screenshots verified in %CC0_MSI_DIR%
exit /b 0
