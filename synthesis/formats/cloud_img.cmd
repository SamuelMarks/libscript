@echo off
REM # cloud_img.cmd
REM ## Overview
REM Unified public cloud image packaging driver on Windows, dispatching to AWS AMI, Azure VHD, and GCP image builders.
REM ## Usage
REM call synthesis\formats\cloud_img.cmd [--provider=aws|azure|gcp|all] [input_raw] [out_dir]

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

set "PROVIDER=all"
set "INPUT=!LIBSCRIPT_ROOT_DIR!\build\target.img"
set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\build\cloud_images"
call :parse_loop %*
goto :run_pkg

REM ## parse_loop
REM Parses command-line arguments and populates configuration variables.
:parse_loop
if "%~1"=="" exit /b 0
if /i "%~1"=="--provider=aws" (
    set "PROVIDER=aws"
) else if /i "%~1"=="--provider=azure" (
    set "PROVIDER=azure"
) else if /i "%~1"=="--provider=gcp" (
    set "PROVIDER=gcp"
) else if /i "%~1"=="aws" (
    set "PROVIDER=aws"
) else if /i "%~1"=="azure" (
    set "PROVIDER=azure"
) else if /i "%~1"=="gcp" (
    set "PROVIDER=gcp"
) else if exist "%~1" (
    set "INPUT=%~1"
) else (
    set "OUT_DIR=%~1"
)
shift
goto :parse_loop

REM ## run_pkg
REM Validates arguments and dispatches cloud image packaging.
:run_pkg
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"

echo [CLOUD-IMG] Packaging cloud images for provider: %PROVIDER%...

if /i "%PROVIDER%"=="aws" ( call :do_aws & exit /b !errorlevel! )
if /i "%PROVIDER%"=="azure" ( call :do_azure & exit /b !errorlevel! )
if /i "%PROVIDER%"=="gcp" ( call :do_gcp & exit /b !errorlevel! )
goto :do_all

REM ## do_all
REM Executes packaging or repository generation across all supported formats.
:do_all
call "!SCRIPT_DIR!\aws_ami.cmd" "%INPUT%" "%OUT_DIR%\aws-ebs-root.raw"
call "!SCRIPT_DIR!\azure_vhd.cmd" "%INPUT%" "%OUT_DIR%\disk.vhd"
call "!SCRIPT_DIR!\gcp_image.cmd" "%INPUT%" "%OUT_DIR%\gcp-disk.raw.tar.gz"
goto finish

REM ## do_aws
REM Builds and uploads a machine image for Amazon Web Services (AMI).
:do_aws
call "!SCRIPT_DIR!\aws_ami.cmd" "%INPUT%" "%OUT_DIR%\aws-ebs-root.raw"
goto finish

REM ## do_azure
REM Builds and uploads a VHD image for Microsoft Azure.
:do_azure
call "!SCRIPT_DIR!\azure_vhd.cmd" "%INPUT%" "%OUT_DIR%\disk.vhd"
goto finish

REM ## do_gcp
REM Builds and uploads a compute image for Google Cloud Platform (GCP).
:do_gcp
call "!SCRIPT_DIR!\gcp_image.cmd" "%INPUT%" "%OUT_DIR%\gcp-disk.raw.tar.gz"
goto finish

REM ## finish
REM Completes operation and exits with success status.
:finish
echo [OK] Cloud packaging completed under: %OUT_DIR%
exit /b 0
