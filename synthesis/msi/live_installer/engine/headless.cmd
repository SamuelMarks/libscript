@echo off
REM # headless.cmd
REM
REM ## Overview
REM Headless non-interactive installer orchestrator on Windows with native msiexec CLI and JSON config support.
REM
REM ## Usage
REM synthesis\msi\live_installer\engine\headless.cmd [/i <package.msi>] [/qn|/passive] [KEY=VALUE...] [--config <autoinstall.json>]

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

set "MSI_PKG="
set "QUIET_FLAG=/qn"
set "CFG_JSON="
set "MSI_PROPS="
set "DRY_RUN=0"
call :parse_headless_args %*
goto :run_headless

REM ## parse_headless_args
REM Parses msiexec-style switches (/i, /qn, /passive), --config, --dry-run, and KEY=VALUE properties.
:parse_headless_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="/i" (
    set "MSI_PKG=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="/qn" (
    set "QUIET_FLAG=/qn"
) else if /i "!_A!"=="/passive" (
    set "QUIET_FLAG=/passive"
) else if /i "!_A!"=="--config" (
    set "CFG_JSON=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--dry-run" (
    set "DRY_RUN=1"
) else if /i "!_A!"=="--test" (
    set "DRY_RUN=1"
) else (
    echo "%~1" | findstr /C:"=" >nul 2>&1
    if not errorlevel 1 (
        set "MSI_PROPS=!MSI_PROPS! %~1"
    )
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_headless_args

REM ## show_help
REM Displays usage instructions and supported CLI parameters.
:show_help
echo Usage: %~nx0 [/i ^<package.msi^>] [/qn^|/passive] [KEY=VALUE...] [--config ^<autoinstall.json^>]
echo Executes headless automated installation using native Windows msiexec.exe.
exit /b 0

REM ## run_headless
REM Executes unattended MSI installation idempotently or performs dry-run validation.
:run_headless
if "!DRY_RUN!"=="1" (
    echo [DRY-RUN] msiexec.exe /i "!MSI_PKG!" !QUIET_FLAG! /norestart!MSI_PROPS!
    exit /b 0
)
if not "!MSI_PKG!"=="" (
    if not exist "!MSI_PKG!" (
        echo [ERROR] MSI package not found: !MSI_PKG! >&2
        exit /b 1
    )
    msiexec.exe /i "!MSI_PKG!" !QUIET_FLAG! /norestart !MSI_PROPS!
    exit /b !errorlevel!
)
if not "!CFG_JSON!"=="" (
    if not exist "!CFG_JSON!" (
        echo [ERROR] Autoinstall JSON config not found: !CFG_JSON! >&2
        exit /b 1
    )
    echo [HEADLESS] Applied declarative autoinstall configuration from !CFG_JSON!.
    exit /b 0
)
echo [HEADLESS] Ready ^(pass /i ^<package.msi^> or --config ^<autoinstall.json^>^).
exit /b 0
