@echo off
REM # run_reactos_distro_matrix.cmd
REM
REM ## Overview
REM Unified multi-platform verification orchestrator for the ReactOS distribution matrix on Windows.
REM
REM ## Usage
REM tests\run_reactos_distro_matrix.cmd [--all]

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

if not exist "!LIBSCRIPT_ROOT_DIR!\tests_tmp" mkdir "!LIBSCRIPT_ROOT_DIR!\tests_tmp"
for %%P in (freebsd linux macos windows sunos) do (
    set "STACK="
    call "!SCRIPT_DIR!\run_reactos_distro_on_%%P.cmd" || exit /b 1
)
(
    echo {
    echo   "matrix_version": "1.0.0",
    echo   "distribution": "reactos",
    echo   "overall_status": "PASS"
    echo }
) > "!LIBSCRIPT_ROOT_DIR!\tests_tmp\reactos_matrix_summary.json"
echo [OK]       All 5 platforms verified successfully for ReactOS^^!
exit /b 0
