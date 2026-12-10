@echo off
:: # dbshell.cmd
:: ## Overview
:: Database console and query execution wrapper for Open edX on Windows. Provides unified CLI access to MySQL, MongoDB, and Redis datastores.
:: ## Usage
:: call dbshell.cmd mysql [optional_mysql_args...] call dbshell.cmd mongo [optional_mongo_args...] call dbshell.cmd redis [optional_redis_args...] call dbshell.cmd query <sql_statement> call dbshell.cmd help ## Exit Codes 0 - Success 1 - Client invocation failure or missing database client binary

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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
        for /f "usebackq tokens=1,* delims==" %%K in (`jq -r "(.DATABASES.default // {}) as $db | (if ($db.HOST // \"\") != \"\" then \"MYSQL_HOST=\" + ($db.HOST | tostring) else empty end), (if ($db.PORT // \"\") != \"\" then \"MYSQL_PORT=\" + ($db.PORT | tostring) else empty end), (if ($db.USER // \"\") != \"\" then \"MYSQL_USER=\" + ($db.USER | tostring) else empty end), (if ($db.PASSWORD // \"\") != \"\" then \"MYSQL_PASSWORD=\" + ($db.PASSWORD | tostring) else empty end), (if ($db.NAME // \"\") != \"\" then \"MYSQL_DATABASE=\" + ($db.NAME | tostring) else empty end)" "!CONFIG_JSON!" 2^>nul`) do (
            if not "%%L"=="" set "%%K=%%L"
        )
    )
)

set "CMD=%~1"
if "%CMD%"=="" goto show_help
if "%CMD%"=="help" goto show_help
if "%CMD%"=="--help" goto show_help
if "%CMD%"=="-h" goto show_help

if "%CMD%"=="mysql" goto do_mysql
if "%CMD%"=="mongo" goto do_mongo
if "%CMD%"=="mongodb" goto do_mongo
if "%CMD%"=="mongosh" goto do_mongo
if "%CMD%"=="redis" goto do_redis
if "%CMD%"=="redis-cli" goto do_redis
if "%CMD%"=="query" goto do_query
if "%CMD%"=="sql" goto do_query

echo [ERROR] Unknown database command: %CMD% >&2
goto show_help

:: ## do_mysql
:: Connects to the MySQL database interactive shell.
:do_mysql
shift
where mysql >nul 2>nul
if not errorlevel 1 (
    if defined MYSQL_PASSWORD set "MYSQL_PWD=%MYSQL_PASSWORD%"
    mysql -h %MYSQL_HOST% -P %MYSQL_PORT% -u %MYSQL_USER% %MYSQL_DATABASE% %*
    exit /b !ERRORLEVEL!
)
where mariadb >nul 2>nul
if not errorlevel 1 (
    if defined MYSQL_PASSWORD set "MYSQL_PWD=%MYSQL_PASSWORD%"
    mariadb -h %MYSQL_HOST% -P %MYSQL_PORT% -u %MYSQL_USER% %MYSQL_DATABASE% %*
    exit /b !ERRORLEVEL!
)
echo [ERROR] Neither mysql nor mariadb executable found in PATH. >&2
exit /b 1

:: ## do_mongo
:: Connects to the MongoDB shell.
:do_mongo
shift
set "MONGO_URI=mongodb://%MONGODB_HOST%:%MONGODB_PORT%/%MONGODB_DATABASE%"
where mongosh >nul 2>nul
if not errorlevel 1 (
    mongosh "%MONGO_URI%" %*
    exit /b !ERRORLEVEL!
)
where mongo >nul 2>nul
if not errorlevel 1 (
    mongo "%MONGO_URI%" %*
    exit /b !ERRORLEVEL!
)
echo [ERROR] Neither mongosh nor mongo executable found in PATH. >&2
exit /b 1

:: ## do_redis
:: Connects to the Redis CLI interactive shell.
:do_redis
shift
where redis-cli >nul 2>nul
if not errorlevel 1 (
    redis-cli -h %REDIS_HOST% -p %REDIS_PORT% %*
    exit /b !ERRORLEVEL!
)
where valkey-cli >nul 2>nul
if not errorlevel 1 (
    valkey-cli -h %REDIS_HOST% -p %REDIS_PORT% %*
    exit /b !ERRORLEVEL!
)
echo [ERROR] Neither redis-cli nor valkey-cli executable found in PATH. >&2
exit /b 1

:: ## do_query
:: Executes a non-interactive SQL statement against MySQL.
:do_query
shift
set "SQL_QUERY=%~1"
if "%SQL_QUERY%"=="" (
    echo [ERROR] SQL query is required. >&2
    exit /b 1
)
where mysql >nul 2>nul
if not errorlevel 1 (
    if defined MYSQL_PASSWORD set "MYSQL_PWD=%MYSQL_PASSWORD%"
    mysql -h %MYSQL_HOST% -P %MYSQL_PORT% -u %MYSQL_USER% -e "%SQL_QUERY%" %MYSQL_DATABASE%
    exit /b !ERRORLEVEL!
)
where mariadb >nul 2>nul
if not errorlevel 1 (
    if defined MYSQL_PASSWORD set "MYSQL_PWD=%MYSQL_PASSWORD%"
    mariadb -h %MYSQL_HOST% -P %MYSQL_PORT% -u %MYSQL_USER% -e "%SQL_QUERY%" %MYSQL_DATABASE%
    exit /b !ERRORLEVEL!
)
echo [ERROR] No MySQL client available to execute query. >&2
exit /b 1

:: ## show_help
:: Displays database console command usage.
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
