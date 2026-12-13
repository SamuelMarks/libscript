@echo off
REM # launch_browser_linux.cmd
REM
REM ## Overview
REM Windows Batch companion stub for the Linux portal browser launcher.
REM
REM ## Usage
REM call synthesis\linux\launch_browser_linux.cmd [--app-title <title>] [--url <url>]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
set "APP_TITLE=LibScript Application"
set "TARGET_URL=http://localhost:8000/"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :done_args
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI options for launch_browser_linux.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_N=%~2"
set "_SHIFT=1"
call :parse_one_arg
if "!_SHOW_HELP!"=="1" exit /b 0
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## parse_one_arg
REM Evaluates a single CLI token (_A and optional _N) for launch_browser_linux.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--app-title" ( set "APP_TITLE=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--url" ( set "TARGET_URL=!_N!" & set "_SHIFT=2" & exit /b 0 )
exit /b 0

REM ## show_help
REM Prints usage instructions for launch_browser_linux.cmd.
:show_help
echo Usage: %~nx0 [--app-title ^<title^>] [--url ^<url^>]
exit /b 0

REM ## done_args
REM Logs portal URL in non-Linux environments.
:done_args
echo [INFO] !APP_TITLE! portal ready at !TARGET_URL!
exit /b 0
