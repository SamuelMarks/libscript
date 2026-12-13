@echo off
REM # cli.cmd
REM ## Overview
REM Command-line interface router for the WordPress 7.1.2 platform on Windows. Dispatches subcommands to core lifecycle handlers or dedicated feature modules: user, config, dbshell, healthcheck, backup, restore, service, cron, upgrade, and wp.
REM ## Usage
REM call cli.cmd <subcommand> [args...] call cli.cmd help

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
if "!CMD!"=="" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="-h" (call :show_help & exit /b !errorlevel!)

if /I "!CMD!"=="start" (call :do_service "!CMD!" %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="stop" (call :do_service "!CMD!" %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="restart" (call :do_service "!CMD!" %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="status" (call :do_service "!CMD!" %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="service" (call :do_service %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="user" (call :do_user %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="config" (call :do_config %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="dbshell" (call :do_dbshell %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="sql" (call :do_dbshell %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="query" (call :do_dbshell %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="healthcheck" (call :do_healthcheck %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="health" (call :do_healthcheck %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="backup" (call :do_backup %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="restore" (call :do_restore %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="cron" (call :do_cron %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="upgrade" (call :do_upgrade %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="wp" (call :do_wp %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)

REM wincheck disable=CMD2013
set "PACKAGE_NAME=wordpress"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_service
REM Dispatches service lifecycle actions (start, stop, restart, status) to service.cmd.
:do_service
call "!SCRIPT_DIR!\service.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_user
REM Dispatches WordPress user administration subcommands to user.cmd.
:do_user
call "!SCRIPT_DIR!\user.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_config
REM Dispatches wp-config.php and environment configuration subcommands to config.cmd.
:do_config
call "!SCRIPT_DIR!\config.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_dbshell
REM Dispatches interactive MySQL shell and SQL query execution to dbshell.cmd.
:do_dbshell
call "!SCRIPT_DIR!\dbshell.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_healthcheck
REM Dispatches system diagnostics and connectivity checks to healthcheck.cmd.
:do_healthcheck
call "!SCRIPT_DIR!\healthcheck.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_backup
REM Dispatches snapshot archive creation to backup.cmd.
:do_backup
call "!SCRIPT_DIR!\backup.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_restore
REM Dispatches snapshot archive restoration to restore.cmd.
:do_restore
call "!SCRIPT_DIR!\restore.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_cron
REM Dispatches WP-Cron background task management to cron.cmd.
:do_cron
call "!SCRIPT_DIR!\cron.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_upgrade
REM Dispatches WordPress core/plugin upgrade pipelines to upgrade.cmd.
:do_upgrade
call "!SCRIPT_DIR!\upgrade.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_wp
REM Executes raw WP-CLI commands against the configured WordPress document root.
:do_wp
where wp >nul 2>&1
if not errorlevel 1 (
    wp %*
    exit /b !ERRORLEVEL!
)
if exist "!LIBSCRIPT_ROOT_DIR!\cache\wp-cli.phar" (
    php "!LIBSCRIPT_ROOT_DIR!\cache\wp-cli.phar" %*
    exit /b !ERRORLEVEL!
)
echo [ERROR] WP-CLI executable or phar not found. >&2
exit /b 1

REM ## show_help
REM Prints usage instructions and available subcommands for the WordPress CLI on Windows.
:show_help
echo WordPress 7.1.2 Management Console on Windows
echo.
echo Usage:
echo   call cli.cmd ^<subcommand^> [args...]
echo.
echo Subcommands:
echo   user        WordPress user administration (create, list, set-password, delete)
echo   config      Read and modify wp-config.php and stack environment configuration
echo   dbshell     Interactive MySQL database shell and query executor
echo   healthcheck Run comprehensive system diagnostics and connectivity tests
echo   backup      Create full-state snapshot archives of database, uploads, and config
echo   restore     Restore WordPress database and files from snapshot archive
echo   service     Manage web server and background services
echo   cron        Manage and trigger scheduled WP-Cron background tasks
echo   upgrade     Execute safe WordPress release upgrade pipeline
echo   wp          Execute raw WP-CLI commands against WordPress document root
exit /b 0
