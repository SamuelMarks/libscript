@echo off
REM # verify_official_variants.cmd
REM
REM ## Overview
REM End-to-end Windows guest verification script executed inside `vagrant/windows-11` and `vagrant/windows-server-2025`
REM when `LIBSCRIPT_TEST_TARGET=official-variants` is invoked.
REM
REM ## Usage
REM call vagrant\_common\verify_official_variants.cmd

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
echo === [Vagrant Windows E2E] Running Variant Resolver ^& Official Mappings Suites ===
call "!LIBSCRIPT_ROOT_DIR!\tests\test_variant_resolver.cmd"
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\tests\test_platform_official_mappings.cmd"
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\tests\test_native_pkg_distro_depends.cmd"
if errorlevel 1 exit /b 1

echo === [Vagrant Windows E2E] Running Live 2x Idempotent --variant=distro Install ===
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install git latest "--variant=distro"
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install git latest "--variant=distro"
if errorlevel 1 exit /b 1

echo [PASS] Windows Vagrant official-variants end-to-end verification succeeded.
exit /b 0
