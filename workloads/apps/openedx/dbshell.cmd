@echo off
REM # dbshell.cmd
REM ## Overview
REM Database console and query execution wrapper for Open edX on Windows. Provides unified CLI access to MySQL, MongoDB, and Redis datastores.
REM ## Usage
REM call dbshell.cmd mysql [optional_mysql_args...] call dbshell.cmd mongo [optional_mongo_args...] call dbshell.cmd redis [optional_redis_args...] call dbshell.cmd query <sql_statement> call dbshell.cmd help ## Exit Codes 0 - Success 1 - Client invocation failure or missing database client binary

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
if "!SKIP_CONFIG!"=="" set "SKIP_CONFIG="


if "%OPENEDX_INSTALL_DIR%"=="" (
    if defined LIBSCRIPT_HOME (
        set "OPENEDX_INSTALL_DIR=%LIBSCRIPT_HOME%\openedx"
    ) else (
        set "OPENEDX_INSTALL_DIR=%USERPROFILE%\.libscript\openedx"
    )
)

set "CONFIG_JSON=%OPENEDX_INSTALL_DIR%\config\lms.env.json"

if "%MYSQL_HOST%"=="" set "MYSQL_HOST=127.0.0.1"
if "%MYSQL_PORT%"=="" set "MYSQL_PORT=3306"
if "%MYSQL_USER%"=="" set "MYSQL_USER=openedx"
if "%MYSQL_PASSWORD%"=="" set "MYSQL_PASSWORD=openedx_password"
if "%MYSQL_DATABASE%"=="" set "MYSQL_DATABASE=openedx"

if "%MONGODB_HOST%"=="" set "MONGODB_HOST=127.0.0.1"
if "%MONGODB_PORT%"=="" set "MONGODB_PORT=27017"
if "%MONGODB_DATABASE%"=="" set "MONGODB_DATABASE=openedx"

if "%REDIS_HOST%"=="" set "REDIS_HOST=127.0.0.1"
if "%REDIS_PORT%"=="" set "REDIS_PORT=6379"

if not "%SKIP_CONFIG%"=="1" if exist "!CONFIG_JSON!" (
    where jq >nul 2>&1
    if errorlevel 1 if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    )
    where jq >nul 2>&1
    if not errorlevel 1 (
        for /f "usebackq delims=" %%V in (`jq -r ".DATABASES.default.HOST // empty" "!CONFIG_JSON!" 2^>nul`) do if not "%%V"=="" set "MYSQL_HOST=%%V"
        for /f "usebackq delims=" %%V in (`jq -r ".DATABASES.default.PORT // empty" "!CONFIG_JSON!" 2^>nul`) do if not "%%V"=="" set "MYSQL_PORT=%%V"
        for /f "usebackq delims=" %%V in (`jq -r ".DATABASES.default.USER // empty" "!CONFIG_JSON!" 2^>nul`) do if not "%%V"=="" set "MYSQL_USER=%%V"
        for /f "usebackq delims=" %%V in (`jq -r ".DATABASES.default.PASSWORD // empty" "!CONFIG_JSON!" 2^>nul`) do if not "%%V"=="" set "MYSQL_PASSWORD=%%V"
        for /f "usebackq delims=" %%V in (`jq -r ".DATABASES.default.NAME // empty" "!CONFIG_JSON!" 2^>nul`) do if not "%%V"=="" set "MYSQL_DATABASE=%%V"
    )
)

set "CMD=%~1"
if "!CMD!"=="" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="-h" (call :show_help & exit /b !errorlevel!)

