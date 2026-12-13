@echo off
REM # test_modular_pkg_reuse.cmd
REM ## Overview
REM Validates modular macOS Flat Package (`.pkg`) component synthesis, master orchestrator `.pkg`/`.dmg`
REM generation, and `pkg_chainer.cmd` receipt reference-counting lifecycle on Windows.
REM ## Usage
REM tests\test_modular_pkg_reuse.cmd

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
set "TEST_TMP_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_pkg_reuse_%RANDOM%"
set "PKG_OUT_DIR=!TEST_TMP_DIR!\pkgs"
set "MOCK_OFFLINE=!TEST_TMP_DIR!\offline_src"
set "STATE_DIR=!TEST_TMP_DIR!\state"
if not exist "!PKG_OUT_DIR!" mkdir "!PKG_OUT_DIR!"
if not exist "!MOCK_OFFLINE!" mkdir "!MOCK_OFFLINE!"
if not exist "!STATE_DIR!" mkdir "!STATE_DIR!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1"

echo === Test: Modular macOS .pkg Synthesis ^& Reference-Counting on Windows ===

if not exist "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\pkg_receipt_registry.json" (
    echo [FAIL] Missing pkg_receipt_registry.json
    exit /b 1
)

for %%C in (mysql redis mongodb python nodejs meilisearch caddy gunicorn exim nodeenv) do (
    echo offline-%%C> "!MOCK_OFFLINE!\%%C-darwin-arm64.tar.gz"
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_component_pkg.cmd" --component %%C --version 1.0.0 --variant all --offline-source "!MOCK_OFFLINE!" --out-dir "!PKG_OUT_DIR!" >nul
    if errorlevel 1 ( echo [FAIL] Component build failed for %%C & exit /b 1 )
    if not exist "!PKG_OUT_DIR!\libscript-%%C-1.0.0-online.pkg" ( echo [FAIL] Missing online .pkg for %%C & exit /b 1 )
    if not exist "!PKG_OUT_DIR!\libscript-%%C-1.0.0-offline.pkg" ( echo [FAIL] Missing offline .pkg for %%C & exit /b 1 )
)
echo [PASS] Built all 10 standalone component .pkgs ^(online ^& offline^).

call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" "!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx" --online --out "!TEST_TMP_DIR!\openedx.pkg" >nul
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" "!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx" --online --out "!TEST_TMP_DIR!\openedx.dmg" >nul
if errorlevel 1 exit /b 1
echo [PASS] Built Master Orchestrator .pkg ^& .dmg.

call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\pkg_chainer.cmd" --action install --app-id openedx --packages mysql,redis,python --pkg-dir "!PKG_OUT_DIR!" --state-root "!STATE_DIR!" >nul
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\pkg_chainer.cmd" --action install --app-id wordpress --packages mysql,redis --pkg-dir "!PKG_OUT_DIR!" --state-root "!STATE_DIR!" >nul
if errorlevel 1 exit /b 1

if not exist "!STATE_DIR!\receipts\mysql\openedx.ref" ( echo [FAIL] Missing openedx.ref & exit /b 1 )
if not exist "!STATE_DIR!\receipts\mysql\wordpress.ref" ( echo [FAIL] Missing wordpress.ref & exit /b 1 )

call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\pkg_chainer.cmd" --action uninstall --app-id openedx --state-root "!STATE_DIR!" >nul
if errorlevel 1 exit /b 1
if not exist "!STATE_DIR!\receipts\mysql\wordpress.ref" ( echo [FAIL] wordpress.ref lost during openedx uninstall & exit /b 1 )

call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\pkg_chainer.cmd" --action uninstall --app-id wordpress --state-root "!STATE_DIR!" >nul
if errorlevel 1 exit /b 1
if exist "!STATE_DIR!\receipts\mysql\wordpress.ref" ( echo [FAIL] wordpress.ref not removed & exit /b 1 )
echo [PASS] Reference-counted install/uninstall lifecycle verified.

rmdir /s /q "!TEST_TMP_DIR!" >nul 2>&1
echo === All Windows Modular macOS .pkg Reuse Tests Passed ===
exit /b 0
