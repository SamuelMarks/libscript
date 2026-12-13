@echo off
REM # cli.cmd
REM ## Overview
REM Tier 4 (T4) unified infrastructure & cluster substrate CLI router on Windows dispatching cloud IaaS provisioning,
REM cloud resource operators, image imports, Marketplace publishing, and cluster substrate choreography.
REM ## Usage
REM call infrastructure\cli.cmd <provision|deprovision|cluster|import-image|publish-marketplace|backup|restore> [args...]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="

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

set "SUBCMD=%~1"
if "!SUBCMD!"=="" (call :show_help & exit /b !errorlevel!)
if /i "!SUBCMD!"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "!SUBCMD!"=="-h" (call :show_help & exit /b !errorlevel!)

if /i "!SUBCMD!"=="provision" (call :do_provision %* & exit /b !errorlevel!)
if /i "!SUBCMD!"=="deprovision" (call :do_deprovision %* & exit /b !errorlevel!)
if /i "!SUBCMD!"=="backup" (call :do_backup %* & exit /b !errorlevel!)
if /i "!SUBCMD!"=="export-remote" (call :do_backup %* & exit /b !errorlevel!)
if /i "!SUBCMD!"=="restore" (call :do_restore %* & exit /b !errorlevel!)
if /i "!SUBCMD!"=="import-remote" (call :do_restore %* & exit /b !errorlevel!)
if /i "!SUBCMD!"=="import-image" (call :do_import_image %* & exit /b !errorlevel!)
if /i "!SUBCMD!"=="publish-marketplace" (call :do_publish_marketplace %* & exit /b !errorlevel!)
if /i "!SUBCMD!"=="cluster" (call :do_cluster %* & exit /b !errorlevel!)

if exist "!LIBSCRIPT_ROOT_DIR!\infrastructure\providers\!SUBCMD!\cli.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\providers\!SUBCMD!\cli.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if exist "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\!SUBCMD!\cli.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\!SUBCMD!\cli.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)

echo Error: Unknown infrastructure subcommand '!SUBCMD!'. >&2
exit /b 1

REM ## show_help
REM Displays usage instructions for the T4 infrastructure router.
:show_help
echo Usage: infrastructure\cli.cmd ^<provision^|deprovision^|cluster^|import-image^|publish-marketplace^|backup^|restore^> [args...]
exit /b 0

REM ## do_provision
REM Dispatches cloud node/fleet provisioning.
:do_provision
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\cli_actions\provision.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_deprovision
REM Dispatches cloud node/fleet teardown.
:do_deprovision
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\cli_actions\deprovision.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_backup
REM Dispatches remote backup export.
:do_backup
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\cli_actions\backup.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_restore
REM Dispatches remote backup import/restore.
:do_restore
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\cli_actions\restore.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_import_image
REM Dispatches cloud custom image import.
:do_import_image
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\image-import\cli.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_publish_marketplace
REM Dispatches cloud Marketplace offer publishing.
:do_publish_marketplace
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\marketplace\publish.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

REM ## do_cluster
REM Dispatches T4 cluster substrate choreography (plan, up, status, scale, drain, failover, fence, upgrade, destroy).
:do_cluster
set "_CL_VERB=%~2"
if "!_CL_VERB!"=="" set "_CL_VERB=status"
if /i "!_CL_VERB!"=="plan" (
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\clusters\engine.cmd" up %3 %4 %5 %6 %7 %8 "--dry-run"
    exit /b !errorlevel!
)
if /i "!_CL_VERB!"=="fence" (
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\clusters\engine.cmd" failover %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\infrastructure\clusters\engine.cmd" "!_CL_VERB!" %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!
