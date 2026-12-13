@echo off
REM # test_database_provision_schema.cmd
REM ## Overview
REM Windows verification test suite for universal schema provisioning.
REM ## Usage
REM call tests\test_database_provision_schema.cmd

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

REM # test_database_provision_schema.cmd
REM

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

REM ## prepend_path
REM Prepends a directory to PATH if not already present.
:prepend_path
for /f "delims=" %%P in (";!PATH!;") do (
    set "_PP=%%P"
    if /I "!_PP:;%~1;=!"=="!_PP!" set "PATH=%~1;!PATH!"
)
exit /b 0

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

set "TEST_DB=!_LS_TMP!\test_schema_%RANDOM%.db"

REM Setup Mock Environment
set "MOCK_DIR=!_LS_TMP!\db_prov_mock_%RANDOM%"
if not exist "%MOCK_DIR%" mkdir "%MOCK_DIR%"
set "ORIG_PATH=!PATH!"
call :prepend_path "%MOCK_DIR%"

set "MOCK_MYSQL_LOG=%MOCK_DIR%\mysql_log.txt"
echo @echo off > "%MOCK_DIR%\mysql.cmd"
echo echo MYSQL CALLED WITH: %%* ^>^> "%%MOCK_MYSQL_LOG%%" >> "%MOCK_DIR%\mysql.cmd"

set "MOCK_PSQL_LOG=%MOCK_DIR%\psql_log.txt"
echo @echo off > "%MOCK_DIR%\psql.cmd"
echo echo PSQL CALLED WITH: %%* ^>^> "%%MOCK_PSQL_LOG%%" >> "%MOCK_DIR%\psql.cmd"
echo echo %%* ^| findstr /C:"SELECT 1 FROM pg_database" ^>nul >> "%MOCK_DIR%\psql.cmd"
echo if not errorlevel 1 ( if "%%PSQL_MOCK_DB_EXISTS%%"=="1" ( echo 1 ) else ( echo. ) ) >> "%MOCK_DIR%\psql.cmd"
echo echo %%* ^| findstr /C:"SELECT 1 FROM pg_roles" ^>nul >> "%MOCK_DIR%\psql.cmd"
echo if not errorlevel 1 ( if "%%PSQL_MOCK_ROLE_EXISTS%%"=="1" ( echo 1 ) else ( echo. ) ) >> "%MOCK_DIR%\psql.cmd"

set "MOCK_MONGOSH_LOG=%MOCK_DIR%\mongosh_log.txt"
echo @echo off > "%MOCK_DIR%\mongosh.cmd"
echo echo MONGOSH CALLED WITH: %%* ^>^> "%%MOCK_MONGOSH_LOG%%" >> "%MOCK_DIR%\mongosh.cmd"

echo [TEST 1] Testing SQLite Provisioning on Windows (Pass 1)...
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\provision_schema.cmd" --engine sqlite --schema "%TEST_DB%" --user u --password p

echo [TEST 1] Testing SQLite Provisioning on Windows (Pass 2)...
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\provision_schema.cmd" --engine sqlite --schema "%TEST_DB%" --user u --password p

echo [TEST 2] Testing MySQL Provisioning on Windows...
if exist "%MOCK_MYSQL_LOG%" del "%MOCK_MYSQL_LOG%"
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\provision_schema.cmd" --engine mysql --schema "testdb" --user "testuser" --password "testpass"
findstr /C:"CREATE DATABASE IF NOT EXISTS \`testdb\`" "%MOCK_MYSQL_LOG%" >nul || ( echo Failed mysql db & exit /b 1 )
findstr /C:"CREATE USER IF NOT EXISTS 'testuser'@'localhost'" "%MOCK_MYSQL_LOG%" >nul || ( echo Failed mysql user & exit /b 1 )

echo [TEST 3] Testing Postgres Provisioning (Pass 1 - Create)...
if exist "%MOCK_PSQL_LOG%" del "%MOCK_PSQL_LOG%"
REM wincheck disable=CMD2013
set "PSQL_MOCK_DB_EXISTS=0"
REM wincheck disable=CMD2013
set "PSQL_MOCK_ROLE_EXISTS=0"
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\provision_schema.cmd" --engine postgres --schema "testdb" --user "testuser" --password "testpass"
findstr /R /C:"CREATE DATABASE .testdb." "%MOCK_PSQL_LOG%" >nul || ( echo Failed postgres db & exit /b 1 )
findstr /R /C:"CREATE USER .testuser." "%MOCK_PSQL_LOG%" >nul || ( echo Failed postgres user & exit /b 1 )

echo [TEST 3] Testing Postgres Provisioning (Pass 2 - Exists)...
if exist "%MOCK_PSQL_LOG%" del "%MOCK_PSQL_LOG%"
REM wincheck disable=CMD2013
set "PSQL_MOCK_DB_EXISTS=1"
REM wincheck disable=CMD2013
set "PSQL_MOCK_ROLE_EXISTS=1"
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\provision_schema.cmd" --engine postgres --schema "testdb" --user "testuser" --password "testpass"
findstr /C:"CREATE DATABASE" "%MOCK_PSQL_LOG%" >nul && ( echo Failed idempotency & exit /b 1 )
findstr /C:"CREATE USER" "%MOCK_PSQL_LOG%" >nul && ( echo Failed idempotency & exit /b 1 )

echo [TEST 4] Testing MongoDB Provisioning on Windows...
if exist "%MOCK_MONGOSH_LOG%" del "%MOCK_MONGOSH_LOG%"
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\provision_schema.cmd" --engine mongodb --schema "testdb" --user "testuser" --password "testpass"
findstr /C:"createUser" "%MOCK_MONGOSH_LOG%" >nul || ( echo Failed mongodb & exit /b 1 )

set "PATH=!ORIG_PATH!"
rmdir /S /Q "%MOCK_DIR%"
if exist "%TEST_DB%" del "%TEST_DB%"

echo [SUCCESS] Schema Provisioning verification succeeded on Windows^^!
endlocal
exit /b 0
