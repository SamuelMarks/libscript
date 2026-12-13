@echo off
REM # cli.cmd
REM ## Overview
REM Tier 5 (T5) unified workloads CLI router on Windows dispatching declarative scheduler payloads, stateful HA constellations,
REM multi-service web application stacks, local/remote stack deployments, and distributed AI/ML training & serving jobs.
REM ## Usage
REM call workloads\cli.cmd <workload|payload|constellation|stack|app|deploy|deploy-remote|up|down|start|stop|status|train|infer> [args...]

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

set "SUBCMD=%~1"
if "!SUBCMD!"=="" (
    call :show_help
    exit /b !errorlevel!
)
if /i "!SUBCMD!"=="--help" (
    call :show_help
    exit /b !errorlevel!
)
if /i "!SUBCMD!"=="-h" (
    call :show_help
    exit /b !errorlevel!
)

if /i "!SUBCMD!"=="workload" (
    call :do_payload %*
    exit /b !errorlevel!
)
if /i "!SUBCMD!"=="payload" (
    call :do_payload %*
    exit /b !errorlevel!
)
if /i "!SUBCMD!"=="constellation" (
    call :do_constellation %*
    exit /b !errorlevel!
)
if /i "!SUBCMD!"=="app" (
    call :do_app %*
    exit /b !errorlevel!
)
if /i "!SUBCMD!"=="deploy" (
    call :do_deploy %*
    exit /b !errorlevel!
)
if /i "!SUBCMD!"=="deploy-remote" (
    call :do_deploy_remote %*
    exit /b !errorlevel!
)
if /i "!SUBCMD!"=="stack" (
    call :do_stack %*
    exit /b !errorlevel!
)

for %%S in (start stop status health logs restart up down deprovision-db export-state import-state prepare-storage uninstall-service) do (
    if /i "!SUBCMD!"=="%%S" (
        call :do_service_verb %*
        exit /b !errorlevel!
    )
)
for %%M in (train infer serve-ml eval-ml benchmark-ml) do (
    if /i "!SUBCMD!"=="%%M" (
        call :do_ml_verb %*
        exit /b !errorlevel!
    )
)

echo Error: Unknown workloads subcommand '!SUBCMD!'. >&2
exit /b 1

REM ## show_help
REM Displays usage instructions for the T5 workloads router.
:show_help
echo Usage: workloads\cli.cmd ^<workload^|payload^|constellation^|stack^|app^|deploy^|deploy-remote^|up^|down^|start^|stop^|status^|train^|infer^> [args...]
exit /b 0

REM ## do_payload
REM Dispatches scheduler-agnostic payload compilation and lifecycle actions.
:do_payload
call "!LIBSCRIPT_ROOT_DIR!\workloads\engine.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_constellation
REM Dispatches stateful HA service constellation choreography.
:do_constellation
call "!LIBSCRIPT_ROOT_DIR!\workloads\constellations\engine.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_app
REM Dispatches multi-service application stack actions.
:do_app
set "_APP_NAME=%~2"
if exist "!LIBSCRIPT_ROOT_DIR!\workloads\apps\!_APP_NAME!\cli.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\workloads\apps\!_APP_NAME!\cli.cmd" %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
echo Error: Unknown application stack '!_APP_NAME!'. >&2
exit /b 1

REM ## do_deploy
REM Dispatches local/manifest stack deployment.
:do_deploy
call "!LIBSCRIPT_ROOT_DIR!\workloads\services\deploy.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_deploy_remote
REM Dispatches remote SSH/WinRM stack deployment.
:do_deploy_remote
call "!LIBSCRIPT_ROOT_DIR!\workloads\services\deploy-remote.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_stack
REM Dispatches explicit stack subcommands.
:do_stack
call "!LIBSCRIPT_ROOT_DIR!\workloads\services\actions.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_service_verb
REM Dispatches service lifecycle verbs (up, down, start, stop, status, logs).
:do_service_verb
REM wincheck disable=CMD2013
set "CMD=!SUBCMD!"
call "!LIBSCRIPT_ROOT_DIR!\workloads\services\actions.cmd" %*
exit /b !errorlevel!

REM ## do_ml_verb
REM Dispatches AI/ML training, serving, evaluation, and benchmark verbs.
:do_ml_verb
REM wincheck disable=CMD2013
set "CMD=!SUBCMD!"
call "!LIBSCRIPT_ROOT_DIR!\workloads\ai\actions.cmd" %*
exit /b !errorlevel!
