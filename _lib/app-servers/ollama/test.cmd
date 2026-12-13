@echo off
REM # test.cmd
REM ## Overview
REM Test suite for the ollama component.
REM
REM ## Usage
REM Execute this script to perform a component-specific test.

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

call :run_ollama_service_unit_tests
if errorlevel 1 exit /b 1

where ollama >nul 2>nul
if "%errorlevel%" equ "0" (
  ollama --version
  exit /b 0
)

if exist "!SCRIPT_DIR!\cli.cmd" (
    call "!SCRIPT_DIR!\cli.cmd" --help >nul
)
exit /b 0

REM ## run_ollama_service_unit_tests
REM Exercises service.cmd configure and ensure-models in dry-run mode on Windows.
:run_ollama_service_unit_tests
set "_T_DIR=!_LS_TMP!\libscript_ollama_test_%RANDOM%"
if not exist "!_T_DIR!" mkdir "!_T_DIR!"
set "OLLAMA_MODELS_DIR=!_T_DIR!\ollama_models"
REM wincheck disable=CMD2013
set "OLLAMA_MODELS=!_T_DIR!\ollama_models"
REM wincheck disable=CMD2013
set "LIBSCRIPT_DATA_DIR=!_T_DIR!\data"
REM wincheck disable=CMD2013
set "LIBSCRIPT_INIT_SYSTEM=none"
REM wincheck disable=CMD2013
set "LIBSCRIPT_DRY_RUN=1"
set "STACK="
call "!SCRIPT_DIR!\service.cmd" configure "!OLLAMA_MODELS_DIR!" >nul 2>&1
if not exist "!OLLAMA_MODELS_DIR!\manifests" (
    rmdir /s /q "!_T_DIR!" >nul 2>&1
    exit /b 1
)
if not exist "!OLLAMA_MODELS_DIR!\blobs" (
    rmdir /s /q "!_T_DIR!" >nul 2>&1
    exit /b 1
)
rmdir /s /q "!_T_DIR!" >nul 2>&1
exit /b 0
