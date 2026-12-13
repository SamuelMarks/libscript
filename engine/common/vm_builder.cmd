@echo off
REM # vm_builder.cmd
REM ## Overview
REM Cross-platform kernel virtualization bridge on Windows. Delegates Linux kernel-dependent operations (loopback partitioning, mkfs, VFS mount) to a lightweight Alpine Linux worker running in Docker or WSL2.
REM ## Usage
REM Run `vm_builder.cmd [--worker=docker|wsl2] <command...>` to execute inside worker.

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
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="

if "%~1"=="--help" (
    echo Usage: %~nx0 [--worker=docker^|wsl2] ^<command...^>
    echo Delegates kernel-dependent operations to Docker or WSL2 worker.
    exit /b 0
)
if "%~1"=="-h" (
    echo Usage: %~nx0 [--worker=docker^|wsl2] ^<command...^>
    echo Delegates kernel-dependent operations to Docker or WSL2 worker.
    exit /b 0
)

set "WORKER_TYPE=auto"
set "CMD_ARGS="
set "_VMB_COLLECT=0"
goto :parse_loop

REM ## parse_loop
REM Parses command-line arguments and populates configuration variables.
:parse_loop
set "_VMB_NEXT=:after_parse"
set "_VMB_DO_SHIFT=0"
if not "%~1"=="" (
    set "arg=%~1"
    set "_VMB_DO_SHIFT=1"
    set "_VMB_NEXT=:parse_loop"
    if "!_VMB_COLLECT!"=="0" (
        if "!arg:~0,9!"=="--worker=" (
            set "WORKER_TYPE=!arg:~9!"
        ) else (
            set "_VMB_COLLECT=1"
            set "CMD_ARGS=!arg!"
        )
    ) else (
        if defined CMD_ARGS (
            set "CMD_ARGS=!CMD_ARGS! !arg!"
        ) else (
            set "CMD_ARGS=!arg!"
        )
    )
)
if "!_VMB_DO_SHIFT!"=="1" shift
goto !_VMB_NEXT!

REM ## after_parse
REM Validates parsed command-line options and dispatches execution.
:after_parse
if "%CMD_ARGS%"=="" (
    echo [ERROR] No command specified for vm_builder.
    echo Usage: %~nx0 [--worker=docker^|wsl2] ^<command...^>
    exit /b 1
)

set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"

if "%WORKER_TYPE%"=="auto" (
    docker --version >nul 2>&1
    if "!errorlevel!" equ "0" (
        set "WORKER_TYPE=docker"
    ) else (
        wsl.exe --status >nul 2>&1
        if "!errorlevel!" equ "0" (
            set "WORKER_TYPE=wsl2"
        ) else (
            echo [ERROR] No supported virtualization backend ^(docker, wsl2^) detected on Windows.
            exit /b 86
        )
    )
)

echo [INFO] Executing via virtualization bridge (worker: %WORKER_TYPE%)...

if "%WORKER_TYPE%"=="docker" (
    docker run --rm --privileged -v "%REPO_ROOT%:/workspace" -w /workspace -e LIBSCRIPT_TARGET_SYSROOT="%LIBSCRIPT_TARGET_SYSROOT%" -e LIBSCRIPT_OFFLINE="%LIBSCRIPT_OFFLINE%" alpine:latest sh -c "SCRIPT_NAME=/workspace/engine/common/pkg_mgr.sh . /workspace/engine/common/pkg_mgr.sh >/dev/null 2>&1 && libscript_depends bash coreutils util-linux parted e2fsprogs btrfs-progs xfsprogs dosfstools cryptsetup findmnt udev >/dev/null 2>&1 || true; %CMD_ARGS%"
    exit /b !errorlevel!
)

if "%WORKER_TYPE%"=="wsl2" (
    wsl.exe --cd "%REPO_ROOT%" -- /bin/sh -c "%CMD_ARGS%"
    exit /b !errorlevel!
)

echo [ERROR] Unsupported worker type: %WORKER_TYPE%
exit /b 1
