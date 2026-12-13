@echo off
REM # env.cmd
REM
REM ## Overview
REM Internal script for huggingface-cli on Windows.
REM
REM ## Usage
REM Executes initialization, logic, or testing for huggingface-cli.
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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="

REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "huggingface-cli"
if "%HUGGINGFACE_CLI_VERSION%"=="" set "HUGGINGFACE_CLI_VERSION=latest"
if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_BASE_DIR=%USERPROFILE%\.libscript"
) else (
    set "LIBSCRIPT_BASE_DIR=%LIBSCRIPT_HOME%"
)
set "HUGGINGFACE_CLI_DIR=%LIBSCRIPT_BASE_DIR%\huggingface-cli\%HUGGINGFACE_CLI_VERSION%"
call :prepend_path "%HUGGINGFACE_CLI_DIR%\bin"
if "%PYTHONPATH%"=="" (
    set "PYTHONPATH=%HUGGINGFACE_CLI_DIR%"
) else (
    call :prepend_pypath "%HUGGINGFACE_CLI_DIR%"
)
goto :export_env

REM ## prepend_path
REM Idempotently prepends a directory to PATH if not already present.
:prepend_path
if "%~1"=="" exit /b 0
echo ";%PATH%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 set "PATH=%~1;!PATH!"
exit /b 0

REM ## prepend_pypath
REM Idempotently prepends a directory to PYTHONPATH if not already present.
:prepend_pypath
if "%~1"=="" exit /b 0
echo ";%PYTHONPATH%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 set "PYTHONPATH=%~1;!PYTHONPATH!"
exit /b 0

REM ## export_env
REM Exports environment modifications to the caller scope.
:export_env
endlocal & (
    set "HUGGINGFACE_CLI_DIR=%HUGGINGFACE_CLI_DIR%"
    set "HUGGINGFACE_CLI_VERSION=%HUGGINGFACE_CLI_VERSION%"
    set "LIBSCRIPT_BASE_DIR=%LIBSCRIPT_BASE_DIR%"
    set "PATH=%PATH%"
    set "PYTHONPATH=%PYTHONPATH%"
)
exit /b 0
