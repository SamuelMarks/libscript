@echo off
REM # test_docker_add_caching.cmd
REM ## Overview
REM Verifies Dockerfile ADD download layer caching on Windows across CLI overrides,
REM artifact_catalog.json, BuildKit --add-checksum pinning, empty SHA-256 suppression,
REM and 2x rerun idempotency.
REM ## Usage
REM call tests\test_docker_add_caching.cmd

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
REM Runs ADD layer-caching and idempotency test cases.
:root_found
set "TEST_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_docker_add_!RANDOM!_!RANDOM!"
if not exist "!TEST_DIR!" mkdir "!TEST_DIR!"

echo === 1. Automatic ADD Layer Caching from Catalog ===
set "DF_AUTO=!TEST_DIR!\Dockerfile.auto"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker --online python 3.12 redis 7.2 --out "!DF_AUTO!"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

call :assert_contains "!DF_AUTO!" "ADD https://www.python.org/ftp/python/3.12.3/Python-3.12.3.tgz /opt/libscript_cache/python/Python-3.12.3.tgz" "Catalog Python 3.12 ADD"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!DF_AUTO!" "chmod -R a+rX /opt/libscript_cache" "Cache readability chmod"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\docker_validation.cmd" "!DF_AUTO!" --mode online
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === 2. BuildKit --add-checksum Pinning ^& Empty-Hash Suppression ===
set "DF_CS=!TEST_DIR!\Dockerfile.cs"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker --online --add-checksum workloads/apps/openedx --out "!DF_CS!"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

call :assert_contains "!DF_CS!" "# syntax=docker/dockerfile:1" "BuildKit syntax header"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!DF_CS!" "ADD --checksum=sha256:e7de3240a8bc2b1e1ba5c81bf943f06861ff494b69fda990ce2722a504c6153d" "Verified SHA-256 pinned"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_not_contains "!DF_CS!" "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" "Empty-file SHA-256 suppressed"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\docker_validation.cmd" "!DF_CS!" --mode online
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === 3. 2x Rerun Idempotency ===
copy /y "!DF_CS!" "!TEST_DIR!\Dockerfile.cs.first" >nul
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker --online --add-checksum workloads/apps/openedx --out "!DF_CS!"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
fc /b "!DF_CS!" "!TEST_DIR!\Dockerfile.cs.first" >nul 2>&1
if errorlevel 1 (
    echo [FAIL] Non-idempotent Dockerfile output >&2
    call :fail
    exit /b !errorlevel!
)
echo [PASS] 2x rerun produced identical byte-for-byte Dockerfile

if exist "!TEST_DIR!" rd /s /q "!TEST_DIR!" >nul 2>&1
echo === All Docker ADD Layer-Caching Tests Passed ===
exit /b 0

REM ## fail
REM Cleans up temporary test directory and exits non-zero.
:fail
if exist "!TEST_DIR!" rd /s /q "!TEST_DIR!" >nul 2>&1
exit /b 1

REM ## assert_contains
REM Verifies that file (%1) contains literal string (%2).
:assert_contains
findstr /C:"%~2" "%~1" >nul 2>&1
if errorlevel 1 (
    echo [FAIL] %~3 ^(missing: %~2^) >&2
    exit /b 1
)
echo [PASS] %~3
exit /b 0

REM ## assert_not_contains
REM Verifies that file (%1) does not contain literal string (%2).
:assert_not_contains
findstr /C:"%~2" "%~1" >nul 2>&1
if not errorlevel 1 (
    echo [FAIL] %~3 ^(unexpected: %~2^) >&2
    exit /b 1
)
echo [PASS] %~3
exit /b 0
