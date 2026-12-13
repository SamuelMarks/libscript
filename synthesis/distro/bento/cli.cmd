@echo off
REM # cli.cmd
REM
REM ## Overview
REM Command-line interface entry point for Bento Builder stack on Windows, supporting standard Version
REM Manager verbs via component_core.cmd plus build, box, and register delegation to setup_generic.cmd.
REM
REM ## Usage
REM synthesis\distro\bento\cli.cmd [install|build|box|register|test|ls|use|uninstall] [args...]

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
if "!BENTO_BUILDER_TARGET_OS!"=="" set "BENTO_BUILDER_TARGET_OS="

if /i "%~1"=="build" ( call :dispatch_bento_action %* & exit /b !errorlevel! )
if /i "%~1"=="box" ( call :dispatch_bento_action %* & exit /b !errorlevel! )
if /i "%~1"=="register" ( call :dispatch_bento_action %* & exit /b !errorlevel! )

REM wincheck disable=CMD2013
set "PACKAGE_NAME=bento-builder"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" %*
exit /b !ERRORLEVEL!

REM ## dispatch_bento_action
REM Parses build/box/register flags and dispatches to setup_generic.cmd.
:dispatch_bento_action
REM wincheck disable=CMD2013
set "ACTION=%~1"
call :parse_bento_args_init %*
goto :run_bento_setup

REM ## parse_bento_args_init
REM Advances past the initial action verb before parsing flags.
:parse_bento_args_init
shift
goto :parse_bento_args

REM ## parse_bento_args
REM Iterates through remaining CLI arguments for build/box/register actions.
:parse_bento_args
if "%~1"=="" exit /b 0
set "_BA=%~1"
set "_BA2=%~2"
set "_SHIFT=1"
if /i "!_BA!"=="--bento-dir" (
    REM wincheck disable=CMD2013
    set "BENTO_DIR=!_BA2!"
    set "_SHIFT=2"
) else if /i "!_BA:~0,12!"=="--bento-dir=" (
    REM wincheck disable=CMD2013
    set "BENTO_DIR=!_BA:~12!"
) else if /i "!_BA!"=="--force" (
    REM wincheck disable=CMD2013
    set "BENTO_BUILDER_FORCE_REBUILD=1"
) else if /i "!_BA!"=="--force-rebuild" (
    REM wincheck disable=CMD2013
    set "BENTO_BUILDER_FORCE_REBUILD=1"
) else if "!_BA:~0,1!"=="-" (
    set "_SHIFT=1"
) else (
    if "!BENTO_BUILDER_TARGET_OS!"=="" set "BENTO_BUILDER_TARGET_OS=!_BA!"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_bento_args

REM ## run_bento_setup
REM Invokes setup_generic.cmd with parsed ACTION and BENTO_BUILDER_* variables.
:run_bento_setup
set "STACK="
call "!SCRIPT_DIR!\setup_generic.cmd"
exit /b !ERRORLEVEL!
