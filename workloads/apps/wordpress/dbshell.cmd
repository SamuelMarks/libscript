@echo off
REM # dbshell.cmd
REM ## Overview
REM Database console and query execution tool for WordPress 7.1.2 on Windows. Reads connection parameters from wp-config.php and launches interactive MySQL shell or executes queries, exports, and imports.
REM ## Usage
REM call dbshell.cmd [query <sql>|export <file.sql>|import <file.sql>|help]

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

if "%WORDPRESS_WWWROOT%"=="" (
    if defined ProgramFiles set "WORDPRESS_WWWROOT=%ProgramFiles%\WordPress\www"
    if not defined ProgramFiles set "WORDPRESS_WWWROOT=C:\WordPress\www"
)
set "WP_CONFIG=%WORDPRESS_WWWROOT%\wp-config.php"

set "DB_HOST=127.0.0.1"
set "DB_PORT=3306"
set "DB_NAME=wordpress"
set "DB_USER=wordpress"
set "DB_PASSWORD=wordpress"

if exist "%WP_CONFIG%" (
    for /f "tokens=2 delims='" %%a in ('findstr /i "DB_NAME" "%WP_CONFIG%"') do set "DB_NAME=%%a"
    for /f "tokens=2 delims='" %%a in ('findstr /i "DB_USER" "%WP_CONFIG%"') do set "DB_USER=%%a"
    for /f "tokens=2 delims='" %%a in ('findstr /i "DB_PASSWORD" "%WP_CONFIG%"') do set "DB_PASSWORD=%%a"
    for /f "tokens=2 delims='" %%a in ('findstr /i "DB_HOST" "%WP_CONFIG%"') do (
        set "RAW_HOST=%%a"
        for /f "tokens=1,2 delims=:" %%h in ("!RAW_HOST!") do (
            set "DB_HOST=%%h"
            if not "%%i"=="" set "DB_PORT=%%i"
        )
    )
)

set "CLIENT=mysql"
where mysql >nul 2>&1 || set "CLIENT=mariadb"
where %CLIENT% >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Neither mysql nor mariadb client executable found in PATH. >&2
    exit /b 1
)

REM wincheck disable=CMD2013
set "MYSQL_PWD=%DB_PASSWORD%"

set "CMD=%~1"
if "!CMD!"=="" (call :do_interactive & exit /b !errorlevel!)
if /I "!CMD!"=="help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="-h" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="query" (call :do_query "%~2" & exit /b !errorlevel!)
if /I "!CMD!"=="sql" (call :do_query "%~2" & exit /b !errorlevel!)
if /I "!CMD!"=="export" (call :do_export "%~2" & exit /b !errorlevel!)
if /I "!CMD!"=="import" (call :do_import "%~2" & exit /b !errorlevel!)

REM Treat arguments as raw query or parameters
%CLIENT% -h %DB_HOST% -P %DB_PORT% -u %DB_USER% %DB_NAME% %*
exit /b %ERRORLEVEL%

REM ## do_interactive
REM Launches an interactive database client shell connected to the WordPress database.
:do_interactive
%CLIENT% -h %DB_HOST% -P %DB_PORT% -u %DB_USER% %DB_NAME%
exit /b %ERRORLEVEL%

REM ## do_query
REM Executes a non-interactive SQL query against the configured database.
:do_query
%CLIENT% -h %DB_HOST% -P %DB_PORT% -u %DB_USER% -e "%~1" %DB_NAME%
exit /b %ERRORLEVEL%

REM ## do_export
REM Exports the WordPress database schema and contents to a SQL dump file.
:do_export
set "OUT_FILE=%~1"
if "!OUT_FILE!"=="" set "OUT_FILE=wordpress_dump.sql"
mysqldump -h %DB_HOST% -P %DB_PORT% -u %DB_USER% --single-transaction --quick %DB_NAME% > "!OUT_FILE!"
echo [OK] WordPress database exported to !OUT_FILE!
exit /b %ERRORLEVEL%

REM ## do_import
REM Imports a SQL dump file into the WordPress database.
:do_import
set "IN_FILE=%~1"
if "!IN_FILE!"=="" (
    echo [ERROR] Usage: dbshell.cmd import ^<file.sql^> >&2
    exit /b 1
)
%CLIENT% -h %DB_HOST% -P %DB_PORT% -u %DB_USER% %DB_NAME% < "!IN_FILE!"
echo [OK] WordPress database imported from !IN_FILE!
exit /b %ERRORLEVEL%

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo WordPress Database Console on Windows
echo.
echo Usage:
echo   call dbshell.cmd                    Launch interactive database shell
echo   call dbshell.cmd query "<sql>"      Execute SQL query
echo   call dbshell.cmd export [file.sql]  Export database dump
echo   call dbshell.cmd import ^<file.sql^>  Import database dump
exit /b 0
