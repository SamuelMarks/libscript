@echo off
REM # workers_helper.cmd
REM ## Overview
REM Background worker process manager helper for Open edX. Manages daemon lifecycle, status monitoring, and graceful termination of workers.
REM ## Usage
REM workers_helper.cmd workloads/apps/openedx/workers_helper.cmd start <run_dir> <log_dir> <py_bin> <install_dir> workers_helper.cmd workloads/apps/openedx/workers_helper.cmd stop <run_dir> workers_helper.cmd workloads/apps/openedx/workers_helper.cmd status <run_dir>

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


if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
if "%~1"=="" (call :show_help & exit /b !errorlevel!)

goto :main

REM ## show_help
REM Displays command line usage documentation.
:show_help
echo Usage: %~nx0 start ^<run_dir^> ^<log_dir^> ^<py_bin^> ^<install_dir^>
echo        %~nx0 stop ^<run_dir^>
echo        %~nx0 status ^<run_dir^>
exit /b 0

REM ## main
REM Executes primary entrypoint delegating to workers_helper.ps1.
:main

where powershell >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "!SCRIPT_DIR!\workers_helper.ps1" %*
    exit /b !ERRORLEVEL!
)

where pwsh >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    pwsh -NoProfile -File "!SCRIPT_DIR!\workers_helper.ps1" %*
    exit /b !ERRORLEVEL!
)

echo [ERROR] PowerShell interpreter not found to execute workers helper. >&2
exit /b 1
