@echo off
REM # deprovision_schema.cmd
REM
REM ## Overview
REM Safely deprovisions a multi-tenant database schema and user account on Windows.
REM Supports MySQL/MariaDB, PostgreSQL, MongoDB.
REM
REM ## Usage
REM   call deprovision_schema.cmd --engine <engine> --host <host> --port <port> --admin-user <user> --admin-pass <pass> --schema <name> --user <tenant>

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1

set "ENGINE="
set "HOST=127.0.0.1"
set "PORT="
set "ADMIN_USER="
set "ADMIN_PASS="
set "SCHEMA_NAME="
set "TENANT_USER="
call :parse_args %*
goto :run_deprovision

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_arg=%~1"
set "_val=%~2"
set "_shifts=1"
if "!_arg!"=="--engine" (
    set "ENGINE=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--host" (
    set "HOST=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--port" (
    set "PORT=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--admin-user" (
    set "ADMIN_USER=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--admin-pass" (
    set "ADMIN_PASS=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--schema" (
    set "SCHEMA_NAME=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--user" (
    set "TENANT_USER=!_val!"
    set "_shifts=2"
)
shift
if "!_shifts!"=="2" shift
goto :parse_args

REM ## run_deprovision
REM Dispatches database schema and user deprovisioning to the selected engine handler.
:run_deprovision
if "%ENGINE%"=="" ( echo Error: Missing engine >&2 & exit /b 1 )
if "%SCHEMA_NAME%"=="" ( echo Error: Missing schema >&2 & exit /b 1 )
if "%TENANT_USER%"=="" ( echo Error: Missing tenant user >&2 & exit /b 1 )

if /i "%ENGINE%"=="mysql" (
    call :do_mysql
    exit /b !ERRORLEVEL!
) else if /i "%ENGINE%"=="mariadb" (
    call :do_mysql
    exit /b !ERRORLEVEL!
) else if /i "%ENGINE%"=="postgres" (
    call :do_postgres
    exit /b !ERRORLEVEL!
) else if /i "%ENGINE%"=="postgresql" (
    call :do_postgres
    exit /b !ERRORLEVEL!
) else if /i "%ENGINE%"=="mongodb" (
    call :do_mongodb
    exit /b !ERRORLEVEL!
) else if /i "%ENGINE%"=="sqlite" (
    call :do_sqlite
    exit /b !ERRORLEVEL!
) else if /i "%ENGINE%"=="duckdb" (
    call :do_sqlite
    exit /b !ERRORLEVEL!
)
echo Error: Unsupported engine "%ENGINE%" >&2
exit /b 1

REM ## do_mysql
REM Executes schema and user provisioning or deprovisioning against a MySQL/MariaDB server.
:do_mysql
if "%PORT%"=="" set "PORT=3306"
if "%ADMIN_USER%"=="" set "ADMIN_USER=root"
set "TMP_SQL=!_LS_TMP!\deprovision_!RANDOM!.sql"
echo DROP DATABASE IF EXISTS `%SCHEMA_NAME%`; > "%TMP_SQL%"
echo DROP USER IF EXISTS '%TENANT_USER%'@'localhost'; >> "%TMP_SQL%"
echo DROP USER IF EXISTS '%TENANT_USER%'@'127.0.0.1'; >> "%TMP_SQL%"
echo DROP USER IF EXISTS '%TENANT_USER%'@'%%'; >> "%TMP_SQL%"
echo FLUSH PRIVILEGES; >> "%TMP_SQL%"
if "%ADMIN_PASS%"=="" (
    mysql -h "%HOST%" -P "%PORT%" -u "%ADMIN_USER%" < "%TMP_SQL%"
) else (
    mysql -h "%HOST%" -P "%PORT%" -u "%ADMIN_USER%" -p"%ADMIN_PASS%" < "%TMP_SQL%"
)
del "%TMP_SQL%"
exit /b 0

REM ## do_postgres
REM Executes database and role deprovisioning against a PostgreSQL server.
:do_postgres
if "%PORT%"=="" set "PORT=5432"
if "%ADMIN_USER%"=="" set "ADMIN_USER=postgres"
set "TMP_PG_SQL=!_LS_TMP!\deprovision_pg_!RANDOM!_!RANDOM!.sql"
> "!TMP_PG_SQL!" echo DROP DATABASE IF EXISTS "%SCHEMA_NAME%";
if not "%TENANT_USER%"=="" if /i not "%TENANT_USER%"=="postgres" (
    >> "!TMP_PG_SQL!" echo DROP USER IF EXISTS "%TENANT_USER%";
)
REM wincheck disable=CMD2013
set "PGPASSWORD=%ADMIN_PASS%"
psql -h "%HOST%" -p "%PORT%" -U "%ADMIN_USER%" -f "!TMP_PG_SQL!"
set "_PG_RC=!ERRORLEVEL!"
REM wincheck disable=CMD2013
set "PGPASSWORD="
del /f /q "!TMP_PG_SQL!" >nul 2>&1
exit /b !_PG_RC!

REM ## do_mongodb
REM Executes schema provisioning or deprovisioning against a MongoDB instance.
:do_mongodb
if "%PORT%"=="" set "PORT=27017"
set "MONGO_ARGS=--host %HOST% --port %PORT%"
if not "%ADMIN_USER%"=="" set "MONGO_ARGS=%MONGO_ARGS% -u %ADMIN_USER% -p %ADMIN_PASS% --authenticationDatabase admin"
set "JS_CMD=db.getSiblingDB('%SCHEMA_NAME%').dropDatabase(); db.getSiblingDB('%SCHEMA_NAME%').dropUser('%TENANT_USER%');"
mongosh %MONGO_ARGS% --eval "%JS_CMD%" --quiet
exit /b 0

REM ## do_sqlite
REM Creates or removes the SQLite database file for the target schema.
:do_sqlite
if exist "%SCHEMA_NAME%" del /Q "%SCHEMA_NAME%" "%SCHEMA_NAME%-wal" "%SCHEMA_NAME%-shm" "%SCHEMA_NAME%.wal" "%SCHEMA_NAME%.shm" 2>nul
exit /b 0
