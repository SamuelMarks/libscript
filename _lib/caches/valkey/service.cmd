@echo off
REM # service.cmd
REM ## Overview
REM Manages background service lifecycle operations (start, stop, status, configure, override-env) and persistent VALKEY_DATA_DIR / REDIS_DATA_DIR configuration for the valkey component on Windows.
REM ## Usage
REM service.cmd [action]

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
if "!ACTION!"=="" set "ACTION="
if "!LIBSCRIPT_SERVICE_NAME!"=="" set "LIBSCRIPT_SERVICE_NAME="

set "STACK="
call "!SCRIPT_DIR!\env.cmd"
set "_ACT=%~1"
if "!_ACT!"=="" set "_ACT=%ACTION%"
if "!_ACT!"=="" exit /b 0
set "_SVC=%LIBSCRIPT_SERVICE_NAME%"
if "!_SVC!"=="" set "_SVC=valkey"

if /i "!_ACT!"=="configure" (
    call :configure_valkey_storage "%~2"
    exit /b !ERRORLEVEL!
)
if /i "!_ACT!"=="override-env" (
    call :configure_valkey_storage "%~2"
    exit /b !ERRORLEVEL!
)
if /i "!_ACT!"=="start" call :configure_valkey_storage
if /i "!_ACT!"=="restart" call :configure_valkey_storage
if /i "!_ACT!"=="up" call :configure_valkey_storage
if /i "!_ACT!"=="install-service" call :configure_valkey_storage

exit /b 0

REM ## configure_valkey_storage
REM Ensures the persistent Valkey data directory exists, grants service ACLs, and persists VALKEY_DATA_DIR and REDIS_DATA_DIR overrides on Windows.
:configure_valkey_storage
set "_CVS_DIR=%~1"
if /i "!_CVS_DIR!"=="valkey" set "_CVS_DIR="
if /i "!_CVS_DIR!"=="valkey-server" set "_CVS_DIR="
if /i "!_CVS_DIR!"=="redis" set "_CVS_DIR="
if /i "!_CVS_DIR!"=="redis-server" set "_CVS_DIR="
if /i "!_CVS_DIR!"=="libscript_valkey" set "_CVS_DIR="
if "!_CVS_DIR!"=="" set "_CVS_DIR=!VALKEY_DATA_DIR!"
if "!_CVS_DIR!"=="" set "_CVS_DIR=!REDIS_DATA_DIR!"
if "!_CVS_DIR!"=="" exit /b 0
set "VALKEY_DATA_DIR=!_CVS_DIR!"
set "REDIS_DATA_DIR=!_CVS_DIR!"
if not exist "!VALKEY_DATA_DIR!" mkdir "!VALKEY_DATA_DIR!" >nul 2>&1
icacls "!VALKEY_DATA_DIR!" /grant "*S-1-5-32-544:(OI)(CI)F" /grant "*S-1-5-18:(OI)(CI)F" /T /C /Q >nul 2>&1
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" override-env "!_SVC!" "VALKEY_DATA_DIR=!VALKEY_DATA_DIR!" "REDIS_DATA_DIR=!REDIS_DATA_DIR!" >nul 2>&1
exit /b 0
