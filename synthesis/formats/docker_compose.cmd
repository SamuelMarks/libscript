@echo off
REM # docker_compose.cmd
REM ## Overview
REM Format driver on Windows for `libscript.cmd package-as docker_compose`, synthesizing
REM coordinated `docker-compose.yml` topologies reusing official upstream OCI backing images
REM alongside small custom `Dockerfile.<service>` files via `synthesis\docker\build_compose.cmd`.
REM ## Usage
REM call synthesis\formats\docker_compose.cmd [OPTIONS] [<workload_or_json> | <component> [version] [url] ...]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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
REM Delegates directly to synthesis\docker\build_compose.cmd.
:root_found
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\build_compose.cmd" %*
exit /b !ERRORLEVEL!
