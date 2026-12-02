@echo off
:: # launch_browser_linux.cmd
::
:: ## Overview
:: Windows Batch companion stub for the Linux portal browser launcher.
::
:: ## Usage
:: call synthesis\linux\launch_browser_linux.cmd [--app-title <title>] [--url <url>]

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
set "APP_TITLE=LibScript Application"
set "TARGET_URL=http://localhost:8000/"
goto :parse_args

:: ## parse_args
:: Parses CLI options for launch_browser_linux.cmd.
:parse_args
if "%~1"=="" goto :done_args
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help
if /i "%~1"=="--app-title" ( set "APP_TITLE=%~2" & shift & shift & goto :parse_args )
if /i "%~1"=="--url" ( set "TARGET_URL=%~2" & shift & shift & goto :parse_args )
shift
goto :parse_args

:: ## show_help
:: Prints usage instructions for launch_browser_linux.cmd.
:show_help
echo Usage: %~nx0 [--app-title ^<title^>] [--url ^<url^>]
exit /b 0

:: ## done_args
:: Logs portal URL in non-Linux environments.
:done_args
echo [INFO] !APP_TITLE! portal ready at !TARGET_URL!
exit /b 0
