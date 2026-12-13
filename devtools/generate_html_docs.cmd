@echo off
REM # generate_html_docs.cmd
REM ## Overview
REM Generates HTML documentation from markdown sources.
REM ## Usage
REM Execute this script to build the static HTML documentation site. Windows batch equivalent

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
REM Displays command-line usage instructions for generating HTML documentation.
:show_help
echo Usage: %~nx0
echo Generates HTML documentation from markdown sources.
echo.
echo Options:
echo   --help, -h, /?, -?  Show this help message.
exit /b 0

REM ## main
REM Dispatches HTML documentation generation via zero-PowerShell dash/sh or PowerShell fallback.
:main
REM wincheck disable=CMD2013
set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_EXTENDED_SCHEMAS=workloads/constellations/constellation.schema.json engine/schemas/consensus-state.schema.json workloads/schemas/payload.schema.json traits/trait.schema.json engine/schemas/manifest.schema.json"

if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\dash\env.cmd" (
    set "_GHD_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\dash\env.cmd" >nul 2>&1
    set "STACK=!_GHD_SAVED_ST!"
)
where dash >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    if defined LIBSCRIPT_ROOT_DIR set "LIBSCRIPT_ROOT_DIR=!LIBSCRIPT_ROOT_DIR:\=/!"
    REM wincheck disable=CMD2013
    set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
    set "_GHD_SH=!SCRIPT_DIR:\=/!/generate_html_docs.sh"
    set "STACK="
    dash "!_GHD_SH!" %*
    exit /b !ERRORLEVEL!
)
where sh >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    if defined LIBSCRIPT_ROOT_DIR set "LIBSCRIPT_ROOT_DIR=!LIBSCRIPT_ROOT_DIR:\=/!"
    REM wincheck disable=CMD2013
    set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
    set "_GHD_SH=!SCRIPT_DIR:\=/!/generate_html_docs.sh"
    set "STACK="
    sh "!_GHD_SH!" %*
    exit /b !ERRORLEVEL!
)

where powershell >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%\generate_html_docs.ps1" %*
    exit /b !ERRORLEVEL!
)

where pwsh >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    pwsh -NoProfile -File "%SCRIPT_DIR%\generate_html_docs.ps1" %*
    exit /b !ERRORLEVEL!
)

echo [ERROR] PowerShell interpreter not found. >&2
exit /b 1
