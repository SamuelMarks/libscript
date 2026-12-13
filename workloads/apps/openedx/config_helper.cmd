@echo off
REM # config_helper.cmd
REM ## Overview
REM Configuration helper utility for Open edX configuration management. Provides key inspection, mutation, default generation, and syntax validation.
REM ## Usage
REM config_helper.cmd workloads/apps/openedx/config_helper.cmd get <conf_file> <key> config_helper.cmd workloads/apps/openedx/config_helper.cmd set <conf_file1> <conf_file2> <key> <val> config_helper.cmd workloads/apps/openedx/config_helper.cmd generate <conf_file1> <conf_file2> config_helper.cmd workloads/apps/openedx/config_helper.cmd validate <conf_file> <schema_file>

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
echo Usage: %~nx0 get ^<conf_file^> ^<key^>
echo        %~nx0 set ^<conf_file1^> ^<conf_file2^> ^<key^> ^<val^>
echo        %~nx0 generate ^<conf_file1^> ^<conf_file2^>
echo        %~nx0 validate ^<conf_file^> ^<schema_file^>
exit /b 0

REM ## main
REM Executes primary entrypoint delegating to config_helper.ps1.
:main

where powershell >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "!SCRIPT_DIR!\config_helper.ps1" %*
    exit /b !ERRORLEVEL!
)

where pwsh >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    pwsh -NoProfile -File "!SCRIPT_DIR!\config_helper.ps1" %*
    exit /b !ERRORLEVEL!
)

echo [ERROR] PowerShell interpreter not found to execute config helper. >&2
exit /b 1
