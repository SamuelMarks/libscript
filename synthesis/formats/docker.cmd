@echo off
:: # docker.cmd
:: ## Overview
:: Dual-modality container export driver on Windows for `libscript.cmd package-as docker`.
:: Routes between (a) single monolithic / mega-Dockerfile synthesis (--monolithic) and
:: (b) coordinated multi-Dockerfile + docker-compose.yml synthesis (--compose).
:: ## Usage
:: call synthesis\formats\docker.cmd [--monolithic | --compose] [--online | --offline] [OPTIONS] [args...]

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
:: Inspects CLI topology flags and delegates to build_dockerfile.cmd or build_compose.cmd.
:root_found
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help
if /i "%~1"=="/?" goto :show_help
if /i "%~1"=="-?" goto :show_help

set "_DD_TOPO="
set "_DD_PREV="
for %%A in (%*) do (
    set "_T=%%~A"
    if /i "!_DD_PREV!"=="--topology" (
        set "_DD_TOPO=!_T!"
        set "_DD_PREV="
    ) else if /i "!_T!"=="--topology" (
        set "_DD_PREV=--topology"
    ) else if /i "!_T:~0,11!"=="--topology=" (
        set "_DD_TOPO=!_T:~11!"
    ) else if /i "!_T!"=="--compose" (
        set "_DD_TOPO=compose"
    ) else if /i "!_T!"=="--multi-dockerfile" (
        set "_DD_TOPO=compose"
    ) else if /i "!_T!"=="--multi-package" (
        set "_DD_TOPO=compose"
    ) else if /i "!_T!"=="--monolithic" (
        set "_DD_TOPO=monolithic"
    ) else if /i "!_T!"=="--mega-dockerfile" (
        set "_DD_TOPO=monolithic"
    ) else if /i "!_T!"=="--single-dockerfile" (
        set "_DD_TOPO=monolithic"
    )
)

set "STACK="
if /i "!_DD_TOPO!"=="compose" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\build_compose.cmd" %*
    exit /b !ERRORLEVEL!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\build_dockerfile.cmd" %*
exit /b !ERRORLEVEL!

:: ## show_help
:: Displays command-line usage instructions for docker.cmd.
:show_help
echo Usage: docker.cmd [--monolithic ^| --compose] [--online ^| --offline] [--add-checksum] [--out FILE] [--out-dir DIR] [args...]
exit /b 0
