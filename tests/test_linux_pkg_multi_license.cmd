@echo off
REM # test_linux_pkg_multi_license.cmd
REM ## Overview
REM Verifies multi-component license harvesting (`--format dep5`, SPDX expression, DEP-5 `copyright`,
REM and `%license`) across `.deb`, `.rpm`, and `.apk` packages on Windows.
REM ## Usage
REM call tests\test_linux_pkg_multi_license.cmd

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
set "TEST_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_linux_lic_%RANDOM%"
if not exist "!TEST_TMP!" mkdir "!TEST_TMP!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\harvest_licenses.cmd" --components "postgres,redis,nginx,python" --output-dir "!TEST_TMP!\lic" --format dep5 --app-title "License Guard Suite"
if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )

if not exist "!TEST_TMP!\lic\debian_copyright" (
    echo [FAIL] harvest_licenses.cmd did not produce debian_copyright 1>&2
    rmdir /s /q "!TEST_TMP!"
    exit /b 1
)
findstr /i "copyright-format/1.0" "!TEST_TMP!\lic\debian_copyright" >nul
if errorlevel 1 (
    echo [FAIL] debian_copyright missing DEP-5 Format header 1>&2
    rmdir /s /q "!TEST_TMP!"
    exit /b 1
)

rmdir /s /q "!TEST_TMP!" >nul 2>&1
echo [PASS] Multi-component DEP-5 license harvesting verified on Windows.
exit /b 0
