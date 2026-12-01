@echo off
:: # test.cmd
:: ## Overview
:: Validates the Open edX installer-e2e suite, dry-run plan generation, and 2x rerun idempotency on Windows.
:: ## Usage
:: test.cmd

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
:find_root
if exist "!d!\libscript.cmd" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
if exist "!d!\ROOT" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=!parent:~0,-1!"
if "!d!"=="" ( echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2 & exit /b 1 )
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "TMP_TST=%TEMP%\oed_exp_%RANDOM%"
if not exist "!TMP_TST!" mkdir "!TMP_TST!"

:: Test 1: Validate Open edX suite manifest and flag schema
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" experiment validate openedx "--target-os=windows-11" "--pkg-format=msi" "--pkg-source=github-release" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )

:: Test 2: Verify multi-OS/format dry-run matrix (Windows MSI, Linux DEB, macOS PKG)
set "STACK="
call "!SCRIPT_DIR!\run.cmd" "--dry-run=1" "--bento-prefix=custom-bento" "--target-os=windows-11" "--pkg-format=msi" "--pkg-source=github-release" "--install-modes=headless,quick,custom" "--results-dir=!TMP_TST!\win_msi" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )
jq -e ".vagrant.bento_box == \"custom-bento/windows-11\" and .artifact.format == \"msi\" and .artifact.source == \"github-release\" and ([.mode_results[].install_mode] == [\"headless\", \"quick\", \"custom\"])" "!TMP_TST!\win_msi\execution_plan.json" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )

set "STACK="
call "!SCRIPT_DIR!\run.cmd" "--dry-run=1" "--target-os=debian-13" "--pkg-format=auto" "--pkg-source=build" "--results-dir=!TMP_TST!\deb_build" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )
jq -e ".vagrant.target_os == \"debian-13\" and .artifact.format == \"deb\" and .artifact.source == \"build\"" "!TMP_TST!\deb_build\execution_plan.json" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )

set "STACK="
call "!SCRIPT_DIR!\run.cmd" "--dry-run=1" "--target-os=macos-14-arm64" "--pkg-format=auto" "--pkg-source=build" "--results-dir=!TMP_TST!\mac_pkg" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )
jq -e ".vagrant.target_os == \"macos-14-arm64\" and .artifact.format == \"pkg\" and .artifact.source == \"build\"" "!TMP_TST!\mac_pkg\execution_plan.json" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )

:: Test 3: Prove zero-extension reusability for WordPress and Odoo via scaffold --template=installer-e2e
if not exist "!TMP_TST!\suites" mkdir "!TMP_TST!\suites"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" experiment scaffold wordpress "--template=installer-e2e" "--packaging-manifest=!LIBSCRIPT_ROOT_DIR!\workloads\apps\wordpress\packaging.json" "--out-root=!TMP_TST!\suites" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" experiment scaffold odoo "--template=installer-e2e" "--packaging-manifest=!LIBSCRIPT_ROOT_DIR!\workloads\apps\odoo\packaging.json" "--out-root=!TMP_TST!\suites" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )

set "STACK="
call "!TMP_TST!\suites\wordpress\run.cmd" "--dry-run=1" "--results-dir=!TMP_TST!\wp_out" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )
jq -e ".application == \"wordpress\" and (.mode_results[0].verification_steps | length >= 3)" "!TMP_TST!\wp_out\execution_plan.json" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )

set "STACK="
call "!TMP_TST!\suites\odoo\run.cmd" "--dry-run=1" "--results-dir=!TMP_TST!\odoo_out" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )
jq -e ".application == \"odoo\" and (.mode_results[0].verification_steps[2].auth_flow.ready_selector == \".o_main_navbar\")" "!TMP_TST!\odoo_out\execution_plan.json" >nul
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )

:: Test 4: Verify 2x rerun idempotency emits SKIP
set "STACK="
call "!SCRIPT_DIR!\run.cmd" "--dry-run=1" "--bento-prefix=custom-bento" "--target-os=windows-11" "--pkg-format=msi" "--pkg-source=github-release" "--install-modes=headless,quick,custom" "--results-dir=!TMP_TST!\win_msi" > "!TMP_TST!\rerun.log" 2>&1
if errorlevel 1 ( rmdir /s /q "!TMP_TST!" 2>nul & exit /b 1 )
findstr /I /C:"SKIP" "!TMP_TST!\rerun.log" >nul 2>&1
if errorlevel 1 (
    echo [FAIL] Expected [SKIP] on idempotent 2x rerun 1>&2
    rmdir /s /q "!TMP_TST!" 2>nul
    exit /b 1
)

rmdir /s /q "!TMP_TST!" 2>nul
echo [PASS] Open edX installer-e2e Windows smoke test passed.
exit /b 0