if /I "!CMD!"=="mysql" (call :do_mysql %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="mongo" (call :do_mongo %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="mongodb" (call :do_mongo %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="mongosh" (call :do_mongo %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="redis" (call :do_redis %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="redis-cli" (call :do_redis %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /I "!CMD!"=="query" (call :do_query "%~2" & exit /b !errorlevel!)
if /I "!CMD!"=="sql" (call :do_query "%~2" & exit /b !errorlevel!)

echo [ERROR] Unknown database command: !CMD! >&2
call :show_help
exit /b !errorlevel!

REM ## do_mysql
REM Connects to the MySQL database interactive shell.
:do_mysql
where mysql >nul 2>nul
if not errorlevel 1 (
    if defined MYSQL_PASSWORD (
        REM wincheck disable=CMD2013
        set "MYSQL_PWD=!MYSQL_PASSWORD!"
    )
    mysql -h !MYSQL_HOST! -P !MYSQL_PORT! -u !MYSQL_USER! !MYSQL_DATABASE! %*
    exit /b !ERRORLEVEL!
)
where mariadb >nul 2>nul
if not errorlevel 1 (
    if defined MYSQL_PASSWORD (
        REM wincheck disable=CMD2013
        set "MYSQL_PWD=!MYSQL_PASSWORD!"
    )
    mariadb -h !MYSQL_HOST! -P !MYSQL_PORT! -u !MYSQL_USER! !MYSQL_DATABASE! %*
    exit /b !ERRORLEVEL!
)
echo [ERROR] Neither mysql nor mariadb executable found in PATH. >&2
exit /b 1

REM ## do_mongo
REM Connects to the MongoDB shell.
:do_mongo
set "MONGO_URI=mongodb://!MONGODB_HOST!:!MONGODB_PORT!/!MONGODB_DATABASE!"
where mongosh >nul 2>nul
if not errorlevel 1 (
    mongosh "!MONGO_URI!" %*
    exit /b !ERRORLEVEL!
)
where mongo >nul 2>nul
if not errorlevel 1 (
    mongo "!MONGO_URI!" %*
    exit /b !ERRORLEVEL!
)
echo [ERROR] Neither mongosh nor mongo executable found in PATH. >&2
exit /b 1

REM ## do_redis
REM Connects to the Redis CLI interactive shell.
:do_redis
where redis-cli >nul 2>nul
if not errorlevel 1 (
    redis-cli -h !REDIS_HOST! -p !REDIS_PORT! %*
    exit /b !ERRORLEVEL!
)
where valkey-cli >nul 2>nul
if not errorlevel 1 (
    valkey-cli -h !REDIS_HOST! -p !REDIS_PORT! %*
    exit /b !ERRORLEVEL!
)
echo [ERROR] Neither redis-cli nor valkey-cli executable found in PATH. >&2
exit /b 1

REM ## do_query
REM Executes a non-interactive SQL statement against MySQL.
:do_query
set "SQL_QUERY=%~1"
if "!SQL_QUERY!"=="" (
    echo [ERROR] SQL query is required. >&2
    exit /b 1
)
where mysql >nul 2>nul
if not errorlevel 1 (
    if defined MYSQL_PASSWORD (
        REM wincheck disable=CMD2013
        set "MYSQL_PWD=!MYSQL_PASSWORD!"
    )
    mysql -h !MYSQL_HOST! -P !MYSQL_PORT! -u !MYSQL_USER! -e "!SQL_QUERY!" !MYSQL_DATABASE!
    exit /b !ERRORLEVEL!
)
where mariadb >nul 2>nul
if not errorlevel 1 (
    if defined MYSQL_PASSWORD (
        REM wincheck disable=CMD2013
        set "MYSQL_PWD=!MYSQL_PASSWORD!"
    )
    mariadb -h !MYSQL_HOST! -P !MYSQL_PORT! -u !MYSQL_USER! -e "!SQL_QUERY!" !MYSQL_DATABASE!
    exit /b !ERRORLEVEL!
)
echo [ERROR] No MySQL client available to execute query. >&2
exit /b 1

REM ## show_help
REM Displays database console command usage.
:show_help
echo Open edX Database Console Wrapper (Windows)
echo.
echo Usage:
echo   call dbshell.cmd mysql [optional_args...]
echo   call dbshell.cmd mongo [optional_args...]
echo   call dbshell.cmd redis [optional_args...]
echo   call dbshell.cmd query ^<sql_statement^>
echo   call dbshell.cmd help
exit /b 0
