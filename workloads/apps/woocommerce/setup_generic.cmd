@echo off
REM # setup_generic.cmd
REM ## Overview
REM Native zero-PowerShell Windows Batch setup for the WooCommerce e-commerce plugin stack.
REM ## Usage
REM setup_generic.cmd [action]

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

if exist "!SCRIPT_DIR!\env.cmd" call "!SCRIPT_DIR!\env.cmd"
if "!WOOCOMMERCE_WWWROOT!"=="" set "WOOCOMMERCE_WWWROOT=C:\inetpub\wwwroot\wordpress"
if "!WOOCOMMERCE_VERSION!"=="" set "WOOCOMMERCE_VERSION=latest"

if exist "!WOOCOMMERCE_WWWROOT!\wp-content\plugins\woocommerce" (
    echo [INFO] WooCommerce is already installed at !WOOCOMMERCE_WWWROOT!\wp-content\plugins\woocommerce.
    exit /b 0
)

if exist "!LIBSCRIPT_ROOT_DIR!\workloads\apps\wordpress\setup.cmd" (
    REM wincheck disable=CMD2013
    set "WORDPRESS_WWWROOT=!WOOCOMMERCE_WWWROOT!"
    call "!LIBSCRIPT_ROOT_DIR!\workloads\apps\wordpress\setup.cmd"
)

if /I "!WOOCOMMERCE_VERSION!"=="latest" (
    set "DL_URL=https://downloads.wordpress.org/plugin/woocommerce.zip"
) else (
    set "DL_URL=https://downloads.wordpress.org/plugin/woocommerce.!WOOCOMMERCE_VERSION!.zip"
)

set "TMP_ZIP=!_LS_TMP!\woocommerce_!RANDOM!.zip"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!DL_URL!" "!TMP_ZIP!"
if errorlevel 1 exit /b 1
if not exist "!WOOCOMMERCE_WWWROOT!\wp-content\plugins" mkdir "!WOOCOMMERCE_WWWROOT!\wp-content\plugins"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_extract_archive "!TMP_ZIP!" "!WOOCOMMERCE_WWWROOT!\wp-content\plugins"
del /f /q "!TMP_ZIP!" 2>nul

echo [OK] WooCommerce setup complete.
exit /b 0
