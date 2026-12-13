@echo off
REM # setup_windows.cmd
REM ## Overview
REM Setup script for scoop on Windows. Prepares and configures scoop on native Windows environments.
REM ## Usage
REM Automatically invoked during libscript scoop installation on Windows.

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

where scoop >nul 2>&1
if "%errorlevel%" equ "0" (
    echo scoop is already installed.
    exit /b 0
)

echo Installing scoop via official PowerShell bootstrap...
set "_scoop_ps1=!_LS_TMP!\install_scoop.ps1"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "https://raw.githubusercontent.com/ScoopInstaller/Install/master/install.ps1" "!_scoop_ps1!" "SKIP"
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& '!_scoop_ps1!' -RunAsAdmin; Remove-Item '!_scoop_ps1!' -Force -ErrorAction SilentlyContinue"

if exist "%USERPROFILE%\scoop\shims\scoop.cmd" (
    echo scoop installed successfully.
    exit /b 0
)

where scoop >nul 2>&1
if "%errorlevel%" equ "0" exit /b 0

echo Failed to install scoop.
exit /b 1
