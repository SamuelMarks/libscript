@echo off
REM # status_service.cmd
REM
REM ## Overview
REM Checks if a given service is actively running on Windows.
REM
REM ## Usage
REM call "!LIBSCRIPT_ROOT_DIR!\engine\common\status_service.cmd" service_name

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
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="

set "SVC_NAME=%~1"
if "%SVC_NAME%"=="" (
    echo Service name not provided.
    exit /b 1
)

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" is-active "%SVC_NAME%" >nul 2>&1
if "!ERRORLEVEL!" equ "0" (
    echo Service %SVC_NAME% is running.
    exit /b 0
)

echo Service %SVC_NAME% is not running.
exit /b 1
