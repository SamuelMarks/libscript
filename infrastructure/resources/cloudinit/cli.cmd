@echo off
REM # cli.cmd
REM
REM ## Overview
REM Cloud-init component CLI for generating OS configurations on Windows.
REM
REM ## Usage
REM libscript cloudinit generate-mount [--device path] [--mount-point path] [--fs-type type]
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
if "!LIBSCRIPT_DEVICE!"=="" set "LIBSCRIPT_DEVICE="
if "!LIBSCRIPT_MOUNT_POINT!"=="" set "LIBSCRIPT_MOUNT_POINT="
if "!LIBSCRIPT_FS_TYPE!"=="" set "LIBSCRIPT_FS_TYPE="

set "CMD="
set "_PA_POS=0"
set "_PA_ERR=0"
call :parse_args %*
if "!_PA_ERR!"=="1" exit /b 1
goto :validate_args

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_a=%~1"
set "_SHIFT=1"
if "!_PA_POS!"=="0" (
    if /i not "!_a!"=="cloudinit" (
        set "CMD=!_a!"
        set "_PA_POS=1"
    )
) else if /i "!_a!"=="cloudinit" (
    set "_SHIFT=1"
) else if "!_a!"=="--device" (
    set "LIBSCRIPT_DEVICE=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--mount-point" (
    set "LIBSCRIPT_MOUNT_POINT=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--fs-type" (
    set "LIBSCRIPT_FS_TYPE=%~2"
    set "_SHIFT=2"
) else if "!_a:~0,9!"=="--device=" (
    set "LIBSCRIPT_DEVICE=!_a:~9!"
) else if "!_a:~0,14!"=="--mount-point=" (
    set "LIBSCRIPT_MOUNT_POINT=!_a:~14!"
) else if "!_a:~0,10!"=="--fs-type=" (
    set "LIBSCRIPT_FS_TYPE=!_a:~10!"
) else (
    echo Error: Unknown argument '%~1' >&2
    set "_PA_ERR=1"
    exit /b 1
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## validate_args
REM Validates required command-line arguments and configuration parameters.
:validate_args
if "%CMD%"=="" (
    echo Error: Missing command for cloudinit ^(generate-mount^). >&2
    exit /b 1
)

if /i "%CMD%"=="install" (
    echo Cloud components are operational wrappers and do not require installation.
    exit /b 0
)
if /i "%CMD%"=="test" (
    echo Running mock test for cloudinit...
    exit /b 0
)

if "%CMD%"=="generate-mount" (call :execute & exit /b !errorlevel!)

echo Error: Unknown cloudinit command '%CMD%' >&2
exit /b 1

REM ## execute
REM Executes the primary orchestration workflow for this script.
:execute
call "!SCRIPT_DIR!\api.cmd" :libscript_cloudinit_generate_mount "%LIBSCRIPT_DEVICE%" "%LIBSCRIPT_MOUNT_POINT%" "%LIBSCRIPT_FS_TYPE%"
exit /b %errorlevel%
