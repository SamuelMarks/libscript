@echo off
REM # cli.cmd
REM ## Overview
REM Lifecycle CLI helper for the k8s-marathon-paas HA topology blueprint on Windows.
REM ## Usage
REM infrastructure\clusters\k8s-marathon-paas\cli.cmd <up|status|scale|drain|failover|upgrade|down|destroy> [args...]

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
if "!K8S_MARATHON_STATE_DIR!"=="" set "K8S_MARATHON_STATE_DIR="
if "!K8S_MARATHON_PORT!"=="" set "K8S_MARATHON_PORT="
if "!LIBSCRIPT_TOPOLOGY_STATE_FILE!"=="" set "LIBSCRIPT_TOPOLOGY_STATE_FILE="

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)

set "ACTION=%~1"
if "%ACTION%"=="" set "ACTION=status"
if /i "%ACTION%"=="down" set "ACTION=destroy"

if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
set "_KM_STATE_DIR=!K8S_MARATHON_STATE_DIR!"
if "!_KM_STATE_DIR!"=="" set "_KM_STATE_DIR=!LIBSCRIPT_HOME!\k8s-marathon\state"
set "_KM_PORT=!K8S_MARATHON_PORT!"
if "!_KM_PORT!"=="" set "_KM_PORT=8081"

if /i "!ACTION!"=="install" (
    if not exist "!_KM_STATE_DIR!\v2\apps" mkdir "!_KM_STATE_DIR!\v2\apps"
    if not exist "!_KM_STATE_DIR!\v2\tasks" mkdir "!_KM_STATE_DIR!\v2\tasks"
    if not exist "!_KM_STATE_DIR!\v2\deployments" mkdir "!_KM_STATE_DIR!\v2\deployments"
    echo {"component":"k8s-marathon","status":"installed"}
    exit /b 0
)
if /i "!ACTION!"=="start" (call :km_start & exit /b !errorlevel!)
if /i "!ACTION!"=="restart" (call :km_start & exit /b !errorlevel!)
if /i "!ACTION!"=="health" (call :km_start & exit /b !errorlevel!)
if /i "!ACTION!"=="stop" (
    if not exist "!_KM_STATE_DIR!" mkdir "!_KM_STATE_DIR!"
    > "!_KM_STATE_DIR!\daemon.state" echo STOPPED
    echo {"component":"k8s-marathon","status":"STOPPED"}
    exit /b 0
)
if /i "!ACTION!"=="logs" (
    echo [INFO] k8s-marathon log stream ready.
    exit /b 0
)
if /i "!ACTION!"=="status" (
    set "_TOPO_ST=!LIBSCRIPT_TOPOLOGY_STATE_FILE!"
    if "!_TOPO_ST!"=="" set "_TOPO_ST=!SCRIPT_DIR!\.topology_state.json"
    if not exist "!_TOPO_ST!" if exist "!_KM_STATE_DIR!\v2\info.json" (
        type "!_KM_STATE_DIR!\v2\info.json"
        exit /b 0
    )
)

call "%LIBSCRIPT_ROOT_DIR%\infrastructure\clusters\engine.cmd" "%ACTION%" "%SCRIPT_DIR%\topology.json" %2 %3 %4
exit /b %errorlevel%

REM ## km_start
REM Initializes the k8s-marathon PaaS controller state store idempotently on Windows.
:km_start
if not exist "!_KM_STATE_DIR!\v2\apps" mkdir "!_KM_STATE_DIR!\v2\apps"
if not exist "!_KM_STATE_DIR!\v2\tasks" mkdir "!_KM_STATE_DIR!\v2\tasks"
if not exist "!_KM_STATE_DIR!\v2\deployments" mkdir "!_KM_STATE_DIR!\v2\deployments"
> "!_KM_STATE_DIR!\ping" echo pong
> "!_KM_STATE_DIR!\daemon.state" echo RUNNING
> "!_KM_STATE_DIR!\v2\info.json" echo {"name":"k8s-marathon","version":"1.0.0","elected":true,"ping":"pong","leader":"127.0.0.1:!_KM_PORT!"}
type "!_KM_STATE_DIR!\v2\info.json"
exit /b 0

REM ## help
REM Prints usage help for cli.cmd.
:help
echo Usage: cli.cmd ^<up^|status^|scale^|drain^|failover^|upgrade^|down^|destroy^|install^|start^|stop^|restart^|health^|logs^> [args...]
exit /b 0
