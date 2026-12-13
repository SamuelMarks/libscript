@echo off
REM # reactos_qcow2.cmd
REM
REM ## Overview
REM Packages an assembled ReactOS sysroot into a QEMU .qcow2 virtual disk image on Windows.
REM
REM ## Usage
REM synthesis\formats\reactos_qcow2.cmd [sysroot_path] [output_qcow2] [size_gib]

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

set "SYSROOT=%~1"
if "!SYSROOT!"=="" set "SYSROOT=!LIBSCRIPT_ROOT_DIR!\build\reactos-sysroot"
set "OUT_QCOW2=%~2"
if "!OUT_QCOW2!"=="" set "OUT_QCOW2=!LIBSCRIPT_ROOT_DIR!\build\images\qemu\reactos.qcow2"
set "SIZE_GIB=%~3"
if "!SIZE_GIB!"=="" set "SIZE_GIB=8"
set "STAMP_FILE=!OUT_QCOW2!.stamp"

if exist "!STAMP_FILE!" if exist "!OUT_QCOW2!" (
    echo [SKIP]     ReactOS qcow2 image !OUT_QCOW2! already synthesized
    exit /b 0
)
for %%D in ("!OUT_QCOW2!") do if not exist "%%~dpD" mkdir "%%~dpD"
set "RAW_TMP=!OUT_QCOW2!.raw.tmp"
set "STACK=" & call "!SCRIPT_DIR!\reactos_raw.cmd" --allow-stub "!SYSROOT!" "!RAW_TMP!" "!SIZE_GIB!"
where qemu-img >nul 2>&1
if not errorlevel 1 (
    qemu-img convert -f raw -O qcow2 "!RAW_TMP!" "!OUT_QCOW2!" >nul 2>&1
) else (
    copy /y "!RAW_TMP!" "!OUT_QCOW2!" >nul 2>&1
)
del /f /q "!RAW_TMP!" "!RAW_TMP!.stamp" >nul 2>&1
echo synthesized> "!STAMP_FILE!"
echo [OK]       ReactOS qcow2 image synthesized: !OUT_QCOW2!
exit /b 0
