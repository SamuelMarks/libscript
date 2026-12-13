@echo off
REM # Validates the 'uv' backend integration for Python virtual environments.
REM ## Overview
REM Execute this script to verify that components can successfully install using 'uv'.
REM ## Usage
REM call tests\test_python_uv_integration.cmd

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

where uv >nul 2>nul
if errorlevel 1 (
    echo [WARN] uv is not installed. Skipping uv integration validation.
    exit /b 0
)

REM Set global environment variables to force 'uv'
REM wincheck disable=CMD2013
set "LIBSCRIPT_PYTHON_BACKEND=uv"
REM wincheck disable=CMD2013
set "LIBSCRIPT_PYTHON_VENV_BACKEND=uv"
set "LIBSCRIPT_HOME=!_LS_TMP!\libscript_uv_test"
REM wincheck disable=CMD2013
set "DOWNLOAD_DIR=%LIBSCRIPT_HOME%\downloads"

echo [INFO] Testing uv integration...

REM Test 1: Resolve python executable via uv
echo [INFO] Testing Python resolution via uv...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\python_env.cmd" libscript_python_resolve > "!_LS_TMP!\resolved_py.txt"
if errorlevel 1 (
    echo [ERROR] Failed to resolve python via uv.
    exit /b 1
)
set /p py_path=<"!_LS_TMP!\resolved_py.txt"
del "!_LS_TMP!\resolved_py.txt"
echo [INFO] Resolved python: %py_path%

REM Test 2: xpk setup
echo [INFO] Testing xpk setup via uv...
REM wincheck disable=CMD2013
set "ACTION=install"
REM wincheck disable=CMD2013
set "PACKAGE_NAME=xpk"
REM wincheck disable=CMD2013
set "XPK_INSTALL_METHOD=libscript_native"
call "%LIBSCRIPT_ROOT_DIR%\_lib\toolchains\xpk\setup_generic.cmd"

if not exist "%LIBSCRIPT_HOME%\xpk" (
    echo [ERROR] xpk installation via uv failed.
    exit /b 1
)
echo [INFO] xpk setup via uv successful.

echo [INFO] Cleaning up...
rmdir /s /q "%LIBSCRIPT_HOME%"

echo [INFO] uv integration validation complete.
exit /b 0
