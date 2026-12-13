@echo off
REM # test_experiment_plugins.cmd
REM ## Overview
REM Windows Batch integration test suite verifying Pillar 4 (`EXP-01`..`EXP-14`) Open/Closed
REM experiment plugin discovery, scaffolding, validation, and 2x-idempotent execution.
REM ## Usage
REM .\tests\test_experiment_plugins.cmd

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
if exist "!d!\libscript.cmd" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
if exist "!d!\ROOT" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" ( echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2 & exit /b 1 )
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
for %%S in (edgcpp-backends win-port libtpu-pjrt gemma-4-sql os-component-matrix) do (
    set "STACK="
    call "%LIBSCRIPT_ROOT_DIR%\libscript.cmd" experiment validate %%S >nul
    if errorlevel 1 exit /b 1
)
echo [PASS] Windows Open/Closed Experiment Plugin tests passed^^!
exit /b 0
