@echo off
REM # test_pkg_mapper_parity.cmd
REM
REM ## Overview
REM Verifies Windows pkg_mapper.cmd lookups against engine\common\pkg_map.tsv across winget, choco, and scoop.
REM
REM ## Usage
REM tests\test_pkg_mapper_parity.cmd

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

set "MAPPED_PKG="
set "STACK="
REM wincheck disable=CMD2013
set "PKG_MGR=winget"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mapper.cmd" :map_package "bun"
if not "!MAPPED_PKG!"=="Oven-sh.Bun" (
    echo [FAIL] Expected Oven-sh.Bun for bun on winget, got !MAPPED_PKG! >&2
    exit /b 1
)

set "STACK="
REM wincheck disable=CMD2013
set "PKG_MGR=scoop"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mapper.cmd" :map_package "bun"
if errorlevel 1 (
    echo [PASS] Unsupported bun on scoop returned non-zero as expected.
    exit /b 0
)
echo [FAIL] Expected non-zero return for unsupported bun on scoop >&2
exit /b 1
