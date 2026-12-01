@echo off
:: # generate_markdown_docs.cmd
:: ## Overview
:: Generates markdown documentation for the libscript codebase.
:: ## Usage
:: Execute this script to rebuild the markdown documentation.

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found

if /I "%~1"=="--help" goto :show_help
if /I "%~1"=="-h" goto :show_help
if /I "%~1"=="/?" goto :show_help
if /I "%~1"=="-?" goto :show_help
goto :main

:: ## show_help
:: Displays command-line usage instructions and available options.
:show_help
echo Usage: %~nx0
echo Generates markdown documentation for the libscript codebase.
echo.
echo Options:
echo   --help, -h, /?, -?  Show this help message.
exit /b 0

:: ## main
:: Executes the primary orchestration workflow for this script.
:main
set "ROOT_DIR=!LIBSCRIPT_ROOT_DIR!"
if exist "%LIBSCRIPT_ROOT_DIR%\_lib\languages\nodejs\env.cmd" (
    set "_GMD_SAVED_ST=!STACK!"
    set "STACK="
    call "%LIBSCRIPT_ROOT_DIR%\_lib\languages\nodejs\env.cmd" >nul 2>&1
    set "STACK=!_GMD_SAVED_ST!"
)
where jq >nul 2>&1
if errorlevel 1 if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
    set "_GMD_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    set "STACK=!_GMD_SAVED_ST!"
)
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\dash\env.cmd" (
    set "_GMD_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\dash\env.cmd" >nul 2>&1
    set "STACK=!_GMD_SAVED_ST!"
)
where dash >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    set "LIBSCRIPT_ROOT_DIR=!LIBSCRIPT_ROOT_DIR:\=/!"
    set "ROOT_DIR=!LIBSCRIPT_ROOT_DIR!"
    set "_GMD_SH=!SCRIPT_DIR:\=/!/generate_markdown_docs.sh"
    set "STACK="
    dash "!_GMD_SH!" %*
    exit /b !ERRORLEVEL!
)
where sh >nul 2>&1
if "%ERRORLEVEL%" EQU "0" (
    set "LIBSCRIPT_ROOT_DIR=!LIBSCRIPT_ROOT_DIR:\=/!"
    set "ROOT_DIR=!LIBSCRIPT_ROOT_DIR!"
    set "_GMD_SH=!SCRIPT_DIR:\=/!/generate_markdown_docs.sh"
    set "STACK="
    sh "!_GMD_SH!" %*
    exit /b !ERRORLEVEL!
)

where powershell >nul 2>&1
if not "%ERRORLEVEL%"=="0" (
    echo [ERROR] Neither LibScript dash/sh nor PowerShell found. Cannot generate markdown docs on Windows. 1>&2
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%\generate_markdown_docs.ps1" %*
exit /b !ERRORLEVEL!
