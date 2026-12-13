@echo off
REM # zfs_stream.cmd
REM ## Overview
REM Exports a target sysroot into a compressed ZFS replication stream on Windows via vm_builder or exits 86.
REM ## Usage
REM zfs_stream.cmd [--worker=docker|wsl2] [--allow-stub] [target_sysroot] [output_stream] [pool_dataset]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="

if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)

if /I "%~1"=="--allow-stub" (
    set "LIBSCRIPT_ALLOW_STUB=1"
    shift
)

if "%LIBSCRIPT_ALLOW_STUB%"=="1" (
    set "OUT_STREAM=%~2"
    if "!OUT_STREAM!"=="" set "OUT_STREAM=!LIBSCRIPT_ROOT_DIR!\build\images\zfs\rootfs.zfs.zst"
    for %%F in ("!OUT_STREAM!") do set "OUT_DIR=%%~dpF"
    if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
    if exist "!OUT_STREAM!.stamp" if exist "!OUT_STREAM!" (
        echo [SKIP] ZFS replication stream already synthesized ^(stub^): !OUT_STREAM!
        exit /b 0
    )
    echo LibScript ZFS Stream Stub> "!OUT_STREAM!"
    echo mode=stub> "!OUT_STREAM!.stamp"
    exit /b 0
)

call "!LIBSCRIPT_ROOT_DIR!\engine\common\vm_builder.cmd" "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\zfs_stream.sh" %*
exit /b !ERRORLEVEL!

REM ## show_help
REM Displays usage instructions for ZFS stream export on Windows.
:show_help
echo Usage: %~nx0 [--worker=docker^|wsl2] [--allow-stub] [target_sysroot] [output_stream] [pool_dataset]
exit /b 0
