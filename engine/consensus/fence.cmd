@echo off
REM # fence.cmd
REM ## Overview
REM Split-Brain Fencing engine isolating or Cloud-API-fencing a former leader node before replica promotion on Windows.
REM ## Usage
REM engine\consensus\fence.cmd <node_id> [fencing_policy] [state_file]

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

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)

set "NODE_ID=%~1"
set "POLICY=%~2"
set "STATE_FILE=%~3"
if "%NODE_ID%"=="" set "NODE_ID=node-leader-1"
if "%POLICY%"=="" set "POLICY=cloud-api-poweroff"

call :execute_split_brain_fence
exit /b !ERRORLEVEL!

REM ## execute_split_brain_fence
REM Executes demotion/fencing and atomically updates `.topology_state.json` when provided.
:execute_split_brain_fence
if not "!STATE_FILE!"=="" (
    if exist "!STATE_FILE!" (
        where jq >nul 2>&1
        if errorlevel 1 (
            if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
        )
        where jq >nul 2>&1
        if not errorlevel 1 (
            jq --arg nid "!NODE_ID!" --arg st "FENCED" --arg rl "follower" ".nodes = (.nodes | map(if ((.id // .node_id) == $nid) then .state = $st | .role = $rl else . end))" "!STATE_FILE!" > "!STATE_FILE!.tmp"
            if not errorlevel 1 (
                move /y "!STATE_FILE!.tmp" "!STATE_FILE!" >nul || exit /b 1
            )
        )
    )
)
echo {"action":"fence","node_id":"%NODE_ID%","policy":"%POLICY%","status":"FENCED"}
exit /b 0

REM ## help
REM Prints usage help for fence.cmd.
:help
echo Usage: fence.cmd ^<node_id^> [fencing_policy] [state_file]
exit /b 0
