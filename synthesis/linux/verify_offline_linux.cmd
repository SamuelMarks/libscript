@echo off
:: # verify_offline_linux.cmd
::
:: ## Overview
:: Validates an offline air-gapped `.deb`, `.rpm`, and/or `.apk` package suite on Windows
:: against the 5-point Enterprise Air-Gapped Deployment Checklist.
::
:: ## Usage
:: call synthesis\linux\verify_offline_linux.cmd [--deb <file.deb>] [--rpm <file.rpm>] [--apk <file.apk>]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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
if exist "!d!\libscript.cmd" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
if exist "!d!\ROOT" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "DEB_PATH="
set "RPM_PATH="
set "APK_PATH="
goto :parse_args

:: ## parse_args
:: Parses CLI flags for verify_offline_linux.cmd.
:parse_args
if "%~1"=="" goto :run_verify
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help
if /i "%~1"=="--deb" ( set "DEB_PATH=%~2" & shift & shift & goto :parse_args )
if /i "%~1"=="--rpm" ( set "RPM_PATH=%~2" & shift & shift & goto :parse_args )
if /i "%~1"=="--apk" ( set "APK_PATH=%~2" & shift & shift & goto :parse_args )
shift
goto :parse_args

:: ## show_help
:: Prints usage instructions for verify_offline_linux.cmd.
:show_help
echo Usage: %~nx0 [--deb ^<file.deb^>] [--rpm ^<file.rpm^>] [--apk ^<file.apk^>]
exit /b 0

:: ## run_verify
:: Validates non-empty artifacts via linux_pkg_validation.cmd.
:run_verify
if not "!DEB_PATH!"=="" call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "!DEB_PATH!" --mode offline
if errorlevel 1 exit /b 1
if not "!RPM_PATH!"=="" call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "!RPM_PATH!" --mode offline
if errorlevel 1 exit /b 1
if not "!APK_PATH!"=="" call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "!APK_PATH!" --mode offline
if errorlevel 1 exit /b 1
echo [PASS] All requested Linux offline air-gapped packages satisfied the Enterprise Checklist.
exit /b 0
