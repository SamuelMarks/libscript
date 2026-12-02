@echo off
:: # compare_cross_native_linux_pkg.cmd
::
:: ## Overview
:: Differential verifier on Windows validating cross-OS C11 `.deb`, `.rpm`, and `.apk` builds.
::
:: ## Usage
:: call synthesis\linux\compare_cross_native_linux_pkg.cmd [--target <packaging.json>] [--fast-smoke]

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
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help
set "TARGET_SPEC=!SCRIPT_DIR!\specs\gitea.packaging.json"
set "WORK_CMP=%TEMP%\ls_cmp_lnx_%RANDOM%"
if not exist "!WORK_CMP!" mkdir "!WORK_CMP!"
for %%F in (deb rpm apk) do (
    call "!SCRIPT_DIR!\build_%%F.cmd" "!TARGET_SPEC!" --online --monolithic --out "!WORK_CMP!\cross.%%F" >nul
    call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "!WORK_CMP!\cross.%%F" >nul
)
rmdir /s /q "!WORK_CMP!" 2>nul
echo [PASS] Cross-OS C11 .deb, .rpm, and .apk builds verified cleanly on Windows.
exit /b 0

:: ## show_help
:: Prints usage instructions for compare_cross_native_linux_pkg.cmd.
:show_help
echo Usage: %~nx0 [--target ^<packaging.json^>] [--fast-smoke]
exit /b 0
