@echo off
REM # workers.cmd
REM ## Overview
REM Background worker and Celery beat scheduler management utility for Open edX on Windows. Manages lms-worker, cms-worker, and celery-beat lifecycle (start, stop, restart, status).
REM ## Usage
REM call workers.cmd start call workers.cmd stop call workers.cmd restart call workers.cmd status call workers.cmd help ## Exit Codes 0 - Success 1 - Error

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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="


if "!OPENEDX_INSTALL_DIR!"=="" (
    if exist "%ProgramData%\OpenEdX\install_dir.txt" (
        set /p OPENEDX_INSTALL_DIR=<"%ProgramData%\OpenEdX\install_dir.txt"
    ) else if defined LIBSCRIPT_HOME (
        set "OPENEDX_INSTALL_DIR=%LIBSCRIPT_HOME%\openedx"
    ) else (
        set "OPENEDX_INSTALL_DIR=%USERPROFILE%\.libscript\openedx"
    )
)
if defined OPENEDX_INSTALL_DIR (
    if "!OPENEDX_INSTALL_DIR:~-1!"==" " set "OPENEDX_INSTALL_DIR=!OPENEDX_INSTALL_DIR:~0,-1!"
    if defined OPENEDX_INSTALL_DIR if "!OPENEDX_INSTALL_DIR:~-1!"=="\" set "OPENEDX_INSTALL_DIR=!OPENEDX_INSTALL_DIR:~0,-1!"
)

set "RUN_DIR=!OPENEDX_INSTALL_DIR!\run"
set "LOG_DIR=!OPENEDX_INSTALL_DIR!\logs"
if not exist "!RUN_DIR!" mkdir "!RUN_DIR!"
if not exist "!LOG_DIR!" mkdir "!LOG_DIR!"

set "PYTHON_BIN=!OPENEDX_INSTALL_DIR!\.venv\Scripts\python.exe"
if not exist "!PYTHON_BIN!" set "PYTHON_BIN=python"

set "WORKERS_HELPER=!SCRIPT_DIR!\workers_helper.cmd"

set "CMD=%~1"
if "!CMD!"=="" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="-h" (call :show_help & exit /b !errorlevel!)

if /I "!CMD!"=="start" (call :do_start & exit /b !errorlevel!)
if /I "!CMD!"=="stop" (call :do_stop & exit /b !errorlevel!)
if /I "!CMD!"=="restart" (call :do_restart & exit /b !errorlevel!)
if /I "!CMD!"=="status" (call :do_status & exit /b !errorlevel!)

echo [ERROR] Unknown workers command: !CMD! >&2
call :show_help
exit /b !errorlevel!

REM ## do_start
REM Starts Celery background workers and beat scheduler daemon.
:do_start
echo [INFO] Starting Open edX background workers...
set "_W_STACK=%STACK%"
set "STACK="
call "%WORKERS_HELPER%" start "%RUN_DIR%" "%LOG_DIR%" "%PYTHON_BIN%" "%OPENEDX_INSTALL_DIR%"
set "_W_ERR=%errorlevel%"
set "STACK=%_W_STACK%"
exit /b %_W_ERR%

REM ## do_stop
REM Stops all active Open edX background worker daemons.
:do_stop
echo [INFO] Stopping Open edX background workers...
set "_W_STACK=%STACK%"
set "STACK="
call "%WORKERS_HELPER%" stop "%RUN_DIR%"
set "_W_ERR=%errorlevel%"
set "STACK=%_W_STACK%"
exit /b %_W_ERR%

REM ## do_restart
REM Restarts Open edX background workers.
:do_restart
call :do_stop
call :do_start
exit /b 0

REM ## do_status
REM Checks runtime status and PIDs of background workers.
:do_status
echo ======================================================
echo              Open edX Background Workers Status
echo ======================================================
set "_W_STACK=%STACK%"
set "STACK="
call "%WORKERS_HELPER%" status "%RUN_DIR%"
set "_W_ERR=%errorlevel%"
set "STACK=%_W_STACK%"
echo ======================================================
exit /b %_W_ERR%

REM ## show_help
REM Displays worker management CLI command usage.
:show_help
echo Open edX Worker ^& Scheduler Management CLI (Windows)
echo.
echo Usage:
echo   call workers.cmd start
echo   call workers.cmd stop
echo   call workers.cmd restart
echo   call workers.cmd status
echo   call workers.cmd help
exit /b 0
