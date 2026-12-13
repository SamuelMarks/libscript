@echo off
REM # rtos_firmware.cmd
REM
REM ## Overview
REM Tier 4 RTOS Firmware & MCU Scheduler on Windows targeting QEMU, Renode, and OpenOCD.
REM
REM ## Usage
REM rtos_firmware.cmd <compile|submit|status|logs|stop|destroy> <payload.json_or_id> [--runner <qemu|renode|openocd>]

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

if /I "%~1"=="--help" (
    echo Usage: %~nx0 ^<compile^|submit^|status^|logs^|stop^|destroy^> ^<payload.json_or_id^> [--runner ^<qemu^|renode^|openocd^>]
    exit /b 0
)
set "ACTION=%~1"
if "!ACTION!"=="" set "ACTION=compile"
set "TARGET=%~2"
set "RUNNER=qemu"
if /I "%~3"=="--runner" set "RUNNER=%~4"

if /I "!ACTION!"=="compile" (
    jq --arg sch "rtos_firmware" --arg runner "!RUNNER!" --arg dk "zephyr" --arg db "qemu_cortex_m3" --arg df "zephyr.elf" "{scheduler:$sch,runner:$runner,kernel:(.artifact.rtos_kernel//$dk),board:(.artifact.board//$db),firmware_elf:(.artifact.firmware_path//$df)}" "!TARGET!"
    exit /b !ERRORLEVEL!
)
echo {"scheduler":"rtos_firmware","runner":"!RUNNER!","action":"!ACTION!","workload":"!TARGET!","status":"ok"}
exit /b 0
