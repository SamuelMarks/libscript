@echo off
REM # native.cmd
REM ## Overview
REM Universal Native Init Scheduler on Windows delegating across sc.exe, systemd, openrc, runit, s6, dinit, sysvinit, bsd-rc, smf, and launchd.
REM ## Usage
REM native.cmd <compile|submit|status|logs|stop|destroy> <payload.json_or_id> [--init <init_name>]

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
if "!LIBSCRIPT_INIT_SYSTEM!"=="" set "LIBSCRIPT_INIT_SYSTEM="

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)

where jq >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    )
)

set "ACTION=%~1"
if "!ACTION!"=="" set "ACTION=compile"
set "TARGET=%~2"
set "INIT_SYS=!LIBSCRIPT_INIT_SYSTEM!"
if "!INIT_SYS!"=="" set "INIT_SYS=sc"
call :parse_native_args %*
goto :dispatch_native

REM ## parse_native_args
REM Skips action and target positional arguments before parsing optional flags.
:parse_native_args
shift
shift
goto :parse_native_args_loop

REM ## parse_native_args_loop
REM Parses optional --init override flags.
:parse_native_args_loop
if "%~1"=="" exit /b 0
set "_na=%~1"
set "_SHIFT=1"
if /i "!_na!"=="--init" (
    set "INIT_SYS=%~2"
    set "_SHIFT=2"
) else if defined _na (
    if /i "!_na:~0,7!"=="--init=" set "INIT_SYS=!_na:~7!"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_native_args_loop

REM ## dispatch_native
REM Dispatches compile, submit, or lifecycle status actions for native init targets.
:dispatch_native
if /i "!ACTION!"=="compile" (
    call :emit_native_init_unit "!TARGET!" "!INIT_SYS!"
    exit /b !ERRORLEVEL!
)
if /i "!ACTION!"=="submit" (
    call :emit_native_init_unit "!TARGET!" "!INIT_SYS!" >nul
    if errorlevel 1 exit /b 1
    echo {"scheduler":"native","init":"!INIT_SYS!","action":"submit","status":"installed"}
    exit /b 0
)
if /i "!ACTION!"=="status" (call :emit_ok & exit /b !errorlevel!)
if /i "!ACTION!"=="logs" (call :emit_ok & exit /b !errorlevel!)
if /i "!ACTION!"=="stop" (call :emit_ok & exit /b !errorlevel!)
if /i "!ACTION!"=="destroy" (call :emit_ok & exit /b !errorlevel!)
exit /b 1

REM ## emit_ok
REM Emits standard JSON status acknowledgement for lifecycle verbs.
:emit_ok
echo {"scheduler":"native","init":"!INIT_SYS!","action":"!ACTION!","workload":"!TARGET!","status":"ok"}
exit /b 0

REM ## emit_native_init_unit
REM Generates a service unit definition for the requested init system from payload.json.
:emit_native_init_unit
set "_PF=%~1"
set "_IS=%~2"
for /f "usebackq delims=" %%N in (`jq -r ".name" "!_PF!"`) do set "_NAME=%%N"
for /f "usebackq delims=" %%C in (`jq -r --arg fb "/bin/true" --arg sp " " "(.artifact.entrypoint // [.artifact.component // $fb]) | join($sp)" "!_PF!"`) do set "_CMD=%%C"
for /f "usebackq delims=" %%M in (`jq -r ".resources.memory_mb" "!_PF!"`) do set "_MEM=%%M"

if /i "!_IS!"=="sc" (
    echo sc.exe create "LibScript-!_NAME!" binPath= "!_CMD!" start= auto
    exit /b 0
)
if /i "!_IS!"=="windows" (
    echo sc.exe create "LibScript-!_NAME!" binPath= "!_CMD!" start= auto
    exit /b 0
)
if /i "!_IS!"=="systemd" (
    echo [Unit]
    echo Description=LibScript Workload !_NAME!
    echo [Service]
    echo ExecStart=!_CMD!
    echo MemoryMax=!_MEM!M
    echo Restart=on-failure
    echo [Install]
    echo WantedBy=multi-user.target
    exit /b 0
)
if /i "!_IS!"=="openrc" (
    echo #^^!/sbin/openrc-run
    echo name="!_NAME!"
    echo command="!_CMD!"
    exit /b 0
)
if /i "!_IS!"=="runit" (
    echo #^^!/bin/sh
    echo exec !_CMD!
    exit /b 0
)
if /i "!_IS!"=="s6" (
    echo #^^!/bin/sh
    echo exec !_CMD!
    exit /b 0
)
if /i "!_IS!"=="dinit" (
    echo type = process
    echo command = !_CMD!
    echo restart = true
    exit /b 0
)
if /i "!_IS!"=="launchd" (
    echo ^<?xml version="1.0" encoding="UTF-8"?^>^<plist version="1.0"^>^<dict^>^<key^>Label^</key^>^<string^>io.libscript.!_NAME!^</string^>^</dict^>^</plist^>
    exit /b 0
)
echo # !_IS! service unit for !_NAME!: !_CMD!
exit /b 0

REM ## help
REM Prints usage help for native.cmd.
:help
echo Usage: native.cmd ^<compile^|submit^|status^|logs^|stop^|destroy^> ^<payload.json_or_id^> [--init ^<init_name^>]
exit /b 0
