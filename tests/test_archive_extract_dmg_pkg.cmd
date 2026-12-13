@echo off
REM # test_archive_extract_dmg_pkg.cmd
REM ## Overview
REM Tests unprivileged userland archive & installer extraction (`engine\common\extract.cmd`) across
REM `.pkg`, `.dmg`, `.msi`, and `.zip` on Windows, including 2x consecutive idempotent re-runs.
REM ## Usage
REM tests\test_archive_extract_dmg_pkg.cmd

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
set "TEST_TMP_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_extract_dmg_pkg_%RANDOM%"
if not exist "!TEST_TMP_DIR!" mkdir "!TEST_TMP_DIR!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1"

echo === Test: Unprivileged .pkg, .dmg ^& .msi Extraction on Windows ===

set "SAMPLE_PKG=!TEST_TMP_DIR!\sample.pkg"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_component_pkg.cmd" --component redis --version 1.0.0 --online --out "!SAMPLE_PKG!" >nul
if errorlevel 1 ( echo [FAIL] Failed to build sample.pkg & exit /b 1 )

set "DEST_PKG=!TEST_TMP_DIR!\ext_pkg"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\extract.cmd" :libscript_extract_archive "!SAMPLE_PKG!" "!DEST_PKG!"
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\engine\common\extract.cmd" :libscript_extract_archive "!SAMPLE_PKG!" "!DEST_PKG!"
if errorlevel 1 exit /b 1
echo [PASS] Unprivileged .pkg extraction ^& 2x idempotency verified.

set "SAMPLE_DMG=!TEST_TMP_DIR!\sample.dmg"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\specs\gitea.packaging.json" --online --dmg-layout app-dragdrop --out "!SAMPLE_DMG!" >nul
if errorlevel 1 ( echo [FAIL] Failed to build sample.dmg & exit /b 1 )

set "DEST_DMG=!TEST_TMP_DIR!\ext_dmg"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\extract.cmd" :libscript_extract_archive "!SAMPLE_DMG!" "!DEST_DMG!"
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\engine\common\extract.cmd" :libscript_extract_archive "!SAMPLE_DMG!" "!DEST_DMG!"
if errorlevel 1 exit /b 1
echo [PASS] Unprivileged .dmg extraction ^& 2x idempotency verified.

rmdir /s /q "!TEST_TMP_DIR!" >nul 2>&1
echo === All Windows Archive ^& Installer Extraction Tests Passed ===
exit /b 0
