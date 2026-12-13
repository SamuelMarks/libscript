@echo off
REM # env.cmd
REM ## Overview
REM Environment configuration script for Apache Mesos on Windows.
REM ## Usage
REM call _lib\schedulers\mesos\env.cmd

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
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%MESOS_VERSION%"=="" set "MESOS_VERSION=latest"
set "MESOS_HOME=%LIBSCRIPT_HOME%\mesos\%MESOS_VERSION%"
set "MESOS_WORK_DIR=%LIBSCRIPT_HOME%\mesos\work"
set "MESOS_MASTER=127.0.0.1:5050"
set "_CAND_P=%LIBSCRIPT_HOME%\mesos\%MESOS_VERSION%\bin"
echo ";%PATH%;" | findstr /I /C:";%_CAND_P%;" >nul 2>&1
if errorlevel 1 set "PATH=!_CAND_P!;!PATH!"
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "mesos" "%MESOS_VERSION%"
endlocal & (
    set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%"
    set "MESOS_VERSION=%MESOS_VERSION%"
    set "MESOS_HOME=%MESOS_HOME%"
    set "MESOS_WORK_DIR=%MESOS_WORK_DIR%"
    set "MESOS_MASTER=%MESOS_MASTER%"
    set "PATH=%PATH%"
)
exit /b 0
