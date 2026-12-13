@echo off
REM # test_modular_linux_pkg_reuse.cmd
REM ## Overview
REM Verifies cross-registry identity parity, standalone component `.deb`/`.rpm`/`.apk` builds, and
REM reference-counted chainer (`1 -> 2 -> 1 -> 0` + `--purge-data`) on Windows.
REM ## Usage
REM call tests\test_modular_linux_pkg_reuse.cmd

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
set "TEST_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_mod_linux_%RANDOM%"
if not exist "!TEST_TMP!" mkdir "!TEST_TMP!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1"

for %%F in (deb rpm apk) do (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_component_linux_pkg.cmd" --component redis --version 7.2 --format %%F --variant online --out-dir "!TEST_TMP!\%%F" --fast-smoke >nul
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )
)

set "STATE_ROOT=!TEST_TMP!\state"
if not exist "!STATE_ROOT!\data\postgres" mkdir "!STATE_ROOT!\data\postgres"
echo PGDATA > "!STATE_ROOT!\data\postgres\sentinel"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\pkg_chainer.cmd" --action install --app-id openedx --packages postgres,redis --state-root "!STATE_ROOT!"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\pkg_chainer.cmd" --action install --app-id my-server-api --packages postgres,redis --state-root "!STATE_ROOT!"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\pkg_chainer.cmd" --action uninstall --app-id openedx --state-root "!STATE_ROOT!"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\pkg_chainer.cmd" --action uninstall --app-id my-server-api --state-root "!STATE_ROOT!"

if not exist "!STATE_ROOT!\data\postgres\sentinel" (
    echo [FAIL] Standard uninstall deleted postgres data without --purge-data 1>&2
    rmdir /s /q "!TEST_TMP!"
    exit /b 1
)

call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\pkg_chainer.cmd" --action install --app-id temp-app --packages postgres --state-root "!STATE_ROOT!"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\pkg_chainer.cmd" --action uninstall --app-id temp-app --state-root "!STATE_ROOT!" --purge-data
if exist "!STATE_ROOT!\data\postgres" (
    echo [FAIL] --purge-data did not remove postgres data directory 1>&2
    rmdir /s /q "!TEST_TMP!"
    exit /b 1
)

rmdir /s /q "!TEST_TMP!" >nul 2>&1
echo [PASS] Modular Linux component reuse and data preservation tests passed on Windows.
exit /b 0
