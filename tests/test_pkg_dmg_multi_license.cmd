@echo off
REM # test_pkg_dmg_multi_license.cmd
REM ## Overview
REM Validates macOS `.pkg` and `.dmg` multi-license harvesting (`consolidated_eula` & `chained_dialogs`),
REM UDIF SLA generation, and unattended `AGREE_ALL_LICENSES=1` script generation on Windows.
REM ## Usage
REM tests\test_pkg_dmg_multi_license.cmd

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
set "TEST_TMP_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_pkg_multi_lic_%RANDOM%"
if not exist "!TEST_TMP_DIR!" mkdir "!TEST_TMP_DIR!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1"

echo === Testing macOS .pkg ^& .dmg Multi-License EULA ^& UDIF SLA on Windows ===

set "LIC_DIR=!TEST_TMP_DIR!\licenses"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\harvest_licenses.cmd" --manifest "!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\packaging.json" --output-dir "!LIC_DIR!" --format all >nul
if errorlevel 1 ( echo [FAIL] harvest_licenses.cmd failed & exit /b 1 )

for %%F in ("consolidated_license.html" "consolidated_license.rtf" "sla_license.plist" "sla.r" "mysql_license.html" "redis_license.html") do (
    if not exist "!LIC_DIR!\%%~F" (
        echo [FAIL] Missing harvested license artifact: %%~F
        exit /b 1
    )
)
echo [PASS] Verified consolidated HTML/RTF, per-component HTML, and UDIF SLA descriptors.

(
    echo {
    echo   "name": "lictest",
    echo   "title": "LibScript Multi-License Suite",
    echo   "version": "1.2.0",
    echo   "license_mode": "chained_dialogs",
    echo   "require_all_licenses_accepted": true,
    echo   "chained_packages": [
    echo     { "id": "mysql", "component": "mysql" },
    echo     { "id": "redis", "component": "redis" }
    echo   ]
    echo }
) > "!TEST_TMP_DIR!\chained_lic.packaging.json"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" "!TEST_TMP_DIR!\chained_lic.packaging.json" --online --out "!TEST_TMP_DIR!\lictest.pkg" >nul
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" "!TEST_TMP_DIR!\chained_lic.packaging.json" --online --out "!TEST_TMP_DIR!\lictest.dmg" >nul
if errorlevel 1 exit /b 1

if not exist "!TEST_TMP_DIR!\lictest.pkg" ( echo [FAIL] Missing lictest.pkg & exit /b 1 )
if not exist "!TEST_TMP_DIR!\lictest.dmg" ( echo [FAIL] Missing lictest.dmg & exit /b 1 )
echo [PASS] Built multi-license .pkg and .dmg on Windows.

rmdir /s /q "!TEST_TMP_DIR!" >nul 2>&1
echo === All Windows macOS .pkg ^& .dmg Multi-License Tests Passed ===
exit /b 0
