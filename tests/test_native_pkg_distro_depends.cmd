@echo off
REM # test_native_pkg_distro_depends.cmd
REM
REM ## Overview
REM Automated Windows Batch test suite verifying native OS dependency headers across `.msi` (WinGet DSC),
REM `.txz` (FreeBSD `+MANIFEST` `deps`), and `.p5p` (OmniOS IPS `depend fmri=`) under `--variant=distro` and `--variant=distro-backing` (`2x` idempotent).
REM
REM ## Usage
REM call tests\test_native_pkg_distro_depends.cmd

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "TEST_ROOT=!_LS_TMP!\ls_test_native_deps_%RANDOM%"
if not exist "!TEST_ROOT!" mkdir "!TEST_ROOT!"

echo === Running Native Package Distro Dependency Suite ^(Pass 1/2^) ===
call :run_pass 1
if errorlevel 1 (call :fail_out & exit /b !errorlevel!)

echo === Running Native Package Distro Dependency Suite ^(Pass 2/2 - Idempotency^) ===
call :run_pass 2
if errorlevel 1 (call :fail_out & exit /b !errorlevel!)

rmdir /s /q "!TEST_ROOT!" >nul 2>&1
echo [PASS] Native package distro dependency headers verified ^(2x idempotent^).
exit /b 0

REM ## run_pass
REM Synthesizes WinGet DSC, FreeBSD .txz, and OmniOS .p5p under distro and distro-backing and asserts dependency stanzas.
:run_pass
REM wincheck disable=CMD2013
set "LIBSCRIPT_CLI_VARIANT=distro"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" --out "!TEST_ROOT!\msi\Stack.msi" --app-name "Stack" --app-version "1.0.0" nodejs 22 postgres 16
if errorlevel 1 exit /b 1
findstr /C:"OpenJS.NodeJS.22" "!TEST_ROOT!\msi\Stack.configuration.dsc.yaml" >nul 2>&1
if errorlevel 1 exit /b 1
findstr /C:"PostgreSQL.PostgreSQL.16" "!TEST_ROOT!\msi\Stack.configuration.dsc.yaml" >nul 2>&1
if errorlevel 1 exit /b 1

call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\txz.cmd" "--variant=distro" --ocijail --out "!TEST_ROOT!\txz\stack.txz" nodejs 22 postgres 16 >nul
if errorlevel 1 exit /b 1
findstr /C:"www/node22" "!TEST_ROOT!\txz\+MANIFEST" >nul 2>&1
if errorlevel 1 exit /b 1
findstr /C:"databases/postgresql16-server" "!TEST_ROOT!\txz\+MANIFEST" >nul 2>&1
if errorlevel 1 exit /b 1

call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\ips_p5p.cmd" "--variant=distro" --out "!TEST_ROOT!\p5p\stack.p5p" nodejs 22 postgres 16 >nul
if errorlevel 1 exit /b 1
findstr /C:"fmri=pkg:/ooce/runtime/node-22" "!TEST_ROOT!\p5p\libscript-deployment-meta.p5m" >nul 2>&1
if errorlevel 1 exit /b 1
findstr /C:"fmri=pkg:/ooce/database/postgresql-16" "!TEST_ROOT!\p5p\libscript-deployment-meta.p5m" >nul 2>&1
if errorlevel 1 exit /b 1

call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\ips_p5p.cmd" "--variant=distro-backing" --out "!TEST_ROOT!\hybrid\hybrid.p5p" nodejs 22 postgres 16 >nul
if errorlevel 1 exit /b 1
findstr /C:"fmri=pkg:/ooce/database/postgresql-16" "!TEST_ROOT!\hybrid\libscript-deployment-meta.p5m" >nul 2>&1
if errorlevel 1 exit /b 1
exit /b 0

REM ## fail_out
REM Cleans up temporary test directory and exits with code 1.
:fail_out
echo [FAIL] Native package distro dependency assertion failed. 1>&2
rmdir /s /q "!TEST_ROOT!" >nul 2>&1
exit /b 1
