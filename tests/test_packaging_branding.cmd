@echo off
REM # test_packaging_branding.cmd
REM ## Overview
REM Unit and integration test for cross-platform packaging branding on Windows.
REM ## Usage
REM tests\test_packaging_branding.cmd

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

set "TEST_TMP_DIR=%LIBSCRIPT_ROOT_DIR%\tests_tmp\test_brand_cmd_%RANDOM%"
if not exist "%TEST_TMP_DIR%" mkdir "%TEST_TMP_DIR%"

echo === Testing Cross-Platform Installer Branding on Windows ===

echo Custom Enterprise License Agreement terms > "%TEST_TMP_DIR%\CUSTOM_LICENSE.txt"
type nul > "%TEST_TMP_DIR%\custom_icon.ico"
type nul > "%TEST_TMP_DIR%\banner_top.bmp"
type nul > "%TEST_TMP_DIR%\banner_side.bmp"

REM wincheck disable=CMD2013
set "APP_NAME=BrandApp"
REM wincheck disable=CMD2013
set "APP_VERSION=2.5.0.0"
REM wincheck disable=CMD2013
set "APP_PUBLISHER=BrandCorp"
REM wincheck disable=CMD2013
set "PRODUCT_CODE=*"
REM wincheck disable=CMD2013
set "UPGRADE_CODE=12345678-1234-5678-1234-567812345678"
REM wincheck disable=CMD2013
set "OUT_FILE=%TEST_TMP_DIR%\BrandApp"
REM wincheck disable=CMD2013
set "ICON_PATH=%TEST_TMP_DIR%\custom_icon.ico"
REM wincheck disable=CMD2013
set "BANNER_TOP_PATH=%TEST_TMP_DIR%\banner_top.bmp"
REM wincheck disable=CMD2013
set "BANNER_SIDE_PATH=%TEST_TMP_DIR%\banner_side.bmp"
REM wincheck disable=CMD2013
set "LICENSE_PATH=%TEST_TMP_DIR%\CUSTOM_LICENSE.txt"

call "%LIBSCRIPT_ROOT_DIR%\synthesis\msi\template_inno.cmd" > "%TEST_TMP_DIR%\BrandApp.iss"
findstr /i "WizardImageFile" "%TEST_TMP_DIR%\BrandApp.iss" >nul || (echo [FAIL] Inno missing WizardImageFile & exit /b 1)
findstr /i "LicenseFile" "%TEST_TMP_DIR%\BrandApp.iss" >nul || (echo [FAIL] Inno missing LicenseFile & exit /b 1)
echo [PASS] Windows Inno branding assertions passed

call "%LIBSCRIPT_ROOT_DIR%\synthesis\msi\template_nsis.cmd" > "%TEST_TMP_DIR%\BrandApp.nsi"
findstr /i "MUI_HEADERIMAGE_BITMAP" "%TEST_TMP_DIR%\BrandApp.nsi" >nul || (echo [FAIL] NSIS missing MUI_HEADERIMAGE_BITMAP & exit /b 1)
findstr /i "MUI_WELCOMEFINISHPAGE_BITMAP" "%TEST_TMP_DIR%\BrandApp.nsi" >nul || (echo [FAIL] NSIS missing MUI_WELCOMEFINISHPAGE_BITMAP & exit /b 1)
echo [PASS] Windows NSIS branding assertions passed

call "%LIBSCRIPT_ROOT_DIR%\synthesis\msi\template_msi.cmd" "%LIBSCRIPT_ROOT_DIR%\workloads\apps\wordpress" --out "%TEST_TMP_DIR%\BrandApp.wxs"
findstr /i "PROP_APP_IDENTIFIER" "%TEST_TMP_DIR%\BrandApp.wxs" >nul || (echo [FAIL] MSI missing PROP_APP_IDENTIFIER & exit /b 1)
echo [PASS] Windows MSI branding assertions passed

