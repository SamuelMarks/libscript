@echo off
REM # cli.cmd
REM
REM ## Overview
REM Storage component CLI for Object Storage (buckets) operations on Windows.
REM
REM ## Usage
REM libscript storage [create|delete|list|sync] [--cloud aws|gcp|azure] [--bucket name]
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
if "!LIBSCRIPT_BUCKET!"=="" set "LIBSCRIPT_BUCKET="
if "!LIBSCRIPT_SYNC_DIR!"=="" set "LIBSCRIPT_SYNC_DIR="
if "!LIBSCRIPT_STORAGE_PUBLIC_WEB!"=="" set "LIBSCRIPT_STORAGE_PUBLIC_WEB="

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
    if /i not "!_a!"=="storage" (
        set "CMD=!_a!"
        set "_PA_POS=1"
    )
) else if /i "!_a!"=="storage" (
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
) else if "!_a!"=="--bucket" (
    set "LIBSCRIPT_BUCKET=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--local-dir" (
    set "LIBSCRIPT_SYNC_DIR=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--public-web" (
    set "LIBSCRIPT_STORAGE_PUBLIC_WEB=true"
) else if "!_a:~0,8!"=="--cloud=" (
    set "LIBSCRIPT_CLOUD=!_a:~8!"
) else if "!_a:~0,9!"=="--bucket=" (
    set "LIBSCRIPT_BUCKET=!_a:~9!"
) else if "!_a:~0,12!"=="--local-dir=" (
    set "LIBSCRIPT_SYNC_DIR=!_a:~12!"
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
    echo Error: Missing command for storage ^(create^|delete^|list^|sync^). >&2
    exit /b 1
)

if /i "%CMD%"=="install" (
    echo Cloud components are operational wrappers and do not require installation.
    exit /b 0
)
if /i "%CMD%"=="test" (
    echo Running mock test for storage...
    exit /b 0
)

if "%CMD%"=="create" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="delete" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="list" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="sync" (call :execute & exit /b !errorlevel!)

echo Error: Unknown storage command '%CMD%' >&2
exit /b 1

REM ## execute
REM Executes the primary orchestration workflow for this script.
:execute
if "%LIBSCRIPT_CLOUD%"=="" (
    echo Error: --cloud ^(or LIBSCRIPT_CLOUD^) is required. >&2
    exit /b 1
)

if "%CMD%"=="list" (
    call "!SCRIPT_DIR!\api.cmd" :libscript_storage_list "%LIBSCRIPT_CLOUD%"
    exit /b !ERRORLEVEL!
)

if "%LIBSCRIPT_BUCKET%"=="" (
    echo Error: --bucket ^(or LIBSCRIPT_BUCKET^) is required for %CMD%. >&2
    exit /b 1
)

if "%CMD%"=="create" (
    call "!SCRIPT_DIR!\api.cmd" :libscript_storage_create "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_BUCKET%" "%LIBSCRIPT_STORAGE_PUBLIC_WEB%"
    exit /b !ERRORLEVEL!
)
if "%CMD%"=="delete" (
    call "!SCRIPT_DIR!\api.cmd" :libscript_storage_delete "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_BUCKET%"
    exit /b !ERRORLEVEL!
)
if "%CMD%"=="sync" (
    if "%LIBSCRIPT_SYNC_DIR%"=="" (
        echo Error: --local-dir ^(or LIBSCRIPT_SYNC_DIR^) is required for sync. >&2
        exit /b 1
    )
    call "!SCRIPT_DIR!\api.cmd" :libscript_storage_sync "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_BUCKET%" "%LIBSCRIPT_SYNC_DIR%"
    exit /b !ERRORLEVEL!
)

exit /b 0
