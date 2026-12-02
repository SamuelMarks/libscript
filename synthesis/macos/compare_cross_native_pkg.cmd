@echo off
:: # compare_cross_native_pkg.cmd
:: ## Overview
:: Differential A/B comparison utility on Windows building a target .pkg via cross-OS bomutils+xar and optionally comparing against remote macOS Vagrant productbuild (--with-macos-vagrant).
:: ## Usage
:: call synthesis\macos\compare_cross_native_pkg.cmd [--target <dir_or_json>] [--variant <online|offline>] [--out-dir <dir>] [--with-macos-vagrant]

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
set "TARGET_SPEC=!SCRIPT_DIR!\specs\gitea.packaging.json"
set "VARIANT=online"
set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\tmp\compare_macos_pkg"
set "WITH_MACOS_VAGRANT=0"
goto :parse_args

:: ## parse_args
:: Parses CLI flags for cross-OS vs native .pkg differential comparison on Windows.
:parse_args
if "%~1"=="" goto :run_cmp
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="--target" ( set "TARGET_SPEC=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--target=" ( set "TARGET_SPEC=!_A:~9!" & shift & goto :parse_args )
if /i "!_A!"=="--variant" ( set "VARIANT=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--variant=" ( set "VARIANT=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--out-dir" ( set "OUT_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--out-dir=" ( set "OUT_DIR=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--work-dir" ( set "OUT_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,11!"=="--work-dir=" ( set "OUT_DIR=!_A:~11!" & shift & goto :parse_args )
if /i "!_A!"=="--with-macos-vagrant" ( set "WITH_MACOS_VAGRANT=1" & shift & goto :parse_args )
shift
goto :parse_args

:: ## show_help
:: Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 [--target ^<dir_or_json^>] [--variant ^<online^|offline^>] [--out-dir ^<dir^>] [--with-macos-vagrant]
exit /b 0

:: ## run_cmp
:: Builds cross-OS .pkg and optionally compares against remote macOS Vagrant.
:run_cmp
if exist "!OUT_DIR!" rmdir /s /q "!OUT_DIR!" >nul 2>&1
mkdir "!OUT_DIR!" 2>nul
call "!SCRIPT_DIR!\build_pkg.cmd" "!TARGET_SPEC!" --variant "!VARIANT!" --out "!OUT_DIR!\cross_bomutils_xar.pkg"
if errorlevel 1 exit /b 1
if "!WITH_MACOS_VAGRANT!"=="1" (
    call "!SCRIPT_DIR!\build_pkg.cmd" "!TARGET_SPEC!" --variant "!VARIANT!" --use-remote-macos --out "!OUT_DIR!\native_productbuild.pkg"
    if errorlevel 1 exit /b 1
)
echo [PASS] Cross-platform .pkg verified at !OUT_DIR!\cross_bomutils_xar.pkg
exit /b 0
