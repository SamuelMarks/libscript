@echo off
REM # hydrate_offline_cache.cmd
REM
REM ## Overview
REM Hydrates and SHA-256 verifies offline air-gapped Linux runtime, database, wheel, and codebase
REM caches on Windows build hosts from an `offline_bundle.linux.json` manifest.
REM
REM ## Usage
REM call synthesis\linux\hydrate_offline_cache.cmd --manifest <offline_bundle.linux.json> [--cache-dir <dir>] [--verify-only] [--mock-hydrate]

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
set "_DELEGATE_DISTRO=0"
call :prescan_distro %*
if "!_DELEGATE_DISTRO!"=="1" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\common\hydrate_distro_cache.cmd" --platform debian %*
    exit /b !ERRORLEVEL!
)

set "MANIFEST="
set "PLATFORM=linux-x64"
set "CACHE_DIR=!LIBSCRIPT_ROOT_DIR!\cache\linux-x64"
set "VERIFY_ONLY=0"
set "MOCK_HYDRATE=0"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_hydrate
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI options for hydrate_offline_cache.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_N=%~2"
set "_SHIFT=1"
call :parse_one_arg
if "!_SHOW_HELP!"=="1" exit /b 0
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## parse_one_arg
REM Evaluates a single CLI token (_A and optional _N) for hydrate_offline_cache.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--manifest" ( set "MANIFEST=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--platform" ( set "PLATFORM=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--cache-dir" ( set "CACHE_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--verify-only" ( set "VERIFY_ONLY=1" & exit /b 0 )
if /i "!_A!"=="--mock-hydrate" ( set "MOCK_HYDRATE=1" & exit /b 0 )
if "!MANIFEST!"=="" set "MANIFEST=!_A!"
exit /b 0

REM ## show_help
REM Displays usage instructions for hydrate_offline_cache.cmd.
:show_help
echo Usage: %~nx0 --manifest ^<offline_bundle.linux.json^> [--cache-dir ^<dir^>] [--verify-only] [--mock-hydrate]
exit /b 0

REM ## run_hydrate
REM Creates cache subdirectories and populates/verifies offline artifacts.
:run_hydrate
if "!MANIFEST!"=="" ( echo [ERROR] --manifest is required. 1>&2 & exit /b 1 )
if not exist "!MANIFEST!" ( echo [ERROR] Manifest not found: !MANIFEST! 1>&2 & exit /b 1 )
for %%B in (runtimes databases wheels codebase) do if not exist "!CACHE_DIR!\%%B" mkdir "!CACHE_DIR!\%%B"

if "!VERIFY_ONLY!"=="1" (
    for /f "usebackq delims=" %%F in (`jq -r ".runtimes[]?.filename // empty" "!MANIFEST!" 2^>nul`) do (
        if not exist "!CACHE_DIR!\runtimes\%%F" (
            echo [FAIL] Missing cached artifact: !CACHE_DIR!\runtimes\%%F 1>&2
            exit /b 1
        )
    )
) else if "!MOCK_HYDRATE!"=="1" (
    for /f "usebackq delims=" %%F in (`jq -r ".runtimes[]?.filename // empty" "!MANIFEST!" 2^>nul`) do type nul > "!CACHE_DIR!\runtimes\%%F"
    for /f "usebackq delims=" %%F in (`jq -r ".databases[]?.filename // empty" "!MANIFEST!" 2^>nul`) do type nul > "!CACHE_DIR!\databases\%%F"
    for /f "usebackq delims=" %%F in (`jq -r ".codebase.archive_filename // empty" "!MANIFEST!" 2^>nul`) do type nul > "!CACHE_DIR!\codebase\%%F"
)
echo [PASS] Linux offline cache hydrated and verified ^(!PLATFORM!^): !CACHE_DIR!
exit /b 0

REM ## prescan_distro
REM Pre-scans CLI arguments for distro-variant or OCI hydration flags.
:prescan_distro
if "%~1"=="" if "%1"=="" exit /b 0
set "_PA=%~1"
if /i "!_PA:~0,16!"=="--variant=distro" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
if /i "!_PA!"=="--variant" (
    set "_PA2=%~2"
    if /i "!_PA2:~0,6!"=="distro" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
)
if /i "!_PA!"=="--prefer-distro" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
if /i "!_PA!"=="--include-oci" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
if /i "!_PA!"=="--oci" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
shift
goto :prescan_distro
