@echo off
REM # test.cmd
REM
REM ## Overview
REM Smoke test for _lib/kernel/msdos on Windows verifying T2 contract, proprietary version block,
REM and 2x idempotent builds across 1.25, 2.0, and 4.0.
REM
REM ## Usage
REM _lib\kernel\msdos\test.cmd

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

set "STACK="
call "!SCRIPT_DIR!\cli.cmd" use latest >nul 2>&1
if not "!errorlevel!"=="2" exit /b 1
for %%V in (1.25 2.0 4.0) do (
    REM wincheck disable=CMD2013
    set "MSDOS_VERSION=%%V"
    set "STACK="
    call "!SCRIPT_DIR!\cli.cmd" install %%V >nul
    if errorlevel 1 exit /b 1
    set "STACK="
    call "!SCRIPT_DIR!\cli.cmd" install %%V >nul
    if errorlevel 1 exit /b 1
)
echo [PASS] _lib\kernel\msdos Windows smoke verified.
exit /b 0
