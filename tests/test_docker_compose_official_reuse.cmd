@echo off
REM # test_docker_compose_official_reuse.cmd
REM ## Overview
REM Verifies official upstream Docker image reuse (postgres:16-alpine, redis:7.2-alpine) on Windows
REM alongside custom LibScript service Dockerfiles in `docker-compose.yml`, language runtime folding,
REM `--custom-components` / `--no-official-images` overrides, and 2x idempotency.
REM ## Usage
REM call tests\test_docker_compose_official_reuse.cmd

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
REM Executes official image reuse and custom service Dockerfile verification cases.
:root_found
set "TEST_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_compose_reuse_!RANDOM!_!RANDOM!"
if not exist "!TEST_DIR!" mkdir "!TEST_DIR!"

echo === 1. CLI Mixed Stack: Official Postgres ^& Redis + Folded Python + Custom App ^& Nginx ===
set "DIR_CLI=!TEST_DIR!\cli_stack"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker_compose --out-dir "!DIR_CLI!" redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16
if errorlevel 1 (call :fail & exit /b !errorlevel!)

if not exist "!DIR_CLI!\Dockerfile.my_server_api" (call :fail & exit /b !errorlevel!)
if not exist "!DIR_CLI!\Dockerfile.nginx" (call :fail & exit /b !errorlevel!)
if exist "!DIR_CLI!\Dockerfile.postgres" (call :fail & exit /b !errorlevel!)
if exist "!DIR_CLI!\Dockerfile.redis" (call :fail & exit /b !errorlevel!)
if exist "!DIR_CLI!\Dockerfile.python" (call :fail & exit /b !errorlevel!)

call :assert_contains "!DIR_CLI!\docker-compose.yml" "image: postgres:16-alpine" "Official postgres:16-alpine reused"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!DIR_CLI!\docker-compose.yml" "image: redis:7.2-alpine" "Official redis:7.2-alpine reused"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!DIR_CLI!\Dockerfile.my_server_api" "ADD https://www.python.org/ftp/python/3.12.3/Python-3.12.3.tgz" "Python 3.12 folded into Dockerfile.my_server_api"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\docker_validation.cmd" "!DIR_CLI!\docker-compose.yml" --mode online --expect-official "postgres,redis" --expect-custom "my_server_api,nginx"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === 2. Per-Component --custom-components=postgres Override ===
set "DIR_CUST=!TEST_DIR!\custom_pg"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker_compose --out-dir "!DIR_CUST!" "--custom-components=postgres" redis 7.2 my_server_api 1.2.0 postgres 16
if errorlevel 1 (call :fail & exit /b !errorlevel!)
if not exist "!DIR_CUST!\Dockerfile.postgres" (call :fail & exit /b !errorlevel!)
if exist "!DIR_CUST!\Dockerfile.redis" (call :fail & exit /b !errorlevel!)

echo === 3. 2x Rerun Idempotency ===
copy /y "!DIR_CLI!\docker-compose.yml" "!TEST_DIR!\compose.first" >nul
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker_compose --out-dir "!DIR_CLI!" redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16
if errorlevel 1 (call :fail & exit /b !errorlevel!)
fc /b "!DIR_CLI!\docker-compose.yml" "!TEST_DIR!\compose.first" >nul 2>&1
if errorlevel 1 (call :fail & exit /b !errorlevel!)
echo [PASS] 2x rerun produced identical byte-for-byte docker-compose.yml

if exist "!TEST_DIR!" rd /s /q "!TEST_DIR!" >nul 2>&1
echo === All Docker Compose Official Reuse Tests Passed ===
exit /b 0

REM ## fail
REM Cleans up temporary test directory and exits non-zero.
:fail
if exist "!TEST_DIR!" rd /s /q "!TEST_DIR!" >nul 2>&1
exit /b 1

REM ## assert_contains
REM Verifies that file (%1) contains literal string (%2).
:assert_contains
findstr /C:"%~2" "%~1" >nul 2>&1
if errorlevel 1 (
    echo [FAIL] %~3 ^(missing: %~2^) >&2
    exit /b 1
)
echo [PASS] %~3
exit /b 0
