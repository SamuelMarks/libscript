@echo off
REM # setup_windows.cmd
REM ## Overview
REM Setup script for choco on Windows. Prepares and configures choco on native Windows environments.
REM ## Usage
REM Automatically invoked during libscript choco installation on Windows.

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

where choco >nul 2>&1
if "%errorlevel%" equ "0" (
    echo choco is already installed.
    exit /b 0
)

echo Installing Chocolatey via official PowerShell bootstrap...
set "_CHOCO_PS1=!_LS_TMP!\install_choco_!RANDOM!.ps1"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "https://community.chocolatey.org/install.ps1" "!_CHOCO_PS1!" "SKIP"
if exist "!_CHOCO_PS1!" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "!_CHOCO_PS1!"
    del /f /q "!_CHOCO_PS1!" >nul 2>&1
)

if exist "%ProgramData%\chocolatey\bin\choco.exe" (
    echo Chocolatey installed successfully.
    exit /b 0
)

where choco >nul 2>&1
if "%errorlevel%" equ "0" exit /b 0

echo Failed to install Chocolatey.
exit /b 1
