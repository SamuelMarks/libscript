@echo off
REM # cli.cmd
REM
REM ## Overview
REM CDN component CLI for website distribution operations on Windows.
REM
REM ## Usage
REM libscript cdn [create|delete|list|invalidate] [--cloud aws|gcp|azure] [--bucket name] [--domain custom.tld] [--cert-id id]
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
if "!LIBSCRIPT_DOMAIN!"=="" set "LIBSCRIPT_DOMAIN="
if "!LIBSCRIPT_CERT_ID!"=="" set "LIBSCRIPT_CERT_ID="
if "!LIBSCRIPT_DIST_ID!"=="" set "LIBSCRIPT_DIST_ID="
if "!LIBSCRIPT_PATHS!"=="" set "LIBSCRIPT_PATHS="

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
    if /i not "!_a!"=="cdn" (
        set "CMD=!_a!"
        set "_PA_POS=1"
    )
) else if /i "!_a!"=="cdn" (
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
) else if "!_a!"=="--domain" (
    set "LIBSCRIPT_DOMAIN=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--cert-id" (
    set "LIBSCRIPT_CERT_ID=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--dist-id" (
    set "LIBSCRIPT_DIST_ID=%~2"
    set "_SHIFT=2"
) else if "!_a!"=="--paths" (
    set "LIBSCRIPT_PATHS=%~2"
    set "_SHIFT=2"
) else if "!_a:~0,8!"=="--cloud=" (
    set "LIBSCRIPT_CLOUD=!_a:~8!"
) else if "!_a:~0,9!"=="--bucket=" (
    set "LIBSCRIPT_BUCKET=!_a:~9!"
) else if "!_a:~0,9!"=="--domain=" (
    set "LIBSCRIPT_DOMAIN=!_a:~9!"
) else if "!_a:~0,10!"=="--cert-id=" (
    set "LIBSCRIPT_CERT_ID=!_a:~10!"
) else if "!_a:~0,10!"=="--dist-id=" (
    set "LIBSCRIPT_DIST_ID=!_a:~10!"
) else if "!_a:~0,8!"=="--paths=" (
    set "LIBSCRIPT_PATHS=!_a:~8!"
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
    echo Error: Missing command for cdn ^(create^|delete^|list^|invalidate^). >&2
    exit /b 1
)

if /i "%CMD%"=="install" (
    echo Cloud components are operational wrappers and do not require installation.
    exit /b 0
)
if /i "%CMD%"=="test" (
    echo Running mock test for cdn...
    exit /b 0
)

if "%CMD%"=="create" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="delete" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="list" (call :execute & exit /b !errorlevel!)
if "%CMD%"=="invalidate" (call :execute & exit /b !errorlevel!)

echo Error: Unknown cdn command '%CMD%' >&2
exit /b 1

REM ## execute
REM Executes the primary orchestration workflow for this script.
:execute
if "%LIBSCRIPT_CLOUD%"=="" (
    echo Error: --cloud ^(or LIBSCRIPT_CLOUD^) is required. >&2
    exit /b 1
)

if "%CMD%"=="list" (
    call "!SCRIPT_DIR!\api.cmd" :libscript_cdn_list "%LIBSCRIPT_CLOUD%"
    exit /b !ERRORLEVEL!
)

if "%CMD%"=="create" (
    if "%LIBSCRIPT_BUCKET%"=="" (
        echo Error: --bucket ^(or LIBSCRIPT_BUCKET^) is required for %CMD%. >&2
        exit /b 1
    )
    call "!SCRIPT_DIR!\api.cmd" :libscript_cdn_create "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_BUCKET%" "%LIBSCRIPT_DOMAIN%" "%LIBSCRIPT_CERT_ID%"
    exit /b !ERRORLEVEL!
)

if "%CMD%"=="delete" (
    if "%LIBSCRIPT_DIST_ID%"=="" (
        echo Error: --dist-id ^(or LIBSCRIPT_DIST_ID^) is required for %CMD%. >&2
        exit /b 1
    )
    call "!SCRIPT_DIR!\api.cmd" :libscript_cdn_delete "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_DIST_ID%"
    exit /b !ERRORLEVEL!
)

if "%CMD%"=="invalidate" (
    if "%LIBSCRIPT_DIST_ID%"=="" (
        echo Error: --dist-id ^(or LIBSCRIPT_DIST_ID^) is required for %CMD%. >&2
        exit /b 1
    )
    call "!SCRIPT_DIR!\api.cmd" :libscript_cdn_invalidate "%LIBSCRIPT_CLOUD%" "%LIBSCRIPT_DIST_ID%" "%LIBSCRIPT_PATHS%"
    exit /b !ERRORLEVEL!
)

exit /b 0
