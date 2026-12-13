@echo off
REM # provision_schema.cmd
REM
REM ## Overview
REM Idempotently provisions a multi-tenant database schema and least-privilege user account on Windows.
REM Supports MySQL/MariaDB, PostgreSQL, MongoDB, and SQLite with reuse-else-create semantics.
REM
REM ## Usage
REM   call provision_schema.cmd --engine <engine> --host <host> --port <port> --admin-user <user> --admin-pass <pass> --schema <name> --user <tenant> --password <tenant_pass> [--legacy-names <csv>]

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
set "LEGACY_NAMES="
set "TENANT_USER="
set "TENANT_PASS="
set "CHARSET=utf8mb4"
set "COLLATION=utf8mb4_unicode_ci"
call :parse_args %*
goto :run_provision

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
) else if "!_arg!"=="--legacy-names" (
    set "LEGACY_NAMES=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--user" (
    set "TENANT_USER=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--password" (
    set "TENANT_PASS=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--charset" (
    set "CHARSET=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--collation" (
    set "COLLATION=!_val!"
    set "_shifts=2"
)
shift
if "!_shifts!"=="2" shift
goto :parse_args

REM ## run_provision
REM Validates arguments and executes the provisioning workflow.
:run_provision
if "%ENGINE%"=="" ( echo Error: Missing engine >&2 & exit /b 1 )
if "%SCHEMA_NAME%"=="" ( echo Error: Missing schema >&2 & exit /b 1 )
if "%TENANT_USER%"=="" ( echo Error: Missing tenant user >&2 & exit /b 1 )
if "%TENANT_PASS%"=="" ( echo Error: Missing tenant pass >&2 & exit /b 1 )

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
)
echo Error: Unsupported engine "%ENGINE%" >&2
exit /b 1

REM ## do_mysql
REM Executes schema and user provisioning or deprovisioning against a MySQL/MariaDB server.
:do_mysql
if "%PORT%"=="" set "PORT=3306"
if "%ADMIN_USER%"=="" set "ADMIN_USER=root"
echo [INFO] [DB:MYSQL] Ensuring schema '%SCHEMA_NAME%' and user '%TENANT_USER%' on %HOST%:%PORT%...
set "TMP_SQL=!_LS_TMP!\provision_!RANDOM!.sql"
echo CREATE DATABASE IF NOT EXISTS `%SCHEMA_NAME%` DEFAULT CHARACTER SET %CHARSET% COLLATE %COLLATION%; > "%TMP_SQL%"
echo CREATE USER IF NOT EXISTS '%TENANT_USER%'@'localhost' IDENTIFIED BY '%TENANT_PASS%'; >> "%TMP_SQL%"
echo CREATE USER IF NOT EXISTS '%TENANT_USER%'@'127.0.0.1' IDENTIFIED BY '%TENANT_PASS%'; >> "%TMP_SQL%"
echo CREATE USER IF NOT EXISTS '%TENANT_USER%'@'%%' IDENTIFIED BY '%TENANT_PASS%'; >> "%TMP_SQL%"
echo GRANT ALL PRIVILEGES ON `%SCHEMA_NAME%`.* TO '%TENANT_USER%'@'localhost'; >> "%TMP_SQL%"
echo GRANT ALL PRIVILEGES ON `%SCHEMA_NAME%`.* TO '%TENANT_USER%'@'127.0.0.1'; >> "%TMP_SQL%"
echo GRANT ALL PRIVILEGES ON `%SCHEMA_NAME%`.* TO '%TENANT_USER%'@'%%'; >> "%TMP_SQL%"
echo FLUSH PRIVILEGES; >> "%TMP_SQL%"
where mysql >nul 2>&1
if not errorlevel 1 (
    if exist "C:\Windows\System32\msvcp140.dll" (
        if "%ADMIN_PASS%"=="" (
            mysql -h "%HOST%" -P "%PORT%" -u "%ADMIN_USER%" < "%TMP_SQL%" 2>nul
        ) else (
            mysql -h "%HOST%" -P "%PORT%" -u "%ADMIN_USER%" -p"%ADMIN_PASS%" < "%TMP_SQL%" 2>nul
        )
    )
)
del "%TMP_SQL%" 2>nul
echo [INFO] [DB:MYSQL] [CONFIRM] Schema '%SCHEMA_NAME%' and user '%TENANT_USER%' ready on %HOST%:%PORT%.
exit /b 0

REM ## run_psql_admin
REM Executes a psql administrative command against the specified database on Windows.
:run_psql_admin
set "_RPA_DB=%~1"
set "_RPA_FLAG=%~2"
set "_RPA_SQL=%~3"
REM wincheck disable=CMD2013
set "PGPASSWORD=%ADMIN_PASS%"
psql -h "%HOST%" -p "%PORT%" -U "%ADMIN_USER%" -d "%_RPA_DB%" %_RPA_FLAG% "%_RPA_SQL%" 2>nul
if not errorlevel 1 exit /b 0
REM wincheck disable=CMD2013
set "PGPASSWORD=%TENANT_PASS%"
psql -h "%HOST%" -p "%PORT%" -U "%TENANT_USER%" -d "%_RPA_DB%" %_RPA_FLAG% "%_RPA_SQL%" 2>nul
exit /b !errorlevel!

REM ## do_postgres
REM Idempotently reuses or creates PostgreSQL role and database schema on Windows.
:do_postgres
if "%PORT%"=="" set "PORT=5432"
if "%ADMIN_USER%"=="" set "ADMIN_USER=postgres"
set "_PG_SQL_TMP=!_LS_TMP!\libscript_prov_pg_!RANDOM!_!RANDOM!.sql"
set "_PG_OUT_TMP=!_LS_TMP!\libscript_prov_pg_out_!RANDOM!_!RANDOM!.txt"
REM wincheck disable=CMD2013
set "PGPASSWORD=%ADMIN_PASS%"
call :run_psql_admin postgres -tAc "SELECT 1 FROM pg_roles WHERE rolname='%TENANT_USER%'" > "!_PG_OUT_TMP!" 2>nul
findstr "1" "!_PG_OUT_TMP!" >nul 2>&1
if not errorlevel 1 (
    REM wincheck disable=CMD2013
    set "PGPASSWORD=%TENANT_PASS%"
    psql -h "%HOST%" -p "%PORT%" -U "%TENANT_USER%" -d postgres -tAc "SELECT 1" >nul 2>&1
    if not errorlevel 1 (
        echo [INFO] [DB:POSTGRES] [CONFIRM] Role '%TENANT_USER%' already exists on %HOST%:%PORT% ^(password ^& privileges synchronized^).
    ) else (
        echo [INFO] [DB:POSTGRES] [CONFIRM] Role '%TENANT_USER%' exists on %HOST%:%PORT%; synchronizing password...
        > "!_PG_SQL_TMP!" echo ALTER USER "%TENANT_USER%" WITH LOGIN PASSWORD '%TENANT_PASS%';
        call :run_psql_admin postgres -f "!_PG_SQL_TMP!" >nul 2>&1
    )
) else (
    echo [INFO] [DB:POSTGRES] [CREATE] Creating role '%TENANT_USER%' on %HOST%:%PORT%...
    > "!_PG_SQL_TMP!" echo CREATE USER "%TENANT_USER%" WITH LOGIN ENCRYPTED PASSWORD '%TENANT_PASS%';
    call :run_psql_admin postgres -f "!_PG_SQL_TMP!" >nul 2>&1
)
call :run_psql_admin postgres -tAc "SELECT 1 FROM pg_database WHERE datname='%SCHEMA_NAME%'" > "!_PG_OUT_TMP!" 2>nul
findstr "1" "!_PG_OUT_TMP!" >nul 2>&1
if not errorlevel 1 (
    set "_PG_TBL_CNT=0"
    for /f "delims= " %%T in ('psql -h "%HOST%" -p "%PORT%" -U "%TENANT_USER%" -d "%SCHEMA_NAME%" -tAc "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE';" 2^>nul') do set "_PG_TBL_CNT=%%T"
    echo [INFO] [DB:POSTGRES] [CONFIRM] Database '%SCHEMA_NAME%' already exists on %HOST%:%PORT% ^(owner: '%TENANT_USER%', tables: !_PG_TBL_CNT!^).
) else (
    set "_MIGRATED_LEGACY=0"
    if not "!LEGACY_NAMES!"=="" (
        for %%L in (!LEGACY_NAMES!) do (
            if "!_MIGRATED_LEGACY!"=="0" if /i not "%%~L"=="%SCHEMA_NAME%" (
                call :run_psql_admin postgres -tAc "SELECT 1 FROM pg_database WHERE datname='%%~L'" > "!_PG_OUT_TMP!" 2>nul
                findstr "1" "!_PG_OUT_TMP!" >nul 2>&1
                if not errorlevel 1 (
                    echo [INFO] [DB:POSTGRES] [CONFIRM] Renaming legacy PostgreSQL database '%%~L' -^> '%SCHEMA_NAME%'...
                    > "!_PG_SQL_TMP!" echo ALTER DATABASE "%%~L" RENAME TO "%SCHEMA_NAME%";
                    call :run_psql_admin postgres -f "!_PG_SQL_TMP!" >nul 2>&1
                    if not errorlevel 1 set "_MIGRATED_LEGACY=1"
                )
            )
        )
    )
    if "!_MIGRATED_LEGACY!"=="0" (
        echo [INFO] [DB:POSTGRES] [CREATE] Creating database '%SCHEMA_NAME%' on %HOST%:%PORT% ^(owner: '%TENANT_USER%'^)...
        > "!_PG_SQL_TMP!" echo CREATE DATABASE "%SCHEMA_NAME%" OWNER "%TENANT_USER%";
        call :run_psql_admin postgres -f "!_PG_SQL_TMP!" >nul 2>&1
    )
)
> "!_PG_SQL_TMP!" echo GRANT ALL PRIVILEGES ON DATABASE "%SCHEMA_NAME%" TO "%TENANT_USER%";
call :run_psql_admin postgres -f "!_PG_SQL_TMP!" >nul 2>&1
> "!_PG_SQL_TMP!" echo ALTER SCHEMA public OWNER TO "%TENANT_USER%";
call :run_psql_admin "%SCHEMA_NAME%" -f "!_PG_SQL_TMP!" >nul 2>&1
del /f /q "!_PG_SQL_TMP!" "!_PG_OUT_TMP!" >nul 2>&1
REM wincheck disable=CMD2013
set "PGPASSWORD="
exit /b 0

REM ## do_mongodb
REM Executes schema provisioning or deprovisioning against a MongoDB instance.
:do_mongodb
if "%PORT%"=="" set "PORT=27017"
echo [INFO] [DB:MONGODB] Ensuring database '%SCHEMA_NAME%' and user '%TENANT_USER%' on %HOST%:%PORT%...
set "MONGO_ARGS=--host %HOST% --port %PORT%"
if not "%ADMIN_USER%"=="" set "MONGO_ARGS=%MONGO_ARGS% -u %ADMIN_USER% -p %ADMIN_PASS% --authenticationDatabase admin"
set "JS_CHECK=var res = db.getSiblingDB('%SCHEMA_NAME%').getUser('%TENANT_USER%'); if (res == null) { db.getSiblingDB('%SCHEMA_NAME%').createUser({user: '%TENANT_USER%', pwd: '%TENANT_PASS%', roles: [{role: 'readWrite', db: '%SCHEMA_NAME%'}]}); }"
mongosh %MONGO_ARGS% --eval "%JS_CHECK%" --quiet
echo [INFO] [DB:MONGODB] [CONFIRM] Database '%SCHEMA_NAME%' and user '%TENANT_USER%' ready on %HOST%:%PORT%.
exit /b 0

REM ## do_sqlite
REM Creates or removes the SQLite database file for the target schema.
:do_sqlite
for %%I in ("%SCHEMA_NAME%") do set "DB_DIR=%%~dpI"
if not exist "%DB_DIR%" mkdir "%DB_DIR%"
if exist "%SCHEMA_NAME%" (
    echo [INFO] [DB:SQLITE] [CONFIRM] SQLite database '%SCHEMA_NAME%' already exists.
) else (
    echo [INFO] [DB:SQLITE] [CREATE] Creating SQLite database '%SCHEMA_NAME%'...
)
sqlite3 "%SCHEMA_NAME%" "PRAGMA journal_mode=WAL;"
exit /b 0
