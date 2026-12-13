@echo off
REM # cli.cmd
REM
REM ## Overview
REM CLI router for idempotent multicloud VM/distro/unikernel image import on Windows across AWS, Azure, and GCP.
REM
REM ## Usage
REM cli.cmd <aws|azure|gcp|distro|register|test> [options...]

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

set "SUB=%~1"
if /i "!SUB!"=="image-import" (
    set "SUB=%~2"
    shift
)
if "!SUB!"=="" (call :show_help & exit /b !errorlevel!)
if /i "!SUB!"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "!SUB!"=="-h" (call :show_help & exit /b !errorlevel!)
set "_DRIVER="
if /i "!SUB!"=="aws" set "_DRIVER=!SCRIPT_DIR!\aws_import.cmd"
if /i "!SUB!"=="azure" set "_DRIVER=!SCRIPT_DIR!\azure_import.cmd"
if /i "!SUB!"=="gcp" set "_DRIVER=!SCRIPT_DIR!\gcp_import.cmd"
if /i "!SUB!"=="distro" set "_DRIVER=!SCRIPT_DIR!\distro_import.cmd"
if /i "!SUB!"=="register" set "_DRIVER=!SCRIPT_DIR!\distro_import.cmd"
if /i "!SUB!"=="multicloud" set "_DRIVER=!SCRIPT_DIR!\distro_import.cmd"
if /i "!SUB!"=="test" set "_DRIVER=!SCRIPT_DIR!\test.cmd"
if "!_DRIVER!"=="" (
    echo [ERROR] Unsupported image-import action: !SUB! >&2
    exit /b 1
)
shift
goto :exec_driver

REM ## exec_driver
REM Invokes the selected image-import driver script with shifted positional parameters.
:exec_driver
call "!_DRIVER!" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## show_help
REM Displays CLI help for image-import.
:show_help
echo Usage: cli.cmd ^<aws^|azure^|gcp^|distro^|register^|test^> [--disk=^<path^> ^| --distro=^<target^> --profile=^<preset^>] [--name=^<image_name^>] [--dry-run]
exit /b 0
