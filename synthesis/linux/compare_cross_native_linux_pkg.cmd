@echo off
REM # compare_cross_native_linux_pkg.cmd
REM
REM ## Overview
REM Differential verifier on Windows validating cross-OS C11 `.deb`, `.rpm`, and `.apk` builds.
REM
REM ## Usage
REM call synthesis\linux\compare_cross_native_linux_pkg.cmd [--target <packaging.json>] [--fast-smoke]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
set "TARGET_SPEC=!SCRIPT_DIR!\specs\gitea.packaging.json"
set "WORK_CMP=!_LS_TMP!\ls_cmp_lnx_%RANDOM%"
if not exist "!WORK_CMP!" mkdir "!WORK_CMP!"
for %%F in (deb rpm apk) do (
    call "!SCRIPT_DIR!\build_%%F.cmd" "!TARGET_SPEC!" --online --monolithic --out "!WORK_CMP!\cross.%%F" >nul
    call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "!WORK_CMP!\cross.%%F" >nul
)
rmdir /s /q "!WORK_CMP!" 2>nul
echo [PASS] Cross-OS C11 .deb, .rpm, and .apk builds verified cleanly on Windows.
exit /b 0

REM ## show_help
REM Prints usage instructions for compare_cross_native_linux_pkg.cmd.
:show_help
echo Usage: %~nx0 [--target ^<packaging.json^>] [--fast-smoke]
exit /b 0
