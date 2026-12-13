@echo off
REM # setup.cmd
REM ## Overview
REM Windows Batch companion for LFS cross-toolchain bootstrap. Implements Option A Win32 Hard-Fail boundary proforma.
REM ## Usage
REM _lib\toolchains\lfs-toolchain\setup.cmd [install|clean|status]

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
if not "%LIBSCRIPT_TARGET_SYSROOT%"=="" (
    set "_SYSROOT_CLEAN=%LIBSCRIPT_TARGET_SYSROOT%"
    if "!_SYSROOT_CLEAN:~-1!"=="\" set "_SYSROOT_CLEAN=!_SYSROOT_CLEAN:~0,-1!"
    if "!_SYSROOT_CLEAN:~-1!"=="/" set "_SYSROOT_CLEAN=!_SYSROOT_CLEAN:~0,-1!"
    set "STAMPS_DIR=!_SYSROOT_CLEAN!\var\lib\libscript\stamps"
) else (
    set "STAMPS_DIR=!LIBSCRIPT_ROOT_DIR!\build\stamps"
)

IF /I "%~1"=="clean" (
    for %%S in (sysroot binutils_stage1 gcc_stage1 kernel_headers libc_stage1 gcc_stage2) do (
        if exist "!STAMPS_DIR!\.stamp.lfs_%%S" del /f /q "!STAMPS_DIR!\.stamp.lfs_%%S" >nul 2>&1
    )
    exit /b 0
)

IF /I "%~1"=="status" (
    echo === LFS Toolchain Status ^(Win32^) ===
    echo Stamps Dir: !STAMPS_DIR!
    echo Toolchain builds are executed via Linux container or Vagrant VM builder.
    exit /b 0
)

REM Option A Win32 Hard-Fail Boundary Proforma
echo [ERROR] Native Linux kernel assembly (mount/unshare) and LFS toolchain cross-compilation is unavailable on Win32. >&2
echo [ERROR] Please execute via container or VM builder: vm_builder.cmd >&2
exit /b 86
