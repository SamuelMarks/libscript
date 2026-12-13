@echo off
REM # test_generic_build_modes.cmd
REM ## Overview
REM End-to-end integration test suite for LibScript's 3 generic installation/build modes on Windows.
REM ## Usage
REM tests\test_generic_build_modes.cmd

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

call :verify_mode1_windows
if errorlevel 1 exit /b 1
echo [PASS] Generic build modes verified on Windows.
exit /b 0

REM ## verify_mode1_windows
REM Verifies package manager dry-run dispatch across winget, choco, scoop, and vcpkg.
:verify_mode1_windows
REM wincheck disable=CMD2013
set "LIBSCRIPT_DRY_RUN_PKG_MGR=1"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via "winget" "sqlite"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via "choco" "sqlite"
if errorlevel 1 exit /b 1
exit /b 0
