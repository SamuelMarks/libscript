@echo off
REM # cli.cmd
REM
REM ## Overview
REM Volume component CLI for Block Storage operations on Windows.
REM
REM ## Usage
REM libscript volume [create|delete|list|attach|detach] [--cloud aws|gcp|azure] [--volume-id id] [--name name] [--size gb] [--zone zone] [--type type] [--node-id id] [--device path]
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
if "!LIBSCRIPT_CLOUD!"=="" set "LIBSCRIPT_CLOUD="
if "!LIBSCRIPT_VOLUME_ID!"=="" set "LIBSCRIPT_VOLUME_ID="
if "!LIBSCRIPT_VOLUME_SIZE!"=="" set "LIBSCRIPT_VOLUME_SIZE="
if "!LIBSCRIPT_VOLUME_NAME!"=="" set "LIBSCRIPT_VOLUME_NAME="
if "!LIBSCRIPT_VOLUME_ZONE!"=="" set "LIBSCRIPT_VOLUME_ZONE="
if "!LIBSCRIPT_VOLUME_TYPE!"=="" set "LIBSCRIPT_VOLUME_TYPE="
if "!LIBSCRIPT_NODE_ID!"=="" set "LIBSCRIPT_NODE_ID="
if "!LIBSCRIPT_DEVICE!"=="" set "LIBSCRIPT_DEVICE="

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
    if /i not "!_a!"=="volume" (
        set "CMD=!_a!"
        set "_PA_POS=1"
    )
) else if /i "!_a!"=="volume" (
    set "_SHIFT=1"
) else if /i "!_a!"=="install" (
    set "_SHIFT=1"
) else if /i "!_a!"=="test" (
    set "_SHIFT=1"
) else if /i "!_a!"=="setup" (
    set "_SHIFT=1"
) else if /i "!_a!"=="uninstall" (
    set "_SHIFT=1"
) else if "!_a!"=="--cloud" (
    set "LIBSCRIPT_CLOUD=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--volume-id" (
    set "LIBSCRIPT_VOLUME_ID=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--size" (
    set "LIBSCRIPT_VOLUME_SIZE=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--name" (
    set "LIBSCRIPT_VOLUME_NAME=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--zone" (
    set "LIBSCRIPT_VOLUME_ZONE=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--type" (
    set "LIBSCRIPT_VOLUME_TYPE=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--node-id" (
    set "LIBSCRIPT_NODE_ID=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--device" (
    set "LIBSCRIPT_DEVICE=%~2"
    set "_SHIFT=2"
) else if "!_a:~0,8!"=="--cloud=" (
    set "LIBSCRIPT_CLOUD=!_a:~8!"
) else if "!_a:~0,12!"=="--volume-id=" (
    set "LIBSCRIPT_VOLUME_ID=!_a:~12!"
) else if "!_a:~0,7!"=="--size=" (
    set "LIBSCRIPT_VOLUME_SIZE=!_a:~7!"
) else if "!_a:~0,7!"=="--name=" (
    set "LIBSCRIPT_VOLUME_NAME=!_a:~7!"
) else if "!_a:~0,7!"=="--zone=" (
    set "LIBSCRIPT_VOLUME_ZONE=!_a:~7!"
) else if "!_a:~0,7!"=="--type=" (
    set "LIBSCRIPT_VOLUME_TYPE=!_a:~7!"
) else if "!_a:~0,10!"=="--node-id=" (
    set "LIBSCRIPT_NODE_ID=!_a:~10!"
) else if "!_a:~0,9!"=="--device=" (
    set "LIBSCRIPT_DEVICE=!_a:~9!"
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
    echo Error: Missing command for volume ^(create^|delete^|list^|attach^|detach^). >&2
    exit /b 1
)

if /i "%CMD%"=="install" (
    echo Cloud components are operational wrappers and do not require installation.
    exit /b 0
)
if /i "%CMD%"=="test" (
    echo Running mock test for volume...
    exit /b 0
)

if "%CMD%"=="create" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="delete" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="list" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="attach" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="detach" (call :execute & exit /b !errorlevel!)

echo Error: Unknown volume command '%CMD%' >&2
exit /b 1

REM ## execute
REM Executes the primary orchestration workflow for this script.
:execute
if "%LIBSCRIPT_CLOUD%"=="" (
    echo Error: --cloud ^(or LIBSCRIPT_CLOUD^) is required. >&2
    exit /b 1
)

if "%CMD%"=="list" (
    call "!SCRIPT_DIR!\api.cmd" :libscript_volume_list "%LIBSCRIPT_CLOUD%"
    exit /b !ERRORLEVEL!
)

if "%CMD%"=="create" (
    call "!SCRIPT_DIR!\api.cmd" :libscript_volume_create "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_VOLUME_SIZE%" "%LIBSCRIPT_VOLUME_ZONE%" "%LIBSCRIPT_VOLUME_TYPE%" "%LIBSCRIPT_VOLUME_NAME%"
    exit /b !ERRORLEVEL!
)

if "%CMD%"=="delete" (
    if "%LIBSCRIPT_VOLUME_ID%"=="" (
        echo Error: --volume-id ^(or LIBSCRIPT_VOLUME_ID^) is required for %CMD%. >&2
        exit /b 1
    )
    call "!SCRIPT_DIR!\api.cmd" :libscript_volume_delete "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_VOLUME_ID%"
    exit /b !ERRORLEVEL!
)

if "%CMD%"=="attach" (
    if "%LIBSCRIPT_VOLUME_ID%"=="" (
        echo Error: --volume-id ^(or LIBSCRIPT_VOLUME_ID^) is required for %CMD%. >&2
        exit /b 1
    )
    call "!SCRIPT_DIR!\api.cmd" :libscript_volume_attach "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_VOLUME_ID%" "%LIBSCRIPT_NODE_ID%" "%LIBSCRIPT_DEVICE%"
    exit /b !ERRORLEVEL!
)

if "%CMD%"=="detach" (
    if "%LIBSCRIPT_VOLUME_ID%"=="" (
        echo Error: --volume-id ^(or LIBSCRIPT_VOLUME_ID^) is required for %CMD%. >&2
        exit /b 1
    )
    call "!SCRIPT_DIR!\api.cmd" :libscript_volume_detach "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_VOLUME_ID%" "%LIBSCRIPT_NODE_ID%"
    exit /b !ERRORLEVEL!
)

exit /b 0
