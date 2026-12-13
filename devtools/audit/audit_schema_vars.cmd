@echo off
REM # audit_schema_vars.cmd
REM ## Overview
REM Audits all LibScript components in _lib/<category>/<component>/ to ensure that every component-scoped and global configuration variable referenced in scripts is declared and documented in vars.schema.json or base_vars.schema.json.
REM ## Usage
REM Execute this script to audit component schema variables: ./devtools/audit/audit_schema_vars.cmd [--all | --staged | <component_dir>...]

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
echo Usage: %~nx0 [--all ^| --staged]
echo Audits component scripts for undocumented environment variables missing from JSON schemas.
exit /b 0

REM ## main
REM Executes the primary orchestration workflow for this script.
:main
where jq >nul 2>&1
if errorlevel 1 if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
    set "_ASV_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    set "STACK=!_ASV_SAVED_ST!"
)
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\dash\env.cmd" (
    set "_ASV_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\dash\env.cmd" >nul 2>&1
    set "STACK=!_ASV_SAVED_ST!"
)
set "_ASV_FWD="
call :build_sh_args %*
where dash >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    if defined LIBSCRIPT_ROOT_DIR set "LIBSCRIPT_ROOT_DIR=!LIBSCRIPT_ROOT_DIR:\=/!"
    set "_ASV_SH=!SCRIPT_DIR:\=/!/audit_schema_vars.sh"
    set "STACK="
    dash "!_ASV_SH!" !_ASV_FWD!
    exit /b !ERRORLEVEL!
)
where sh >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    if defined LIBSCRIPT_ROOT_DIR set "LIBSCRIPT_ROOT_DIR=!LIBSCRIPT_ROOT_DIR:\=/!"
    set "_ASV_SH=!SCRIPT_DIR:\=/!/audit_schema_vars.sh"
    set "STACK="
    sh "!_ASV_SH!" !_ASV_FWD!
    exit /b !ERRORLEVEL!
)
where pwsh.exe >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "!SCRIPT_DIR!\audit_schema_vars.ps1" %*
    exit /b !ERRORLEVEL!
)
where powershell.exe >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "!SCRIPT_DIR!\audit_schema_vars.ps1" %*
    exit /b !ERRORLEVEL!
)
echo [ERROR] Neither LibScript dash/sh nor PowerShell found. Cannot audit schema variables on Windows. 1>&2
exit /b 1

REM ## build_sh_args
REM Normalizes backslashes to forward slashes in CLI arguments for POSIX sh/dash invocation.
:build_sh_args
if "%~1"=="" exit /b 0
set "_BSA_A=%~1"
set "_BSA_N=!_BSA_A:\=/!"
set "_ASV_FWD=!_ASV_FWD! "!_BSA_N!""
shift
goto :build_sh_args
