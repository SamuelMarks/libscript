@echo off
REM # test_archive_extract_linux_pkg.cmd
REM ## Overview
REM Verifies Tier 0 (`engine\common\extract.cmd`) rootless archive extraction across `.deb`, `.rpm`,
REM and `.apk` binary packages on Windows.
REM ## Usage
REM call tests\test_archive_extract_linux_pkg.cmd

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
set "TEST_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_ext_linux_%RANDOM%"
if not exist "!TEST_TMP!\stage\usr\bin" mkdir "!TEST_TMP!\stage\usr\bin"
if not exist "!TEST_TMP!\pkgs" mkdir "!TEST_TMP!\pkgs"
echo HELLO_LINUX_OK > "!TEST_TMP!\stage\usr\bin\hello-linux.txt"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\ensure_packers.cmd" >nul
for %%F in (deb rpm apk) do (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\_pack_archive.cmd" --format %%F --out "!TEST_TMP!\pkgs\demo.%%F" --name demo-pkg --version 1.0.0 --root-dir "!TEST_TMP!\stage"
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\extract.cmd" "!TEST_TMP!\pkgs\demo.%%F" "!TEST_TMP!\ext_%%F"
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )
    if not exist "!TEST_TMP!\ext_%%F\usr\bin\hello-linux.txt" (
        echo [FAIL] extract.cmd failed to unpack .%%F payload 1>&2
        rmdir /s /q "!TEST_TMP!"
        exit /b 1
    )
)

rmdir /s /q "!TEST_TMP!" >nul 2>&1
echo [PASS] Rootless T0 extraction verified on Windows for .deb, .rpm, and .apk.
exit /b 0
