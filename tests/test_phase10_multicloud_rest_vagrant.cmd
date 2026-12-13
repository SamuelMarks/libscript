@echo off
REM # test_phase10_multicloud_rest_vagrant.cmd
REM ## Overview
REM Phase 10 integration & 2x-idempotency suite on Windows verifying multicloud `image-import`,
REM `/v1/package-as` C11 REST API endpoints, and cross-OS Vagrant `package-as` matrix jobs.
REM ## Usage
REM tests\test_phase10_multicloud_rest_vagrant.cmd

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

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\image-import\test.cmd"
if errorlevel 1 exit /b 1

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\tests\test_rest_api.cmd"
if errorlevel 1 exit /b 1

set "_TMP10=!LIBSCRIPT_ROOT_DIR!\tests_tmp\phase10_%RANDOM%"
if not exist "!_TMP10!" mkdir "!_TMP10!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_BUILD_DIR=!_TMP10!\build"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\tests\test_package_as_vagrant_matrix.cmd"
if errorlevel 1 ( rmdir /s /q "!_TMP10!" 2>nul & exit /b 1 )
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\tests\test_package_as_vagrant_matrix.cmd"
if errorlevel 1 ( rmdir /s /q "!_TMP10!" 2>nul & exit /b 1 )
rmdir /s /q "!_TMP10!" 2>nul

echo [PASS] All Windows Phase 10 multicloud image-import, /v1/package-as REST API, and Vagrant matrix tests passed.
exit /b 0
