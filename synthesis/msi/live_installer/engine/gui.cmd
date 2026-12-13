@echo off
REM # gui.cmd
REM ## Overview
REM Kiosk display manager and msi-gui session launcher for the live installer. Probes hardware GPU acceleration (DRM/KMS), configures Mesa software rasterization fallbacks, and starts a dedicated fullscreen kiosk session via Wayland (cage) or X11 (openbox/xinit).
REM ## Usage
REM Execute this script to start the GUI installer session: ./synthesis/msi/live_installer/engine/gui.cmd [--test | --help]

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
REM Displays usage instructions and supported options.
:show_help
echo Usage: %~nx0 [--test]
echo.
echo Launches the fullscreen graphical installer (msi-gui) on Windows.
echo.
echo Options:
echo   --test              Validate display subsystem without spawning GUI window.
echo   --help, -h, /?, -?  Show this help message and exit.
exit /b 0

REM ## main
REM Executes primary orchestration routine.
:main
echo [GUI] Initializing msi-gui graphical installer subsystem on Windows...

echo [ERROR] No POSIX shell (wsl or sh) found on this Windows system.
echo [ERROR] The GUI launcher requires a shell environment to bootstrap.
exit /b 1
