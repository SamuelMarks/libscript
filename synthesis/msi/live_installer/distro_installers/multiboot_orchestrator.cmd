@echo off
REM # multiboot_orchestrator.cmd
REM
REM ## Overview
REM Universal Multiboot Co-Installation Orchestrator across Linux, FreeBSD, and illumos.
REM
REM ## Usage
REM multiboot_orchestrator.cmd <disk_dev> [options...]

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
REM Displays usage instructions and supported parameters.
:show_help
echo Usage: %~nx0 ^<disk_dev^> [options...]
echo.
echo Concurrently deploys Linux, FreeBSD, and illumos to separate partitions with master GRUB2.
echo.
echo Options:
echo   --linux-part ^<dev^>      Dedicated Linux partition path
echo   --freebsd-part ^<dev^>    Dedicated FreeBSD partition path
echo   --illumos-part ^<dev^>    Dedicated illumos partition path
echo   --reactos-part ^<dev^>    Optional dedicated ReactOS partition path
echo   --esp-part ^<dev^>        Shared EFI System Partition path
echo   --default-os ^<name^>     Default boot entry: debian, freebsd, omnios, reactos (default: debian)
echo   --timeout ^<sec^>         Bootloader menu timeout in seconds (default: 5)
exit /b 0

REM ## main
REM Executes primary orchestration routine.
:main
echo [MULTIBOOT] Starting Multiboot Orchestration on Windows...

where wsl >nul 2>&1
if "!errorlevel!" EQU "0" (
    wsl sh "!SCRIPT_DIR!\multiboot_orchestrator.sh" %*
    exit /b !errorlevel!
)

where sh >nul 2>&1
if "!errorlevel!" EQU "0" (
    sh "!SCRIPT_DIR!\multiboot_orchestrator.sh" %*
    exit /b !errorlevel!
)

echo [ERROR] Multiboot Linux/FreeBSD/illumos orchestration is unsupported on native Win32 without WSL/sh. >&2
exit /b 86
