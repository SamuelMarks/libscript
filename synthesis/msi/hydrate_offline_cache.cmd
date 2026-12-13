@echo off
REM # synthesis/msi/hydrate_offline_cache.cmd
REM ## Overview
REM Windows Batch driver for hydrating and verifying the offline air-gapped artifact cache for LibScript installers.
REM ## Usage
REM call synthesis\msi\hydrate_offline_cache.cmd [OPTIONS] Options: --manifest <path>     Path to offline_bundle.json manifest --cache-dir <dir>     Target cache staging directory --verify-only         Verify SHA-256 integrity without downloading --wheels              Trigger Python wheels downloading --codebase            Fetch core codebase archive --help, -h            Show this help text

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
set "_DELEGATE_DISTRO=0"
call :prescan_distro %*
if "!_DELEGATE_DISTRO!"=="1" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\common\hydrate_distro_cache.cmd" --platform windows %*
    exit /b !ERRORLEVEL!
)

set "MANIFEST="
set "CACHE_DIR="
set "COMPONENT="
set "TARGET_PLATFORM="
set "VERIFY_ONLY="
set "WHEELS="
set "CODEBASE="
set "_SHOW_HELP=0"
set "_PARSE_ERR=0"
call :parse_args %*
if "!_PARSE_ERR!"=="1" exit /b 1
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :execute

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--manifest" (
    set "MANIFEST=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--cache-dir" (
    set "CACHE_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--component" (
    set "COMPONENT=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--platform" (
    set "TARGET_PLATFORM=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--verify-only" (
    set "VERIFY_ONLY=1"
) else if /i "!_A!"=="--wheels" (
    set "WHEELS=1"
) else if /i "!_A!"=="--codebase" (
    set "CODEBASE=1"
) else if /i "!_A!"=="--help" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="/?" (
    set "_SHOW_HELP=1"
    exit /b 0
) else (
    echo Error: Unknown option "%~1" >&2
    set "_PARSE_ERR=1"
    exit /b 1
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo Usage: %~nx0 [OPTIONS]
echo.
echo Options:
echo   --manifest ^<path^>     Path to offline_bundle.json manifest
echo   --cache-dir ^<dir^>     Target cache staging directory
echo   --component ^<name^>    Filter by component (mysql, redis, mongodb, python, nodejs, meilisearch, codebase, wheels, all)
echo   --verify-only         Verify SHA-256 integrity without downloading
echo   --wheels              Trigger Python wheels downloading
echo   --codebase            Fetch core codebase archive
echo   --help, -h            Show this help text
exit /b 0

REM ## execute
REM Executes the primary orchestration workflow for this script.
:execute
if defined TARGET_PLATFORM (
    if /i "!TARGET_PLATFORM:~0,6!"=="darwin" (
        set "_MAC_ARGS=--platform !TARGET_PLATFORM!"
        if not "!MANIFEST!"=="" set "_MAC_ARGS=!_MAC_ARGS! --manifest=!MANIFEST!"
        if not "!CACHE_DIR!"=="" set "_MAC_ARGS=!_MAC_ARGS! --cache-dir=!CACHE_DIR!"
        if not "!COMPONENT!"=="" set "_MAC_ARGS=!_MAC_ARGS! --component=!COMPONENT!"
        if "!VERIFY_ONLY!"=="1" set "_MAC_ARGS=!_MAC_ARGS! --verify-only"
        if "!WHEELS!"=="1" set "_MAC_ARGS=!_MAC_ARGS! --wheels"
        if "!CODEBASE!"=="1" set "_MAC_ARGS=!_MAC_ARGS! --codebase"
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\hydrate_offline_cache.cmd" !_MAC_ARGS!
        exit /b !errorlevel!
    )
)
set "PS_ARGS="
if not "%MANIFEST%"=="" set PS_ARGS=!PS_ARGS! -Manifest "%MANIFEST%"
if not "%CACHE_DIR%"=="" set PS_ARGS=!PS_ARGS! -CacheDir "%CACHE_DIR%"
if not "%COMPONENT%"=="" set PS_ARGS=!PS_ARGS! -Component "%COMPONENT%"
if "%VERIFY_ONLY%"=="1" set PS_ARGS=!PS_ARGS! -VerifyOnly
if "%WHEELS%"=="1" set PS_ARGS=!PS_ARGS! -Wheels
if "%CODEBASE%"=="1" set PS_ARGS=!PS_ARGS! -Codebase

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "!SCRIPT_DIR!\hydrate_offline_cache.ps1" !PS_ARGS!
exit /b %errorlevel%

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
