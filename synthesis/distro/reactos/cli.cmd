@echo off
REM # cli.cmd
REM
REM ## Overview
REM CLI entrypoint for the reactos-distro synthesizer component on Windows.
REM
REM ## Usage
REM synthesis\distro\reactos\cli.cmd <assemble|live|install|ls|ls-remote|use|uninstall> [args]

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

if /I "%~1"=="assemble" ( call :do_assemble %* & exit /b !errorlevel! )
if /I "%~1"=="live" ( call :do_live %* & exit /b !errorlevel! )

REM wincheck disable=CMD2013
set "PACKAGE_NAME=reactos-distro"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" %*
exit /b !errorlevel!

REM ## do_assemble
REM Shifts past the assemble verb and dispatches remaining arguments to assemble.cmd.
:do_assemble
shift
call "!SCRIPT_DIR!\assemble.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_live
REM Shifts past the live verb and dispatches remaining arguments to live_reactos.cmd.
:do_live
shift
call "!SCRIPT_DIR!\live_reactos.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!
