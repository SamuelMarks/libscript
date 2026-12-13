@echo off
REM # test_openedx_docker_modes.cmd
REM ## Overview
REM Verifies on Windows that Open edX (`workloads/apps/openedx`) synthesizes both CLI-selectable
REM container topologies: (a) `--monolithic` single mega-Dockerfile and (b) `--compose` multiple
REM small role Dockerfiles coordinated by `docker-compose.yml` across online and offline modes.
REM ## Usage
REM call tests\test_openedx_docker_modes.cmd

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
REM Runs Open edX monolithic mega-Dockerfile and multi-Dockerfile Compose tests.
:root_found
set "TEST_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_openedx_docker_!RANDOM!_!RANDOM!"
if not exist "!TEST_DIR!" mkdir "!TEST_DIR!"

echo === Mode ^(a^) Online: Open edX Single Mega-Dockerfile ^(--monolithic^) ===
set "MEGA_ON=!TEST_DIR!\mega_online"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker workloads/apps/openedx --monolithic --online --out-dir "!MEGA_ON!"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\docker_validation.cmd" "!MEGA_ON!\Dockerfile" --mode online
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === Mode ^(a^) Offline: Open edX Air-Gapped Mega-Dockerfile ===
set "MEGA_OFF=!TEST_DIR!\mega_offline"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker workloads/apps/openedx "--topology=monolithic" --offline --out-dir "!MEGA_OFF!"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\docker_validation.cmd" "!MEGA_OFF!\Dockerfile" --mode offline
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === Mode ^(b^) Online: Open edX Multi-Dockerfile + Compose ^(--compose^) ===
set "COMP_ON=!TEST_DIR!\compose_online"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker workloads/apps/openedx --compose --online --with-caddy --out-dir "!COMP_ON!"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\docker_validation.cmd" "!COMP_ON!\docker-compose.yml" --mode online --expect-official "mysql,redis,mongodb,meilisearch" --expect-custom "openedx-lms,openedx-cms,openedx-workers,openedx-beat,openedx-caddy"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === Mode ^(b^) Offline: Open edX Air-Gapped Compose ===
set "COMP_OFF=!TEST_DIR!\compose_offline"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as docker workloads/apps/openedx "--topology=compose" --offline --out-dir "!COMP_OFF!"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\docker_validation.cmd" "!COMP_OFF!\docker-compose.yml" --mode offline --expect-custom "mysql,redis,mongodb,meilisearch,openedx-lms,openedx-cms,openedx-workers,openedx-beat"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

if exist "!TEST_DIR!" rd /s /q "!TEST_DIR!" >nul 2>&1
echo === All Open edX Dual-Topology Docker ^& Compose Tests Passed ===
exit /b 0

REM ## fail
REM Cleans up temporary test directory and exits non-zero.
:fail
if exist "!TEST_DIR!" rd /s /q "!TEST_DIR!" >nul 2>&1
exit /b 1