set "MACOS_BRAND_DIR=%TEST_TMP_DIR%\macos_brand"
call "%LIBSCRIPT_ROOT_DIR%\synthesis\macos\synthesize_branding.cmd" "%LIBSCRIPT_ROOT_DIR%\workloads\apps\wordpress" --output-dir "!MACOS_BRAND_DIR!" >nul
for %%M in ("app.icns" "volume.icns" "shortcut.icns" "installer_background.png" "installer_background_dark.png" "dmg_background.png" "sla_license.plist" "sla.r") do (
    if not exist "!MACOS_BRAND_DIR!\%%~M" (
        echo [FAIL] Missing macOS branding asset: %%~M
        exit /b 1
    )
)
for %%M in ("Resources\en.lproj\welcome.html" "Resources\en.lproj\license.html" "Resources\en.lproj\license.rtf" "Resources\en.lproj\conclusion.html") do (
    if not exist "!MACOS_BRAND_DIR!\%%~M" (
        echo [FAIL] Missing macOS branding asset: %%~M
        exit /b 1
    )
)
call "%LIBSCRIPT_ROOT_DIR%\synthesis\macos\template_pkg.cmd" "%LIBSCRIPT_ROOT_DIR%\workloads\apps\wordpress" --out "%TEST_TMP_DIR%\Distribution.xml" >nul
findstr /i "background-darkAqua" "%TEST_TMP_DIR%\Distribution.xml" >nul || (echo [FAIL] Distribution.xml missing background-darkAqua & exit /b 1)
findstr /i "license" "%TEST_TMP_DIR%\Distribution.xml" >nul || (echo [FAIL] Distribution.xml missing license & exit /b 1)
echo [PASS] macOS .pkg ^& .dmg branding assertions passed on Windows

set "LINUX_BRAND_DIR=%TEST_TMP_DIR%\linux_brand"
call "%LIBSCRIPT_ROOT_DIR%\synthesis\linux\synthesize_branding.cmd" "%LIBSCRIPT_ROOT_DIR%\workloads\apps\wordpress" --output-dir "!LINUX_BRAND_DIR!" >nul
for %%L in ("copyright" "LICENSE.txt" "spdx_expression.txt" "welcome.txt" "conclusion.txt") do (
    if not exist "!LINUX_BRAND_DIR!\%%~L" (
        echo [FAIL] Missing Linux branding asset: %%~L
        exit /b 1
    )
)
findstr /i "copyright-format/1.0" "!LINUX_BRAND_DIR!\copyright" >nul || (echo [FAIL] Linux copyright missing DEP-5 header & exit /b 1)
echo [PASS] Linux .deb, .rpm, ^& .apk branding assertions passed on Windows

if exist "%LIBSCRIPT_ROOT_DIR%\..\cc0-assets\libscript" (
    for %%A in ("openedx\assets\openedx.ico" "openedx\assets\openedx_banner_side.bmp" "openedx\assets\openedx_banner_top.bmp" "openedx\assets\openedx_eula.rtf" "openedx\assets\openedx_lms.ico" "openedx\assets\openedx_studio.ico") do (
        if not exist "%LIBSCRIPT_ROOT_DIR%\..\cc0-assets\libscript\%%~A" (
            echo [FAIL] Missing cc0-assets file: %%~A
            exit /b 1
        )
    )
    for %%A in ("wordpress\assets\wordpress.ico" "wordpress\assets\wordpress_backup.ico" "wordpress\assets\wordpress_banner_side.bmp" "wordpress\assets\wordpress_banner_top.bmp" "wordpress\assets\wordpress_cli.ico" "wordpress\assets\wordpress_db.ico" "wordpress\assets\wordpress_eula.rtf" "wordpress\assets\wordpress_health.ico") do (
        if not exist "%LIBSCRIPT_ROOT_DIR%\..\cc0-assets\libscript\%%~A" (
            echo [FAIL] Missing cc0-assets file: %%~A
            exit /b 1
        )
    )
    echo [PASS] Companion cc0-assets branding assets verified
)

echo === All Windows branding tests passed^^! ===
rmdir /s /q "%TEST_TMP_DIR%"
exit /b 0
