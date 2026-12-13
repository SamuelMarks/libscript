@echo off
REM # test_docker_official_base_reuse.cmd
REM
REM ## Overview
REM Verifies official Docker Hub runtime base image reuse, multi-stage COPY --from= libc guardrails, --variant=distro layers, and 2x idempotency on Windows.
REM
REM ## Usage
REM call tests\test_docker_official_base_reuse.cmd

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
REM Runs official Docker Hub base image reuse and multi-stage verification cases.
:root_found
set "TEST_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_dk_base_!RANDOM!_!RANDOM!"
if not exist "!TEST_DIR!" mkdir "!TEST_DIR!"

echo === 1. Single-Runtime Official Base Images ===
set "DF_NODE=!TEST_DIR!\Dockerfile.node22"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as dockerfile "--variant=distro-runtimes" --out "!DF_NODE!" nodejs 22 my_web_app 1.0.0
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!DF_NODE!" "FROM node:22-bookworm-slim" "Node 22 selects FROM node:22-bookworm-slim"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

copy /y "!DF_NODE!" "!DF_NODE!.first" >nul
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as dockerfile "--variant=distro-runtimes" --out "!DF_NODE!" nodejs 22 my_web_app 1.0.0
if errorlevel 1 (call :fail & exit /b !errorlevel!)
fc /b "!DF_NODE!" "!DF_NODE!.first" >nul 2>&1
if errorlevel 1 (call :fail & exit /b !errorlevel!)
echo [PASS] 2x Dockerfile idempotency verified

set "DF_PY=!TEST_DIR!\Dockerfile.py312"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as dockerfile "--variant=distro-runtimes" --out "!DF_PY!" python 3.12 my_server_api 1.2.0
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!DF_PY!" "FROM python:3.12-slim-bookworm" "Python 3.12 selects FROM python:3.12-slim-bookworm"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

set "DF_ALP=!TEST_DIR!\Dockerfile.node_alpine"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as dockerfile "--variant=distro-runtimes" "--base=alpine" --out "!DF_ALP!" nodejs 22 my_web_app 1.0.0
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!DF_ALP!" "FROM node:22-alpine" "--base=alpine selects FROM node:22-alpine"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === 2. Multi-Stage COPY --from= ===
set "DF_MS=!TEST_DIR!\Dockerfile.multistage"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as dockerfile "--variant=distro-runtimes" "--docker-runtime-reuse=multistage" --out "!DF_MS!" python 3.12 nodejs 22 my_fullstack_app 1.0.0
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!DF_MS!" "FROM node:22-bookworm-slim AS rt_nodejs" "Multi-stage secondary stage emitted"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!DF_MS!" "COPY --from=rt_nodejs /usr/local/bin/node /usr/local/bin/node" "Multi-stage COPY --from= emitted"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\docker_validation.cmd" "!DF_MS!" --mode online
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === 3. Compose --variant=distro ===
set "C_DIR=!TEST_DIR!\compose_distro"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker_compose "--variant=distro" --out-dir "!C_DIR!" postgres 16 redis 7.2 python 3.12 my_server_api 1.2.0
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!C_DIR!\docker-compose.yml" "image: postgres:16-alpine" "Compose --variant=distro reuses postgres:16-alpine"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
call :assert_contains "!C_DIR!\Dockerfile.my_server_api" "FROM python:3.12-slim-bookworm" "Compose service Dockerfile reuses FROM python:3.12-slim-bookworm"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

if exist "!TEST_DIR!" rd /s /q "!TEST_DIR!" >nul 2>&1
echo === All Windows Docker Official Base Reuse Tests Passed ===
exit /b 0

REM ## assert_contains
REM Verifies file (%1) contains literal string (%2).
:assert_contains
findstr /C:"%~2" "%~1" >nul 2>&1
if errorlevel 1 (
    echo [FAIL] %~3 ^(missing: %~2^) 1>&2
    exit /b 1
)
echo [PASS] %~3
exit /b 0

REM ## fail
REM Cleans temporary directory and exits 1.
:fail
if exist "!TEST_DIR!" rd /s /q "!TEST_DIR!" >nul 2>&1
exit /b 1
