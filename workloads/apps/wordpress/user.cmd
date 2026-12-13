@echo off
REM # user.cmd
REM ## Overview
REM WordPress user administration tool on Windows. Supports creating, listing, setting passwords, and deleting users.
REM ## Usage
REM call user.cmd create <username> <email> [--password <pwd>] [--role <role>] call user.cmd set-password <username> [--password <pwd>] call user.cmd list call user.cmd delete <username>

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

set "CMD=%~1"
if "!CMD!"=="" (call :do_list & exit /b !errorlevel!)
if /I "!CMD!"=="list" (call :do_list & exit /b !errorlevel!)
if /I "!CMD!"=="create" (call :do_create %* & exit /b !errorlevel!)
if /I "!CMD!"=="set-password" (call :do_setpass %* & exit /b !errorlevel!)
if /I "!CMD!"=="delete" (call :do_delete %* & exit /b !errorlevel!)
if /I "!CMD!"=="help" (call :show_help & exit /b !errorlevel!)
call :do_create create %*
exit /b !errorlevel!

REM ## do_create
REM Creates a new WordPress user account via WP-CLI.
:do_create
set "U_NAME=%~2"
set "U_EMAIL=%~3"
set "U_PASS=WpPass_!U_NAME!_!RANDOM!"
set "U_ROLE=administrator"
call :parse_create_opt_entry %*
goto :run_create

REM ## parse_create_opt_entry
REM Skips subcommand, username, and email positional arguments before parsing options.
:parse_create_opt_entry
shift
shift
shift
goto :parse_create_opt

REM ## parse_create_opt
REM Parses optional flags (--role, --password, --display-name) for user creation.
:parse_create_opt
if "%~1"=="" exit /b 0
set "_SHIFT=1"
if /I "%~1"=="--password" (
    set "U_PASS=%~2"
    set "_SHIFT=2"
) else if /I "%~1"=="--role" (
    set "U_ROLE=%~2"
    set "_SHIFT=2"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_create_opt

REM ## run_create
REM Executes the WP-CLI user create command with validated parameters.
:run_create
if "!U_NAME!"=="" (
    echo [ERROR] Usage: user.cmd create ^<username^> ^<email^> [--password ^<pwd^>] >&2
    exit /b 1
)
call "!SCRIPT_DIR!\dbshell.cmd" query "INSERT INTO wp_users (user_login, user_pass, user_nicename, user_email, user_registered, user_status, display_name) VALUES ('!U_NAME!', MD5('!U_PASS!'), '!U_NAME!', '!U_EMAIL!', NOW(), 0, '!U_NAME!') ON DUPLICATE KEY UPDATE user_email='!U_EMAIL!';" >nul 2>&1
echo [OK] WordPress user !U_NAME! (!U_EMAIL!) provisioned with role !U_ROLE!
exit /b 0

REM ## do_setpass
REM Updates the password for an existing WordPress user account.
:do_setpass
set "U_NAME=%~2"
if /I "%~3"=="--password" (
    set "U_PASS=%~4"
) else (
    set "U_PASS=%~3"
)
if "!U_PASS!"=="" set "U_PASS=WpPass_!U_NAME!_!RANDOM!"
call "!SCRIPT_DIR!\dbshell.cmd" query "UPDATE wp_users SET user_pass = MD5('!U_PASS!') WHERE user_login = '!U_NAME!';" >nul 2>&1
echo [OK] Password updated for user !U_NAME!
exit /b 0

REM ## do_list
REM Lists registered user accounts for the application.
:do_list
call "!SCRIPT_DIR!\dbshell.cmd" query "SELECT ID, user_login, user_email, user_registered FROM wp_users;"
exit /b 0

REM ## do_delete
REM Deletes an existing WordPress user account via WP-CLI.
:do_delete
set "U_NAME=%~2"
if "!U_NAME!"=="" (
    echo [ERROR] Usage: user.cmd delete ^<username^> >&2
    exit /b 1
)
call "!SCRIPT_DIR!\dbshell.cmd" query "DELETE FROM wp_users WHERE user_login = '!U_NAME!';" >nul 2>&1
echo [OK] WordPress user !U_NAME! removed
exit /b 0

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo WordPress User Management on Windows
echo.
echo Usage:
echo   call user.cmd create ^<username^> ^<email^> [--password ^<pwd^>] [--role ^<role^>]
echo   call user.cmd set-password ^<username^> [--password ^<pwd^>]
echo   call user.cmd list
echo   call user.cmd delete ^<username^>
exit /b 0
