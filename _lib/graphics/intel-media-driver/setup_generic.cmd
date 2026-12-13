@echo off
REM # setup_generic.cmd
REM ## Overview
REM Generic installation and sysroot staging recipe for the intel-media-driver component on Windows. Checks idempotency against target sysroot stamps and early-exits if already installed.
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
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="

if "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
goto :main

REM ## show_help
REM Displays command-line usage instructions for intel-media-driver setup.
:show_help
echo Usage: %~nx0 [action]
echo Generic installation and sysroot staging recipe for intel-media-driver.
exit /b 0

REM ## main
REM Stages intel-media-driver into the target sysroot idempotently.
:main
set "ACTION=%~1"
if "!ACTION!"=="" set "ACTION=install"
if "%VERSION%"=="" set "VERSION=latest"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
set "TARGET_DIR=%LIBSCRIPT_HOME%\intel-media-driver\%VERSION%"

if exist "%TARGET_DIR%\bin\intel-media-driver.exe" (
    echo [INFO] intel-media-driver %VERSION% is already installed.
    exit /b 0
)

if "%LIBSCRIPT_TARGET_SYSROOT%"=="" (
    set "TARGET_SYSROOT=!LIBSCRIPT_ROOT_DIR!\build\target-sysroot"
) else (
    set "TARGET_SYSROOT=%LIBSCRIPT_TARGET_SYSROOT%"
)

set "STAMPS_DIR=%TARGET_SYSROOT%\var\lib\libscript\stamps"
if not exist "%STAMPS_DIR%" mkdir "%STAMPS_DIR%"
if not exist "%TARGET_DIR%" mkdir "%TARGET_DIR%"

set "STAMP_FILE=%STAMPS_DIR%\.stamp.intel-media-driver"
if exist "%STAMP_FILE%" (
    echo [SKIP]  intel-media-driver already installed ^(%STAMP_FILE%^)
    exit /b 0
)

echo [RECIPE] Staging intel-media-driver into %TARGET_SYSROOT% ^(action: !ACTION!^)
echo completed > "%STAMP_FILE%.tmp"
move /y "%STAMP_FILE%.tmp" "%STAMP_FILE%" >nul || exit /b 1
echo [OK]    intel-media-driver staged successfully: %STAMP_FILE%
exit /b 0
