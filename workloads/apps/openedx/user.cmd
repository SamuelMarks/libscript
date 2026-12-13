@echo off
REM # user.cmd
REM ## Overview
REM User management utility for Open edX on native Windows. Provides interactive and scriptable administration for Django users (create, set_password, list).
REM ## Usage
REM call user.cmd create <username> <email> [--password <password>] [--staff] [--superuser] call user.cmd set_password <username> <password> call user.cmd list ## Exit Codes 0 - Success 1 - Error or invalid arguments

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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="


if "!OPENEDX_INSTALL_DIR!"=="" (
    if exist "%ProgramData%\OpenEdX\install_dir.txt" (
        set /p OPENEDX_INSTALL_DIR=<"%ProgramData%\OpenEdX\install_dir.txt"
    ) else if defined LIBSCRIPT_HOME (
        set "OPENEDX_INSTALL_DIR=%LIBSCRIPT_HOME%\openedx"
    ) else (
        set "OPENEDX_INSTALL_DIR=%USERPROFILE%\.libscript\openedx"
    )
)
if defined OPENEDX_INSTALL_DIR (
    if "!OPENEDX_INSTALL_DIR:~-1!"==" " set "OPENEDX_INSTALL_DIR=!OPENEDX_INSTALL_DIR:~0,-1!"
    if defined OPENEDX_INSTALL_DIR if "!OPENEDX_INSTALL_DIR:~-1!"=="\" set "OPENEDX_INSTALL_DIR=!OPENEDX_INSTALL_DIR:~0,-1!"
)

set "USER_HELPER=!SCRIPT_DIR!\user_helper.cmd"

set "CMD=%~1"
if "!CMD!"=="" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="-h" (call :show_help & exit /b !errorlevel!)

if /I "!CMD!"=="create" (call :do_create %* & exit /b !errorlevel!)
if /I "!CMD!"=="set_password" (call :do_set_password %* & exit /b !errorlevel!)
if /I "!CMD!"=="set-password" (call :do_set_password %* & exit /b !errorlevel!)
if /I "!CMD!"=="list" (call :do_list & exit /b !errorlevel!)

echo [ERROR] Unknown command: !CMD! >&2
call :show_help
exit /b !errorlevel!

REM ## do_create
REM Creates a new Open edX user account or updates an existing one.
:do_create
set "USERNAME=%~2"
set "EMAIL=%~3"
if "!USERNAME!"=="" (
    echo [ERROR] Username is required. >&2
    exit /b 1
)
if "!EMAIL!"=="" (
    echo [ERROR] Email is required. >&2
    exit /b 1
)

set "PASSWORD="
set "IS_STAFF=False"
set "IS_SUPERUSER=False"
call :parse_create_args_entry %*
if errorlevel 1 exit /b 1
goto :finish_create_args

REM ## parse_create_args_entry
REM Skips subcommand, username, and email tokens before parsing options.
:parse_create_args_entry
shift
shift
shift
goto :parse_create_args

REM ## parse_create_args
REM Parses user creation options and flags.
:parse_create_args
if "%~1"=="" exit /b 0
set "_SHIFT=1"
if "%~1"=="--password" (
    set "PASSWORD=%~2"
    set "_SHIFT=2"
) else if "%~1"=="--staff" (
    set "IS_STAFF=True"
) else if "%~1"=="--superuser" (
    set "IS_STAFF=True"
    set "IS_SUPERUSER=True"
) else (
    echo [ERROR] Unknown parameter: %~1 >&2
    exit /b 1
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_create_args

REM ## finish_create_args
REM Finalizes password prompt and executes user creation helper.
:finish_create_args
if "%PASSWORD%"=="" (
    set /p "PASSWORD=Enter password for user %USERNAME%: "
)
if "%PASSWORD%"=="" (
    echo [ERROR] Password cannot be empty. >&2
    exit /b 1
)

call "%USER_HELPER%" create "%OPENEDX_INSTALL_DIR%" "%USERNAME%" "%EMAIL%" "%PASSWORD%" "%IS_STAFF%" "%IS_SUPERUSER%"
if errorlevel 1 exit /b !ERRORLEVEL!
echo [INFO] User '%USERNAME%' created/updated successfully.
exit /b 0

REM ## do_set_password
REM Sets password for an existing Open edX user.
:do_set_password
shift
set "USERNAME=%~1"
set "PASSWORD=%~2"
if "%USERNAME%"=="" (
    echo [ERROR] Username is required. >&2
    exit /b 1
)
if "%PASSWORD%"=="" (
    echo [ERROR] Password is required. >&2
    exit /b 1
)

call "%USER_HELPER%" set_password "%OPENEDX_INSTALL_DIR%" "%USERNAME%" "%PASSWORD%"
if errorlevel 1 exit /b !ERRORLEVEL!
echo [INFO] Password updated for '%USERNAME%'.
exit /b 0

REM ## do_list
REM Lists registered Open edX users.
:do_list
call "%USER_HELPER%" list "%OPENEDX_INSTALL_DIR%"
exit /b %errorlevel%

REM ## show_help
REM Displays user management CLI command usage.
:show_help
echo Open edX User Management CLI (Windows)
echo.
echo Usage:
echo   call user.cmd create ^<username^> ^<email^> [--password ^<password^>] [--staff] [--superuser]
echo   call user.cmd set_password ^<username^> ^<password^>
echo   call user.cmd list
echo   call user.cmd help
exit /b 0
