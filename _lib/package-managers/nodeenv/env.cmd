@echo off
REM # env.cmd
REM ## Overview
REM Sets up environment variables for the nodeenv package manager on Windows.
REM ## Usage
REM Call or execute in the current command shell: call env.cmd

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

if "%NODEENV_VERSION%"=="" set "NODEENV_VERSION=latest"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"

if exist "%LIBSCRIPT_HOME%/nodeenv/%NODEENV_VERSION%/Scripts" (
    call :prepend_path "%LIBSCRIPT_HOME%/nodeenv/%NODEENV_VERSION%/Scripts"
    REM wincheck disable=CMD2013
    set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "nodeenv"
) else if exist "%LIBSCRIPT_HOME%/nodeenv/%NODEENV_VERSION%/bin" (
    call :prepend_path "%LIBSCRIPT_HOME%/nodeenv/%NODEENV_VERSION%/bin"
    REM wincheck disable=CMD2013
    set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "nodeenv"
)
goto :export_env

REM ## prepend_path
REM Idempotently prepends a directory to PATH if not already present.
:prepend_path
if "%~1"=="" exit /b 0
echo ";%PATH%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 set "PATH=%~1;!PATH!"
exit /b 0

REM ## export_env
REM Exports environment modifications to the caller scope.
:export_env
endlocal & (
    set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%"
    set "NODEENV_VERSION=%NODEENV_VERSION%"
    set "PATH=%PATH%"
)
exit /b 0
