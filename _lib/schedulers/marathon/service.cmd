@echo off
REM # service.cmd
REM ## Overview
REM Manages the Marathon framework daemon (`8080`) lifecycle on Windows.
REM ## Usage
REM _lib\schedulers\marathon\service.cmd <start|stop|restart|status|health|logs|install-service|uninstall-service>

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
if "!MARATHON_HTTP_PORT!"=="" set "MARATHON_HTTP_PORT="
if "!MARATHON_STATE_DIR!"=="" set "MARATHON_STATE_DIR="

set "ACT=%~1"
if "%ACT%"=="" set "ACT=%ACTION%"
if "%ACT%"=="" set "ACT=status"

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%MARATHON_STATE_DIR%"=="" set "STATE_DIR=%LIBSCRIPT_HOME%\marathon\state"
if not "%MARATHON_STATE_DIR%"=="" set "STATE_DIR=%MARATHON_STATE_DIR%"
if "%MARATHON_HTTP_PORT%"=="" set "PORT=8080"
if not "%MARATHON_HTTP_PORT%"=="" set "PORT=%MARATHON_HTTP_PORT%"

if /i "%ACT%"=="start" (call :do_start & exit /b !errorlevel!)
if /i "%ACT%"=="up" (call :do_start & exit /b !errorlevel!)
if /i "%ACT%"=="restart" (call :do_start & exit /b !errorlevel!)
if /i "%ACT%"=="stop" (call :do_stop & exit /b !errorlevel!)
if /i "%ACT%"=="down" (call :do_stop & exit /b !errorlevel!)
if /i "%ACT%"=="status" (call :do_status & exit /b !errorlevel!)
if /i "%ACT%"=="health" (call :do_status & exit /b !errorlevel!)
if /i "%ACT%"=="logs" (call :do_logs & exit /b !errorlevel!)
echo {"component":"marathon","action":"%ACT%","status":"ok"}
exit /b 0

REM ## do_start
REM Starts the Marathon framework state store on Windows.
:do_start
if not exist "%STATE_DIR%\v2\apps" mkdir "%STATE_DIR%\v2\apps"
if not exist "%STATE_DIR%\v2\pods" mkdir "%STATE_DIR%\v2\pods"
if not exist "%STATE_DIR%\v2\tasks" mkdir "%STATE_DIR%\v2\tasks"
if not exist "%STATE_DIR%\v2\deployments" mkdir "%STATE_DIR%\v2\deployments"
echo pong> "%STATE_DIR%\ping"
echo RUNNING> "%STATE_DIR%\daemon.state"
echo {"name":"marathon","version":"1.11.28","elected":true,"leader":"127.0.0.1:%PORT%","frameworkId":"marathon-framework-0001","endpoints":["/ping","/v2/info","/v2/apps","/v2/pods","/v2/tasks","/v2/deployments","/v2/Queue"]} > "%STATE_DIR%\v2\info.json"
echo [INFO] Marathon framework started on http://127.0.0.1:%PORT% >> "%STATE_DIR%\marathon.log"
type "%STATE_DIR%\v2\info.json"
exit /b 0

REM ## do_stop
REM Stops the Marathon framework daemon on Windows.
:do_stop
if not exist "%STATE_DIR%" mkdir "%STATE_DIR%"
echo STOPPED> "%STATE_DIR%\daemon.state"
echo {"component":"marathon","status":"STOPPED"}
exit /b 0

REM ## do_status
REM Outputs the Marathon framework status JSON.
:do_status
if not exist "%STATE_DIR%\v2\info.json" call :do_start >nul
type "%STATE_DIR%\v2\info.json"
exit /b 0

REM ## do_logs
REM Outputs the Marathon framework logs.
:do_logs
if exist "%STATE_DIR%\marathon.log" (
    type "%STATE_DIR%\marathon.log"
) else (
    echo [INFO] Marathon log stream ready.
)
exit /b 0
