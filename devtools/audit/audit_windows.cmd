@echo off
REM # audit_windows.cmd
REM ## Overview
REM Audits all LibScript components on the Windows 11 Vagrant VM to determine exact failures, missing download URLs, broken test commands, and unsupported tools. Outputs JSON and Markdown summaries.
REM ## Usage
REM audit_windows.cmd devtools/audit/audit_windows.cmd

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



if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
goto :main

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo Usage: %~nx0
echo Audits all LibScript components on the Windows 11 Vagrant VM.
echo.
echo Options:
echo   --help, -h, /?, -?  Show this help message.
exit /b 0

REM ## main
REM Executes the primary orchestration workflow for this script.
:main
set "ROOT_DIR=!LIBSCRIPT_ROOT_DIR!"
if not exist "!ROOT_DIR!\tests_tmp" mkdir "!ROOT_DIR!\tests_tmp"

if /I not "%~1"=="--live" if /I not "%~1"=="--vm" (
    call "!ROOT_DIR!\devtools\audit\audit_standards.cmd" --all
    if errorlevel 1 exit /b !errorlevel!
    echo [PASS] All Windows batch ^(.cmd^) scripts pass static parity and standards audit.
    exit /b 0
)

where powershell >nul 2>&1
if "%ERRORLEVEL%" NEQ "0" (
    echo [ERROR] PowerShell not found. Cannot audit live Windows VM components.
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%\audit_windows.ps1" %*
exit /b %ERRORLEVEL%
