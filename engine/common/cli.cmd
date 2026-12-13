@echo off
REM # LibScript CLI Utility Module (Windows Batch)
REM ## Overview
REM This module provides reusable CLI utilities for LibScript components, primarily focused on consistent argument parsing and standardized output.
REM ## Usage
REM Call this script in your component's `cli.cmd`. ```batch call "!LIBSCRIPT_ROOT_DIR!\engine\common\cli.cmd" :parse_args %* ```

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

if "%~1"=="" exit /b 0
set "_CLI_DISPATCH=%~1"
if /i "!_CLI_DISPATCH!"=="help" set "_CLI_DISPATCH=:help"
if /i "!_CLI_DISPATCH!"=="--help" (call :help & exit /b !errorlevel!)
if /i "!_CLI_DISPATCH!"=="-h" (call :help & exit /b !errorlevel!)
goto !_CLI_DISPATCH!

REM ## help
REM Displays usage assistance.
:help
goto :--help

REM ## --help
REM Alias label forwarding --help to -h usage output.
:--help
goto :-h

REM ## -h
REM Prints CLI usage syntax and exits cleanly.
:-h
echo Usage: %~n0 [command] [options]
exit /b 0

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
set "USE_DEFAULT_TAGS=true"
set "CUSTOM_TAGS="
set "BOOTSTRAP_SCRIPT="
set "DRY_RUN=false"
set "ARGS="
goto :parse_loop

REM ## parse_loop
REM Parses command-line arguments and populates configuration variables.
:parse_loop
set "_CLI_NEXT=:parse_done"
set "_CLI_SHIFT=0"
if not "%~2"=="" (
    set "_CLI_NEXT=:parse_loop"
    set "current_arg=%~2"
    set "_next_val=%~3"
    if /i "!current_arg!"=="--help" (
        echo Usage: [OPTIONS]
        exit /b 0
    )
    if /i "!current_arg!"=="-h" (
        echo Usage: [OPTIONS]
        exit /b 0
    )
    if /i "!current_arg!"=="--no-default-tags" (
        set "USE_DEFAULT_TAGS=false"
        set "_CLI_SHIFT=1"
    ) else if /i "!current_arg!"=="--tags" (
        if defined CUSTOM_TAGS (
            set "CUSTOM_TAGS=!CUSTOM_TAGS! !_next_val!"
        ) else (
            set "CUSTOM_TAGS=!_next_val!"
        )
        set "_CLI_SHIFT=2"
    ) else if /i "!current_arg!"=="--bootstrap" (
        set "BOOTSTRAP_SCRIPT=!_next_val!"
        set "_CLI_SHIFT=2"
    ) else if /i "!current_arg!"=="--dry-run" (
        set "DRY_RUN=true"
        set "_CLI_SHIFT=1"
    ) else (
        if defined ARGS (
            set "ARGS=!ARGS! !current_arg!"
        ) else (
            set "ARGS=!current_arg!"
        )
        set "_CLI_SHIFT=1"
    )
)
if "!_CLI_SHIFT!"=="1" shift
if "!_CLI_SHIFT!"=="2" (
    shift
    shift
)
goto !_CLI_NEXT!

REM ## parse_done
REM Exports parsed CLI argument variables to the parent scope and exits.
:parse_done
endlocal & set "USE_DEFAULT_TAGS=%USE_DEFAULT_TAGS%" & set "CUSTOM_TAGS=%CUSTOM_TAGS%" & set "BOOTSTRAP_SCRIPT=%BOOTSTRAP_SCRIPT%" & set "DRY_RUN=%DRY_RUN%" & set "ARGS=%ARGS%"
exit /b 0




