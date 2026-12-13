@echo off
REM # Validates the 'pyenv' backend integration for Python virtual environments.
REM ## Overview
REM Execute this script to verify that components can successfully resolve and use Python via 'pyenv'.
REM ## Usage
REM call tests\test_python_pyenv_integration.cmd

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

for %%i in ("%LIBSCRIPT_ROOT_DIR%") do set "LIBSCRIPT_ROOT_DIR=%%~fi"

where pyenv >nul 2>nul
if errorlevel 1 (
    echo [WARN] pyenv is not installed. Skipping pyenv integration validation.
    exit /b 0
)

REM Set global environment variables to force 'pyenv'
REM wincheck disable=CMD2013
set "LIBSCRIPT_PYTHON_BACKEND=pyenv"
REM wincheck disable=CMD2013
set "LIBSCRIPT_PYTHON_VENV_BACKEND=venv"
set "LIBSCRIPT_HOME=!_LS_TMP!\libscript_pyenv_test"

echo [INFO] Testing pyenv integration...

REM Test 1: Resolve python executable via pyenv
echo [INFO] Testing Python resolution via pyenv...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\python_env.cmd" libscript_python_resolve > "!_LS_TMP!\resolved_py.txt"
if errorlevel 1 (
    echo [ERROR] Failed to resolve python via pyenv.
    exit /b 1
)
set /p py_path=<"!_LS_TMP!\resolved_py.txt"
del "!_LS_TMP!\resolved_py.txt"
echo [INFO] Resolved python: %py_path%

REM Test 2: Create a venv using the resolved pyenv executable
echo [INFO] Testing venv creation using pyenv executable...
set "VENV_DIR=%LIBSCRIPT_HOME%\test_venv"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\python_env.cmd" libscript_python_venv "%VENV_DIR%"
if errorlevel 1 (
    echo [ERROR] Failed to create venv using pyenv.
    exit /b 1
)

if not exist "%VENV_DIR%\Scripts" (
    if not exist "%VENV_DIR%\bin" (
        echo [ERROR] Failed to create venv using pyenv.
        exit /b 1
    )
)
echo [INFO] Successfully created venv via pyenv at %VENV_DIR%.

echo [INFO] Cleaning up...
rmdir /s /q "%LIBSCRIPT_HOME%"

echo [INFO] pyenv integration validation complete.
exit /b 0
