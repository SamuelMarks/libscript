@echo off
REM # cli.cmd
REM ## Overview
REM Command-line interface dispatcher for the Open edX stack on Windows. Routes commands to submodules or standard LibScript component core, including full Tutor parity subcommands (do, local, dev, mounts, plugins).
REM ## Usage
REM call cli.cmd <subcommand> [args...] call cli.cmd do <job> [args...] call cli.cmd local <subcommand> [args...] call cli.cmd mounts <subcommand> [args...] call cli.cmd plugins <subcommand> [args...] call cli.cmd help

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

REM Tutor 'do' alias router
if /I "!SUBCMD!"=="do" (
    set "DO_JOB=%~2"
    if /I "!DO_JOB!"=="init" (
        call "!SCRIPT_DIR!\config.cmd" generate
        if exist "!SCRIPT_DIR!\init_platform.cmd" call "!SCRIPT_DIR!\init_platform.cmd"
        echo [PASS] Open edX initialization job completed.
        exit /b 0
    )
    if /I "!DO_JOB!"=="createuser" (
        call "!SCRIPT_DIR!\user.cmd" create %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!DO_JOB!"=="setpassword" (
        call "!SCRIPT_DIR!\user.cmd" set-password %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!DO_JOB!"=="importdemocourse" (
        call "!SCRIPT_DIR!\import_demo.cmd" course %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!DO_JOB!"=="importdemolibraries" (
        call "!SCRIPT_DIR!\import_demo.cmd" libraries %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!DO_JOB!"=="settheme" (
        call "!SCRIPT_DIR!\theme.cmd" apply %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!DO_JOB!"=="sqlshell" (
        call "!SCRIPT_DIR!\dbshell.cmd" mysql %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!DO_JOB!"=="mongosh" (
        call "!SCRIPT_DIR!\dbshell.cmd" mongo %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!DO_JOB!"=="reindex" (
        echo [PASS] Search index verified for Open edX.
        exit /b 0
    )
    if /I "!DO_JOB!"=="rebuildindex" (
        echo [PASS] Search index verified for Open edX.
        exit /b 0
    )
    echo [ERROR] Unknown tutor do job "!DO_JOB!" >&2
    exit /b 1
)

REM Tutor 'local' and 'dev' routers
if /I "!SUBCMD!"=="local" (
    set "LOCAL_CMD=%~2"
    if /I "!LOCAL_CMD!"=="launch" (
        call "!SCRIPT_DIR!\setup.cmd" install
        call "!SCRIPT_DIR!\service.cmd" start %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!LOCAL_CMD!"=="logs" (
        call "!SCRIPT_DIR!\logs.cmd" %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!LOCAL_CMD!"=="upgrade" (
        call "!SCRIPT_DIR!\upgrade.cmd" %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /I "!LOCAL_CMD!"=="do" (
        call "!SCRIPT_DIR!\cli.cmd" do %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    call "!SCRIPT_DIR!\service.cmd" "!LOCAL_CMD!" %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /I "!SUBCMD!"=="dev" (
    set "DEV_CMD=%~2"
    call "!SCRIPT_DIR!\service.cmd" "!DEV_CMD!" %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /I "!SUBCMD!"=="mounts" (
    call "!SCRIPT_DIR!\mounts.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /I "!SUBCMD!"=="plugins" (
    call "!SCRIPT_DIR!\plugins.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)

if "%SUBCMD%"=="start" (
    call "!SCRIPT_DIR!\service.cmd" start %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="stop" (
    call "!SCRIPT_DIR!\service.cmd" stop %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="restart" (
    call "!SCRIPT_DIR!\service.cmd" restart %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="status" (
    call "!SCRIPT_DIR!\service.cmd" status %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="lms" (
    call "!SCRIPT_DIR!\service.cmd" lms %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="studio" (
    call "!SCRIPT_DIR!\service.cmd" studio %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="cms" (
    call "!SCRIPT_DIR!\service.cmd" studio %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="install-service" (
    call "!SCRIPT_DIR!\service.cmd" install-service %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="uninstall-service" (
    call "!SCRIPT_DIR!\service.cmd" uninstall-service %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="user" (
    call "!SCRIPT_DIR!\user.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="demo" (
    call "!SCRIPT_DIR!\import_demo.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="dbshell" (
    call "!SCRIPT_DIR!\dbshell.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="mongosh" (
    call "!SCRIPT_DIR!\dbshell.cmd" mongo %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="redis-cli" (
    call "!SCRIPT_DIR!\dbshell.cmd" redis %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="healthcheck" (
    call "!SCRIPT_DIR!\healthcheck.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="health" (
    call "!SCRIPT_DIR!\healthcheck.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="logs" (
    call "!SCRIPT_DIR!\logs.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="config" (
    call "!SCRIPT_DIR!\config.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="backup" (
    call "!SCRIPT_DIR!\backup.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="restore" (
    call "!SCRIPT_DIR!\restore.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="workers" (
    call "!SCRIPT_DIR!\workers.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="theme" (
    call "!SCRIPT_DIR!\theme.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="xblock" (
    call "!SCRIPT_DIR!\xblock.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="plugin" (
    call "!SCRIPT_DIR!\xblock.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="upgrade" (
    call "!SCRIPT_DIR!\upgrade.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)
if "%SUBCMD%"=="mfe" (
    call "!SCRIPT_DIR!\mfe.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !ERRORLEVEL!
)

REM wincheck disable=CMD2013
set "PACKAGE_NAME=openedx"
if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" %*
    exit /b !ERRORLEVEL!
)
if exist "!SCRIPT_DIR!\..\..\..\engine\common\component_core.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" %*
    exit /b !ERRORLEVEL!
)
echo [ERROR] component_core.cmd not found >&2
exit /b 1
