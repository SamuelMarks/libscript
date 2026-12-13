@echo off
REM # create_server_block.cmd
REM
REM ## Overview
REM Lifecycle script for create_server_block.cmd.
REM
REM ## Usage
REM Refer to the internal functions of create_server_block.cmd for implementation details.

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
if "!ENV_SCRIPT_FILE!"=="" set "ENV_SCRIPT_FILE="
if "!LISTEN!"=="" set "LISTEN="
if "!LOCATIONS!"=="" set "LOCATIONS="
if "!SERVER_NAME!"=="" set "SERVER_NAME="


if not "%ENV_SCRIPT_FILE%"=="" (
    if exist "%ENV_SCRIPT_FILE%" call "%ENV_SCRIPT_FILE%"
)

if "%NGINX_SERVER_NAME%"=="" set "NGINX_SERVER_NAME=%SERVER_NAME%"
if "%NGINX_SERVER_NAME%"=="" set "NGINX_SERVER_NAME=localhost"

if "%NGINX_LISTEN%"=="" set "NGINX_LISTEN=%LISTEN%"
if "%NGINX_LISTEN%"=="" set "NGINX_LISTEN=80"

echo map $http_upgrade $connection_upgrade {
echo     default upgrade;
echo     ''      close;
echo }
echo.
echo server {
echo     server_name %NGINX_SERVER_NAME%;
echo     listen %NGINX_LISTEN%;
echo.
if not "%LOCATIONS%"=="" (
    echo.%LOCATIONS%
)
echo }
exit /b 0
