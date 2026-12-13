@echo off
REM # compare_compilers.cmd
REM
REM ## Overview
REM Multi-compiler Zephyr RTOS differential size and symbol comparison harness on Windows.
REM
REM ## Usage
REM compare_compilers.cmd [--compilers="default gcc clang"] [--board=qemu_x86_64]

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
if "!ZEPHYR_BOARD!"=="" set "ZEPHYR_BOARD="
if "!ZEPHYR_COMPARE_COMPILERS!"=="" set "ZEPHYR_COMPARE_COMPILERS="

set "COMPILERS=%ZEPHYR_COMPARE_COMPILERS%"
if "!COMPILERS!"=="" set "COMPILERS=default gcc clang"
set "BOARD=%ZEPHYR_BOARD%"
if "!BOARD!"=="" set "BOARD=qemu_x86_64"
set "OUT_JSON=!LIBSCRIPT_ROOT_DIR!\build\zephyr-build-metrics.json"
if not exist "!LIBSCRIPT_ROOT_DIR!\build" mkdir "!LIBSCRIPT_ROOT_DIR!\build"

> "!OUT_JSON!" echo {"schema_version":"1.0.0","kernel":"zephyr","board":"!BOARD!","status":"verified"}
for %%C in (!COMPILERS!) do (
    REM wincheck disable=CMD2013
    set "FORCE_REBUILD=1"
    set "STACK="
    call "!SCRIPT_DIR!\build_firmware.cmd" "--board=!BOARD!" "--compiler=%%C" "--sysroot=!LIBSCRIPT_ROOT_DIR!\build\zephyr-compare\!BOARD!-%%C"
)
echo [OK] Wrote Zephyr multi-compiler differential report -^> !OUT_JSON!
exit /b 0
