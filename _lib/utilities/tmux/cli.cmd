@echo off
REM # cli.cmd
REM ## Overview
REM Command-line interface entrypoint for the tmux component on Windows. It initializes the lifecycle and delegates execution to the shared batch components.
REM ## Usage
REM Execute this script directly to run the CLI functionality for the component.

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

REM wincheck disable=CMD2013
set "PACKAGE_NAME=tmux"

set "ACTION=%~1"
if "%ACTION%"=="install" (call :delegate %* & exit /b !errorlevel!)
if "%ACTION%"=="test" (call :delegate %* & exit /b !errorlevel!)
if "%ACTION%"=="uninstall" (call :delegate %* & exit /b !errorlevel!)
if "%ACTION%"=="remove" (call :delegate %* & exit /b !errorlevel!)
if "%ACTION%"=="info" (call :delegate %* & exit /b !errorlevel!)
if "%ACTION%"=="env" (call :delegate %* & exit /b !errorlevel!)

set "LOG_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\log.cmd"

if "%~1"=="--help" (
    echo Usage: %~nx0 ^<action^> [args...]
    echo See README.md for details.
    exit /b 0
)
if "%~1"=="-h" (
    echo Usage: %~nx0 ^<action^> [args...]
    echo See README.md for details.
    exit /b 0
)

set "TMUX_CMD="
where psmux >nul 2>nul
if "%errorlevel%" equ "0" (
    set "TMUX_CMD=psmux"
) else (
    where tmux >nul 2>nul
    if "!ERRORLEVEL!" equ "0" (
        set "TMUX_CMD=tmux"
    )
)

if "!TMUX_CMD!"=="" (
    call "!LOG_CMD!" :log_error "Neither psmux nor tmux found. Please ensure one is installed and in your PATH."
    exit /b 1
)

set "ACTION=%~1"

if "%ACTION%"=="new-session" (call :new_session %* & exit /b !errorlevel!)
if "%ACTION%"=="attach" (call :attach %* & exit /b !errorlevel!)
if "%ACTION%"=="kill" (call :kill %* & exit /b !errorlevel!)
if "%ACTION%"=="list" (call :list %* & exit /b !errorlevel!)

call "!LOG_CMD!" :log_error "Unknown action: %ACTION%. Supported: new-session, attach, kill, list."
exit /b 1

REM ## new_session
REM Creates a new detached tmux session with the specified name.
:new_session
set "SESSION_NAME=%~2"
if "%SESSION_NAME%"=="" set "SESSION_NAME=ml-session"
shift
shift
set "REST_ARGS="
call :loop "%~1" "%~2" "%~3" "%~4" "%~5" "%~6" "%~7" "%~8" "%~9"
call :run
exit /b !errorlevel!

REM ## loop
REM Parses command-line arguments and populates configuration variables.
:loop
if "%~1"=="" exit /b 0
set "REST_ARGS=!REST_ARGS! %~1"
shift
goto :loop

REM ## run
REM Executes a command inside the specified tmux session.
:run
!TMUX_CMD! has-session -t "%SESSION_NAME%" >nul 2>&1
if "%errorlevel%" equ "0" (
    call "!LOG_CMD!" :log_info "Session %SESSION_NAME% already exists. Attaching..."
    !TMUX_CMD! attach-session -t "%SESSION_NAME%"
) else (
    call "!LOG_CMD!" :log_info "Creating new detached session: %SESSION_NAME%"
    if "%REST_ARGS%"=="" (
        !TMUX_CMD! new-session -d -s "%SESSION_NAME%"
    ) else (
        !TMUX_CMD! new-session -d -s "%SESSION_NAME%" "%REST_ARGS:~1%"
    )
    call "!LOG_CMD!" :log_info "Started successfully."
)
exit /b 0

REM ## attach
REM Attaches the terminal to an existing tmux session.
:attach
set "SESSION_NAME=%~2"
if "%SESSION_NAME%"=="" set "SESSION_NAME=ml-session"
call "!LOG_CMD!" :log_info "Attaching to session: %SESSION_NAME%"
!TMUX_CMD! attach-session -t "%SESSION_NAME%"
exit /b 0

REM ## kill
REM Terminates the specified tmux session.
:kill
set "SESSION_NAME=%~2"
if "%SESSION_NAME%"=="" set "SESSION_NAME=ml-session"
call "!LOG_CMD!" :log_info "Killing session: %SESSION_NAME%"
!TMUX_CMD! kill-session -t "%SESSION_NAME%" >nul 2>&1
exit /b 0

REM ## list
REM Lists all active tmux sessions.
:list
!TMUX_CMD! list-sessions
exit /b 0

REM ## delegate
REM Delegates execution to the shared component_core router.
:delegate
call "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" %*
exit /b %errorlevel%
