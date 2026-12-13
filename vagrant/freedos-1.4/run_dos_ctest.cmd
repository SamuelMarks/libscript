@echo off
REM # run_dos_ctest.cmd
REM
REM ## Overview
REM Stages DOS32A.EXE / DOS4GW.EXE and LE/MZ test binaries into the bento/freedos-1.4 Vagrant guest
REM over COM1 on Windows, restores vanilla snapshot idempotently, and emits structured CTest JSON.
REM
REM ## Usage
REM vagrant\freedos-1.4\run_dos_ctest.cmd [--suite=<name>] [--le-bin=<path>] [--out=<json>] [--dry-run]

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

REM wincheck disable=CMD2013
set "DOS_VAGRANT_DIR=!SCRIPT_DIR!"
REM wincheck disable=CMD2013
set "DOS_BOX_NAME=freedos-1.4"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\vagrant\_common\dos_ctest_common.cmd" %*
exit /b !ERRORLEVEL!
