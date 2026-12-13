@echo off
REM # healthcheck.cmd
REM ## Overview
REM Full-stack diagnostic and health probe module for WordPress 7.1.2 on Windows. Validates PHP runtime, database connectivity, and core file integrity.
REM ## Usage
REM call healthcheck.cmd [--json]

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

if /I "%~1"=="help" (call :show_help & exit /b 0)
if /I "%~1"=="--help" (call :show_help & exit /b 0)
if /I "%~1"=="-h" (call :show_help & exit /b 0)

set "STATUS_PHP=FAIL"
if exist "!SCRIPT_DIR!\status_runtimes.cmd" (
    call "!SCRIPT_DIR!\status_runtimes.cmd" "languages/php" >nul 2>&1
    if not errorlevel 1 set "STATUS_PHP=OK"
)
where php >nul 2>&1
if not errorlevel 1 (
    for /f "delims=" %%v in ('php -r "echo PHP_VERSION;" 2^>nul') do set "STATUS_PHP=OK (%%v)"
    if "!STATUS_PHP!"=="FAIL" set "STATUS_PHP=OK"
)

set "STATUS_CORE=FAIL"
if exist "%WORDPRESS_WWWROOT%\index.php" (
    if exist "%WP_CONFIG%" set "STATUS_CORE=OK"
)

set "STATUS_DB=FAIL"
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

if exist "!SCRIPT_DIR!\dbshell.cmd" if exist "%WP_CONFIG%" (
    call "!SCRIPT_DIR!\dbshell.cmd" query "SELECT 1;" >nul 2>&1
    if not errorlevel 1 set "STATUS_DB=OK"
)
if "!STATUS_DB!"=="FAIL" if exist "!SCRIPT_DIR!\status_databases.cmd" (
    call "!SCRIPT_DIR!\status_databases.cmd" "databases/mysql" >nul 2>&1
    if not errorlevel 1 set "STATUS_DB=OK"
)
if "!STATUS_DB!"=="FAIL" (
    where mysql >nul 2>&1
    if not errorlevel 1 (
        REM wincheck disable=CMD2013
        set "MYSQL_PWD=%DB_PASSWORD%"
        mysql -h %DB_HOST% -P %DB_PORT% -u %DB_USER% -e "SELECT 1;" %DB_NAME% >nul 2>&1
        if not errorlevel 1 set "STATUS_DB=OK"
    )
)

if "%~1"=="--json" (
    echo {"php":"%STATUS_PHP%","core_files":"%STATUS_CORE%","database":"%STATUS_DB%"}
    exit /b 0
)

echo.
echo ================= WordPress 7.1.2 Diagnostics (Windows) =================
echo   PHP Runtime     : %STATUS_PHP%
echo   WordPress Core  : %STATUS_CORE% (%WORDPRESS_WWWROOT%)
echo   Database        : %STATUS_DB% (%DB_HOST%:%DB_PORT% / %DB_NAME%)
echo =========================================================================
echo.

if "%STATUS_CORE%"=="OK" (
    echo [OK] WordPress platform diagnostics completed.
) else (
    echo [WARN] WordPress core files or database not yet configured.
)
exit /b 0

REM ## show_help
REM Displays usage instructions for the WordPress healthcheck utility.
:show_help
echo WordPress Healthcheck Diagnostics (Windows)
echo.
echo Usage:
echo   call healthcheck.cmd [--json]
echo   call healthcheck.cmd help
exit /b 0
