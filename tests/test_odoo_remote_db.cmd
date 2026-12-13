@echo off
REM # test_odoo_remote_db.cmd
REM ## Overview
REM Functional test runner for Odoo remote IP configuration on Windows.
REM ## Usage
REM call tests\test_odoo_remote_db.cmd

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


echo ==> Testing Odoo DBaaS Strategy on Windows...

REM Check if powershell is available for testing
where powershell >nul 2>&1
if "%ERRORLEVEL%" NEQ "0" (
    echo [ERROR] PowerShell is required to run Windows integration tests.
    exit /b 1
)

set "TMP_DIR=!_LS_TMP!\odoo_msi_test_%RANDOM%"
if not exist "%TMP_DIR%" mkdir "%TMP_DIR%"

call "%LIBSCRIPT_ROOT_DIR%\synthesis\msi\template_msi.cmd" "%LIBSCRIPT_ROOT_DIR%\workloads\apps\odoo" --out "%TMP_DIR%\odoo.wxs"

findstr /I /R /C:"USER_DB_STRATEGY=.remote." "%TMP_DIR%\odoo.wxs" >nul
if "%ERRORLEVEL%" NEQ "0" (
    echo [ERROR] USER_DB_STRATEGY remote switch not correctly mapped.
    exit /b 1
)
echo [PASS] Remote simulated DB strategy effectively omits postgres via properties^^!

REM Simulate remote DB properties
REM wincheck disable=CMD2013
set "ODOO_DB_HOST=192.168.200.99"
REM wincheck disable=CMD2013
set "ODOO_DB_PORT=5432"
REM wincheck disable=CMD2013
set "ODOO_DB_NAME=odoo_prod"
REM wincheck disable=CMD2013
set "ODOO_DB_USER=odoo_admin"
REM wincheck disable=CMD2013
set "ODOO_DB_PASS=RemoteS3cr3t"
REM wincheck disable=CMD2013
set "ODOO_WEBSERVER=none"
set "ODOO_WWWROOT=!_LS_TMP!\odoo_www_test"

REM Clean test directory
if exist "%ODOO_WWWROOT%" (
    rmdir /S /Q "%ODOO_WWWROOT%"
)
if not exist "%ODOO_WWWROOT%" mkdir "%ODOO_WWWROOT%"
echo stub > "%ODOO_WWWROOT%\odoo-bin"

echo ==> Simulating silent install with remote IP...

REM Run setup_generic.cmd skipping dependencies
call "%LIBSCRIPT_ROOT_DIR%\workloads\apps\odoo\setup_generic.cmd" --skip-deps

if not exist "%ODOO_WWWROOT%\odoo.conf" (
    echo [ERROR] odoo.conf was not created^^!
    exit /b 1
)

findstr /c:"db_host = 192.168.200.99" "%ODOO_WWWROOT%\odoo.conf" >nul
if "%ERRORLEVEL%" NEQ "0" (
    echo [ERROR] db_host not properly written to odoo.conf^^!
    exit /b 1
)

findstr /c:"db_name = odoo_prod" "%ODOO_WWWROOT%\odoo.conf" >nul
if "%ERRORLEVEL%" NEQ "0" (
    echo [ERROR] db_name not properly written to odoo.conf^^!
    exit /b 1
)

echo [PASS] Odoo setup effectively maps remote IP to connection config on Windows^^!
exit /b 0
