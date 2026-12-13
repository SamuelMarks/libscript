@echo off
REM # libscript.cmd
REM
REM ## Overview
REM Main entry point for the libscript framework.
REM
REM ## Usage
REM Execute this script to access global libscript functionality.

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
if "!LIBSCRIPT_VERSION!"=="" set "LIBSCRIPT_VERSION="
if "!LIBSCRIPT_INTERNAL_START!"=="" set "LIBSCRIPT_INTERNAL_START="

set "_REM_ARGS=%*"
call :opt_loop
goto :run_cmd

REM Global Option Parsing
REM ## opt_loop
REM Parses leading global CLI flags before dispatching the subcommand.
:opt_loop
set "_NCT_LINE=!_REM_ARGS!"
call :next_cli_token
set "arg=!_NCT_VAL!"
if "!arg!"=="" exit /b 0
set "_AFTER_OPT=!_NCT_REST!"
set "is_opt=0"
if /i "!arg!"=="--offline" (
    set "LIBSCRIPT_OFFLINE=1"
    set "is_opt=1"
)
if /i "!arg!"=="-o" (
    set "LIBSCRIPT_OFFLINE=1"
    set "is_opt=1"
)
if /i "!arg!"=="--force-offline" (
    set "LIBSCRIPT_FORCE_OFFLINE=1"
    set "LIBSCRIPT_OFFLINE=1"
    set "is_opt=1"
)
if /i "!arg!"=="--online" (
    set "LIBSCRIPT_OFFLINE=0"
    set "is_opt=1"
)
if /i "!arg:~0,12!"=="--cache-dir=" (
    set "LIBSCRIPT_CACHE_DIR=!arg:~12!"
    set "is_opt=1"
)
if /i "!arg!"=="--cache-dir" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    set "LIBSCRIPT_CACHE_DIR=!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,15!"=="--download-dir=" (
    set "DOWNLOAD_DIR=!arg:~15!"
    set "LIBSCRIPT_DOWNLOAD_DIR=!arg:~15!"
    set "is_opt=1"
)
if /i "!arg!"=="--download-dir" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    set "DOWNLOAD_DIR=!_NCT_VAL!"
    set "LIBSCRIPT_DOWNLOAD_DIR=!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,9!"=="--prefix=" (
    set "PREFIX=!arg:~9!"
    set "is_opt=1"
)
if /i "!arg!"=="--prefix" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    set "PREFIX=!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,13!"=="--log-format=" (
    set "LIBSCRIPT_LOG_FORMAT=!arg:~13!"
    set "is_opt=1"
)
if /i "!arg:~0,12!"=="--log-level=" (
    set "LIBSCRIPT_LOG_LEVEL=!arg:~12!"
    set "is_opt=1"
)
if /i "!arg:~0,11!"=="--log-file=" (
    set "LIBSCRIPT_LOG_FILE=!arg:~11!"
    set "is_opt=1"
)
if /i "!arg:~0,15!"=="--service-name=" (
    set "LIBSCRIPT_SERVICE_NAME=!arg:~15!"
    set "is_opt=1"
)
if /i "!arg!"=="--service-name" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    set "LIBSCRIPT_SERVICE_NAME=!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,9!"=="--listen=" (
    call :apply_listen_opt "!arg:~9!"
    set "is_opt=1"
)
if /i "!arg!"=="--listen" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    call :apply_listen_opt "!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,14!"=="--listen-port=" (
    set "LIBSCRIPT_LISTEN_PORT=!arg:~14!"
    set "is_opt=1"
)
if /i "!arg!"=="--listen-port" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    set "LIBSCRIPT_LISTEN_PORT=!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,17!"=="--listen-address=" (
    set "LIBSCRIPT_LISTEN_ADDRESS=!arg:~17!"
    set "is_opt=1"
)
if /i "!arg!"=="--listen-address" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    set "LIBSCRIPT_LISTEN_ADDRESS=!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,16!"=="--listen-socket=" (
    set "LIBSCRIPT_LISTEN_SOCKET=!arg:~16!"
    set "is_opt=1"
)
if /i "!arg!"=="--listen-socket" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    set "LIBSCRIPT_LISTEN_SOCKET=!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,10!"=="--secrets=" (
    set "LIBSCRIPT_SECRETS=!arg:~10!"
    set "is_opt=1"
)
if /i "!arg:~0,10!"=="--variant=" (
    set "LIBSCRIPT_CLI_VARIANT=!arg:~10!"
    set "LIBSCRIPT_VARIANT=!arg:~10!"
    set "is_opt=1"
)
if /i "!arg!"=="--variant" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    set "LIBSCRIPT_CLI_VARIANT=!_NCT_VAL!"
    set "LIBSCRIPT_VARIANT=!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg!"=="--prefer-distro" (
    set "LIBSCRIPT_CLI_VARIANT=distro"
    set "LIBSCRIPT_VARIANT=distro"
    set "is_opt=1"
)
if /i "!arg!"=="--choose-official" (
    set "LIBSCRIPT_CLI_VARIANT=distro"
    set "LIBSCRIPT_VARIANT=distro"
    set "is_opt=1"
)
if /i "!arg!"=="--prefer-libscript" (
    set "LIBSCRIPT_CLI_VARIANT=libscript"
    set "LIBSCRIPT_VARIANT=libscript"
    set "is_opt=1"
)
if /i "!arg:~0,20!"=="--distro-components=" (
    call :append_distro_components "!arg:~20!"
    set "is_opt=1"
)
if /i "!arg!"=="--distro-components" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    call :append_distro_components "!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,23!"=="--libscript-components=" (
    call :append_libscript_components "!arg:~23!"
    set "is_opt=1"
)
if /i "!arg!"=="--libscript-components" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    call :append_libscript_components "!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg:~0,17!"=="--version-policy=" (
    set "LIBSCRIPT_CLI_VERSION_POLICY=!arg:~17!"
    set "LIBSCRIPT_VERSION_POLICY=!arg:~17!"
    set "is_opt=1"
)
if /i "!arg!"=="--version-policy" (
    set "_NCT_LINE=!_AFTER_OPT!"
    call :next_cli_token
    set "LIBSCRIPT_CLI_VERSION_POLICY=!_NCT_VAL!"
    set "LIBSCRIPT_VERSION_POLICY=!_NCT_VAL!"
    set "_AFTER_OPT=!_NCT_REST!"
    set "is_opt=1"
)
if /i "!arg!"=="--strict-variant" (
    set "LIBSCRIPT_STRICT_VARIANT=1"
    set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error"
    set "LIBSCRIPT_VARIANT_FALLBACK=error"
    set "is_opt=1"
)
if /i "!arg!"=="--no-variant-fallback" (
    set "LIBSCRIPT_STRICT_VARIANT=1"
    set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error"
    set "LIBSCRIPT_VARIANT_FALLBACK=error"
    set "is_opt=1"
)

if "!is_opt!"=="0" exit /b 0
set "_REM_ARGS=!_AFTER_OPT!"
goto :opt_loop

REM ## run_cmd
REM Dispatches the requested CLI verb to the resolved component script.
:run_cmd
if "!LIBSCRIPT_OFFLINE!!LIBSCRIPT_FORCE_OFFLINE!!LIBSCRIPT_CACHE_DIR!!DOWNLOAD_DIR!!LIBSCRIPT_DOWNLOAD_DIR!!PREFIX!!LIBSCRIPT_LOG_FORMAT!!LIBSCRIPT_LOG_LEVEL!!LIBSCRIPT_LOG_FILE!!LIBSCRIPT_SERVICE_NAME!!LIBSCRIPT_LISTEN_PORT!!LIBSCRIPT_LISTEN_ADDRESS!!LIBSCRIPT_LISTEN_SOCKET!!LIBSCRIPT_SECRETS!!LIBSCRIPT_CLI_VARIANT!!LIBSCRIPT_VARIANT!!LIBSCRIPT_CLI_VERSION_POLICY!!LIBSCRIPT_VERSION_POLICY!!LIBSCRIPT_STRICT_VARIANT!!LIBSCRIPT_CLI_VARIANT_FALLBACK!!LIBSCRIPT_VARIANT_FALLBACK!"=="" rem exported to child scripts
set "_SHIFTED_ARGS=!_REM_ARGS!"
set "cmd=!arg!"
set "_REST_ARGS=!_AFTER_OPT!"
if "!cmd!"=="" (call :show_help & exit /b !errorlevel!)
if /i "!cmd!"=="help" (call :show_help & exit /b !errorlevel!)
if /i "!cmd!"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "!cmd!"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "!cmd!"=="/?" (call :show_help & exit /b !errorlevel!)
if /i "!cmd!"=="-?" (call :show_help & exit /b !errorlevel!)

if /i "!cmd!"=="--version" (
    if defined LIBSCRIPT_VERSION (
        echo.%LIBSCRIPT_VERSION%
    ) else (
        echo dev
    )
    exit /b 0
)
if /i "!cmd!"=="-v" (
    if defined LIBSCRIPT_VERSION (
        echo.%LIBSCRIPT_VERSION%
    ) else (
        echo dev
    )
    exit /b 0
)

set "_NCT_LINE=!_REST_ARGS!"
call :next_cli_token
set "_ARG2=!_NCT_VAL!"
set "_NCT_LINE=!_NCT_REST!"
call :next_cli_token
set "_ARG3=!_NCT_VAL!"

set "_SCAN_LINE=!_REST_ARGS!"
call :prescan_trailing

if defined STACK (
    set "STACK=!STACK::%THIS_FILE%:=:!"
    if "!STACK!"==":" set "STACK="
)
for %%Q in (ls-remote ls which env info search db-search list semver) do (
    if /i "!cmd!"=="%%Q" set "STACK="
)

REM Delegate commands to sub-scripts
if /i "!cmd!"=="list" ( call "!SCRIPT_DIR!\cli\commands\core\list.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="search" ( call "!SCRIPT_DIR!\cli\commands\core\search.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="process-downloads" ( call "!SCRIPT_DIR!\cli\commands\deps\process_downloads.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="provision" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="deprovision" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="cluster" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="import-image" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="publish-marketplace" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="infrastructure" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="rapid-experiment" ( call "!SCRIPT_DIR!\experiments\cli\rapid_experiment.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="backup" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="export-remote" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="restore" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="import-remote" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="netctl" (
    call "%LIBSCRIPT_ROOT_DIR%\_lib\networking\netctl\cli.cmd" !_REST_ARGS!
    exit /b !errorlevel!
)
if /i "!cmd!"=="deploy" ( call "!SCRIPT_DIR!\workloads\services\deploy.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="deploy-remote" ( call "!SCRIPT_DIR!\workloads\services\deploy-remote.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="synthesize" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="synthesize-image" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="package-as" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="build-image" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="build-installer" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="hydrate-cache" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="install-deps" ( call "!SCRIPT_DIR!\cli\commands\deps\install.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="depends" (
    if "!_REST_ARGS!"=="" (
        echo Error: at least one package_name is required for depends 1>&2
        exit /b 1
    )
    call "!SCRIPT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends !_REST_ARGS!
    exit /b !errorlevel!
)
if /i "!cmd!"=="db-search" ( call "!SCRIPT_DIR!\cli\commands\registry\search.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="update-db" ( call "!SCRIPT_DIR!\cli\commands\registry\update.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="semver" ( call "!SCRIPT_DIR!\cli\commands\core\semver.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="scaffold" ( call "!SCRIPT_DIR!\cli\commands\scaffold\scaffold.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="new-component" ( call "!SCRIPT_DIR!\cli\commands\scaffold\scaffold.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="config" ( call "!SCRIPT_DIR!\cli\commands\config\config.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="repogen" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="distro" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="workload" ( call "!SCRIPT_DIR!\workloads\engine.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="payload" ( call "!SCRIPT_DIR!\workloads\engine.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="constellation" ( call "!SCRIPT_DIR!\workloads\constellations\engine.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="stack" ( call "!SCRIPT_DIR!\workloads\cli.cmd" stack !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="app" ( call "!SCRIPT_DIR!\workloads\cli.cmd" app !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="trait" ( call "!SCRIPT_DIR!\traits\engine.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="experiment" ( call "!SCRIPT_DIR!\experiments\cli\cli.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="experiments" ( call "!SCRIPT_DIR!\experiments\cli\cli.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="resolve-env" ( call "!SCRIPT_DIR!\cli\commands\resolve_env.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="cloud" ( call "!SCRIPT_DIR!\infrastructure\resources\core\cli.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="train" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="infer" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="serve-ml" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="eval-ml" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="benchmark-ml" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" !_SHIFTED_ARGS! & exit /b !errorlevel! )
if /i "!cmd!"=="env" (
    set "_IS_MANIFEST_ENV=0"
    if "!_ARG2!"=="" set "_IS_MANIFEST_ENV=1"
    if /i "!_ARG2!"=="--manifest" set "_IS_MANIFEST_ENV=1"
    if /i "!_ARG2:~0,11!"=="--manifest=" set "_IS_MANIFEST_ENV=1"
    if /i "!_ARG2:~0,9!"=="--format=" set "_IS_MANIFEST_ENV=1"
    if /i "!_ARG2!"=="--format" set "_IS_MANIFEST_ENV=1"
    if not "!_ARG2!"=="" if exist "!_ARG2!" if not exist "!_ARG2!\*" set "_IS_MANIFEST_ENV=1"
    if "!_IS_MANIFEST_ENV!"=="1" (
        call :run_manifest_env
        exit /b !errorlevel!
    )
)

set "is_docker_cmd=0"
if /i "!cmd!"=="start" set "is_docker_cmd=1"
if /i "!cmd!"=="stop" set "is_docker_cmd=1"
if /i "!cmd!"=="status" set "is_docker_cmd=1"
if /i "!cmd!"=="logs" set "is_docker_cmd=1"
if /i "!cmd!"=="health" set "is_docker_cmd=1"
if /i "!cmd!"=="restart" set "is_docker_cmd=1"
if /i "!cmd!"=="up" set "is_docker_cmd=1"
if /i "!cmd!"=="down" set "is_docker_cmd=1"
if /i "!cmd!"=="deprovision-db" set "is_docker_cmd=1"
if /i "!cmd!"=="export-state" set "is_docker_cmd=1"
if /i "!cmd!"=="import-state" set "is_docker_cmd=1"
if /i "!cmd!"=="prepare-storage" set "is_docker_cmd=1"
if /i "!cmd!"=="uninstall-service" (
    if "!_ARG2!"=="" set "is_docker_cmd=1"
    if /i "!_ARG2!"=="libscript.json" set "is_docker_cmd=1"
    if defined _ARG2 (
        if "!_ARG2:~0,2!"=="--" set "is_docker_cmd=1"
        if /i "!_ARG2:~-5!"==".json" set "is_docker_cmd=1"
    )
)

if "!is_docker_cmd!"=="1" (
    if not "%LIBSCRIPT_INTERNAL_START%"=="1" (
        call "!SCRIPT_DIR!\workloads\services\actions.cmd" !_SHIFTED_ARGS!
        exit /b !errorlevel!
    )
)

set "is_action=0"
set "req_version=0"
set "REQ_VERSION=0"
if /i "!cmd!"=="use" ( set "is_action=1" & set "req_version=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="install" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="download" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="install-service" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="uninstall-service" ( set "is_action=1" & set "REQ_VERSION=1" )

if /i "!cmd!"=="remove" set "is_action=1"
if /i "!cmd!"=="uninstall" set "is_action=1"
if /i "!cmd!"=="status" set "is_action=1"
if /i "!cmd!"=="health" set "is_action=1"
if /i "!cmd!"=="start" set "is_action=1"
if /i "!cmd!"=="stop" set "is_action=1"
if /i "!cmd!"=="restart" set "is_action=1"
if /i "!cmd!"=="logs" set "is_action=1"
if /i "!cmd!"=="up" set "is_action=1"
if /i "!cmd!"=="down" set "is_action=1"
if /i "!cmd!"=="test" set "is_action=1"
if /i "!cmd!"=="run" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="which" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="exec" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="env" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="serve" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="route" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="info" ( set "is_action=1" & set "REQ_VERSION=1" )
if /i "!cmd!"=="ls" set "is_action=1"
if /i "!cmd!"=="ls-remote" set "is_action=1"
if /i "!cmd!"=="target-add" set "is_action=1"
if /i "!cmd!"=="target-rm" set "is_action=1"
if /i "!cmd!"=="target-ls" set "is_action=1"
if /i "!cmd!"=="component-add" set "is_action=1"
if /i "!cmd!"=="component-ls" set "is_action=1"
if /i "!cmd!"=="list-managed" ( set "action_pkg=cloud" & call :match_component & exit /b !errorlevel! )
if /i "!cmd!"=="backup" ( set "action_pkg=cloud" & call :match_component & exit /b !errorlevel! )
if /i "!cmd!"=="restore" ( set "action_pkg=cloud" & call :match_component & exit /b !errorlevel! )
if /i "!cmd!"=="diff" ( set "action_pkg=cloud" & call :match_component & exit /b !errorlevel! )


if "%is_action%"=="1" (
    if "!_ARG2!"=="" (
        echo Error: package_name is required for !cmd! 1>&2
        exit /b 1
    )
    if "!req_version!"=="1" (
        if "!_ARG3!"=="" (
            echo Error: version is required for !cmd! 1>&2
            exit /b 1
        )
    )
    set "action_pkg=!_ARG2!"
) else (
    set "action_pkg=!cmd!"
)
goto :match_component

REM ## run_manifest_env
REM Resolves manifest path and format flags for `libscript.cmd env [--manifest] [<stack.json>]` and delegates to env_printer.cmd.
:run_manifest_env
set "_ENV_MANIFEST=libscript.json"
set "_ENV_FMT=cmd"
set "_ENV_REM=!_REST_ARGS!"
call :manifest_env_loop
goto :manifest_env_exec

REM ## manifest_env_loop
REM Parses arguments passed after `env` when operating in manifest mode.
:manifest_env_loop
set "_NCT_LINE=!_ENV_REM!"
call :next_cli_token
if "!_NCT_VAL!"=="" exit /b 0
set "_EV_TOK=!_NCT_VAL!"
set "_ENV_REM=!_NCT_REST!"
set "_EV_HANDLED=0"
if /i "!_EV_TOK!"=="--manifest" (
    set "_EV_HANDLED=1"
    set "_NCT_LINE=!_ENV_REM!"
    call :next_cli_token
    if not "!_NCT_VAL!"=="" if not "!_NCT_VAL:~0,2!"=="--" (
        set "_ENV_MANIFEST=!_NCT_VAL!"
        set "_ENV_REM=!_NCT_REST!"
    )
) else if /i "!_EV_TOK:~0,11!"=="--manifest=" (
    set "_EV_HANDLED=1"
    set "_ENV_MANIFEST=!_EV_TOK:~11!"
) else if /i "!_EV_TOK:~0,9!"=="--format=" (
    set "_EV_HANDLED=1"
    set "_ENV_FMT=!_EV_TOK:~9!"
) else if /i "!_EV_TOK!"=="--format" (
    set "_EV_HANDLED=1"
    set "_NCT_LINE=!_ENV_REM!"
    call :next_cli_token
    if not "!_NCT_VAL!"=="" (
        set "_ENV_FMT=!_NCT_VAL!"
        set "_ENV_REM=!_NCT_REST!"
    )
) else if /i "!_EV_TOK:~0,16!"=="--output-format=" (
    set "_EV_HANDLED=1"
    set "_ENV_FMT=!_EV_TOK:~16!"
) else if /i "!_EV_TOK!"=="--output-format" (
    set "_EV_HANDLED=1"
    set "_NCT_LINE=!_ENV_REM!"
    call :next_cli_token
    if not "!_NCT_VAL!"=="" (
        set "_ENV_FMT=!_NCT_VAL!"
        set "_ENV_REM=!_NCT_REST!"
    )
)
if "!_EV_HANDLED!"=="0" (
    for %%F in (sh bash zsh fish cmd powershell ps1 docker dockerfile docker_compose dotenv envfile systemd json) do (
        if /i "!_EV_TOK!"=="%%F" (
            set "_EV_HANDLED=1"
            set "_ENV_FMT=!_EV_TOK!"
        )
    )
)
if "!_EV_HANDLED!"=="0" (
    if exist "!_EV_TOK!" if not exist "!_EV_TOK!\*" set "_ENV_MANIFEST=!_EV_TOK!"
)
goto :manifest_env_loop

REM ## manifest_env_exec
REM Invokes env_printer.cmd in --manifest mode with the parsed manifest file and format.
:manifest_env_exec
call "!SCRIPT_DIR!\engine\common\env_printer.cmd" --manifest "!_ENV_MANIFEST!" "!_ENV_FMT!"
exit /b !errorlevel!

REM ## append_distro_components
REM Appends comma-separated component names to LIBSCRIPT_DISTRO_COMPONENTS.
:append_distro_components
if "%~1"=="" exit /b 0
if defined LIBSCRIPT_DISTRO_COMPONENTS (
    if not "!LIBSCRIPT_DISTRO_COMPONENTS!"=="" (
        set "LIBSCRIPT_DISTRO_COMPONENTS=!LIBSCRIPT_DISTRO_COMPONENTS!,%~1"
        exit /b 0
    )
)
set "LIBSCRIPT_DISTRO_COMPONENTS=%~1"
exit /b 0

REM ## append_libscript_components
REM Appends comma-separated component names to LIBSCRIPT_LIBSCRIPT_COMPONENTS.
:append_libscript_components
if "%~1"=="" exit /b 0
if defined LIBSCRIPT_LIBSCRIPT_COMPONENTS (
    if not "!LIBSCRIPT_LIBSCRIPT_COMPONENTS!"=="" (
        set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!LIBSCRIPT_LIBSCRIPT_COMPONENTS!,%~1"
        exit /b 0
    )
)
set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%~1"
exit /b 0

REM ## apply_listen_opt
REM Parses a --listen value (unix:socket, addr:port, or port) into LIBSCRIPT_LISTEN_* variables.
:apply_listen_opt
set "_ALO_STR=%~1"
if "!_ALO_STR!"=="" exit /b 0
if /i "!_ALO_STR:~0,5!"=="unix:" (
    set "LIBSCRIPT_LISTEN_SOCKET=!_ALO_STR:~5!"
    exit /b 0
)
if not "!_ALO_STR::=!"=="!_ALO_STR!" (
    for /f "tokens=1* delims=:" %%A in ("!_ALO_STR!") do (
        set "LIBSCRIPT_LISTEN_ADDRESS=%%A"
        set "_ALO_TAIL=%%B"
    )
    call :alo_last_colon
    set "LIBSCRIPT_LISTEN_PORT=!_ALO_TAIL!"
    exit /b 0
)
set "LIBSCRIPT_LISTEN_PORT=!_ALO_STR!"
exit /b 0

REM ## alo_last_colon
REM Extracts the trailing port segment after the final colon in _ALO_TAIL.
:alo_last_colon
if not defined _ALO_TAIL exit /b 0
if "!_ALO_TAIL::=!"=="!_ALO_TAIL!" exit /b 0
for /f "tokens=1* delims=:" %%A in ("!_ALO_TAIL!") do set "_ALO_TAIL=%%B"
goto :alo_last_colon

REM ## prescan_trailing
REM Pre-scans trailing arguments after the command verb for global offline and variant flags.
:prescan_trailing
set "_NCT_LINE=!_SCAN_LINE!"
call :next_cli_token
if "!_NCT_VAL!"=="" exit /b 0
set "_PS_ARG=!_NCT_VAL!"
set "_SCAN_LINE=!_NCT_REST!"
if /i "!_PS_ARG!"=="--offline" set "LIBSCRIPT_OFFLINE=1"
if /i "!_PS_ARG!"=="-o" set "LIBSCRIPT_OFFLINE=1"
if /i "!_PS_ARG!"=="--force-offline" (
    set "LIBSCRIPT_FORCE_OFFLINE=1"
    set "LIBSCRIPT_OFFLINE=1"
)
if /i "!_PS_ARG!"=="--online" set "LIBSCRIPT_OFFLINE=0"
if /i "!_PS_ARG!"=="--prefer-distro" (
    set "LIBSCRIPT_CLI_VARIANT=distro"
    set "LIBSCRIPT_VARIANT=distro"
)
if /i "!_PS_ARG!"=="--choose-official" (
    set "LIBSCRIPT_CLI_VARIANT=distro"
    set "LIBSCRIPT_VARIANT=distro"
)
if /i "!_PS_ARG!"=="--prefer-libscript" (
    set "LIBSCRIPT_CLI_VARIANT=libscript"
    set "LIBSCRIPT_VARIANT=libscript"
)
if /i "!_PS_ARG!"=="--strict-variant" (
    set "LIBSCRIPT_STRICT_VARIANT=1"
    set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error"
    set "LIBSCRIPT_VARIANT_FALLBACK=error"
)
if /i "!_PS_ARG!"=="--no-variant-fallback" (
    set "LIBSCRIPT_STRICT_VARIANT=1"
    set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error"
    set "LIBSCRIPT_VARIANT_FALLBACK=error"
)
if /i "!_PS_ARG:~0,20!"=="--distro-components=" call :append_distro_components "!_PS_ARG:~20!"
if /i "!_PS_ARG:~0,23!"=="--libscript-components=" call :append_libscript_components "!_PS_ARG:~23!"
if /i "!_PS_ARG:~0,17!"=="--version-policy=" (
    set "LIBSCRIPT_CLI_VERSION_POLICY=!_PS_ARG:~17!"
    set "LIBSCRIPT_VERSION_POLICY=!_PS_ARG:~17!"
)
if /i "!_PS_ARG:~0,10!"=="--variant=" (
    set "_PS_V=!_PS_ARG:~10!"
    if /i not "!_PS_V!"=="online" if /i not "!_PS_V!"=="offline" (
        set "LIBSCRIPT_CLI_VARIANT=!_PS_V!"
        set "LIBSCRIPT_VARIANT=!_PS_V!"
    )
)
goto :prescan_trailing

REM ## next_cli_token
REM Extracts the next whitespace-delimited CLI token (respecting double quotes) from _NCT_LINE into _NCT_RAW and _NCT_VAL, updating _NCT_REST.
:next_cli_token
set "_NCT_RAW="
set "_NCT_VAL="
set "_NCT_REST=!_NCT_LINE!"
set _NCT_PAIR=""
set "_NCT_DQ=!_NCT_PAIR:~0,1!"
call :nct_trim_ws
if "!_NCT_REST!"=="" exit /b 0
set "_NCT_NOQ=!_NCT_REST!"
for /f "delims=" %%Q in ("!_NCT_DQ!") do set "_NCT_NOQ=!_NCT_REST:%%Q=!"
if "!_NCT_NOQ!"=="!_NCT_REST!" (
    set "_NCT_AFTER="
    for /f "tokens=1*" %%I in ("!_NCT_REST!") do (
        set "_NCT_RAW=%%I"
        set "_NCT_VAL=%%I"
        set "_NCT_AFTER=%%J"
    )
    set "_NCT_REST=!_NCT_AFTER!"
    exit /b 0
)
set "_NCT_IN_Q=0"
call :nct_scan
set "_NCT_VAL=!_NCT_RAW!"
if defined _NCT_RAW for /f "delims=" %%Q in ("!_NCT_DQ!") do set "_NCT_VAL=!_NCT_RAW:%%Q=!"
call :nct_trim_ws
exit /b 0

REM ## nct_trim_ws
REM Strips leading spaces and tabs from _NCT_REST.
:nct_trim_ws
if "!_NCT_REST!"=="" exit /b 0
set "_NCT_WS=0"
if "!_NCT_REST:~0,1!"==" " set "_NCT_WS=1"
if "!_NCT_REST:~0,1!"=="	" set "_NCT_WS=1"
if "!_NCT_WS!"=="0" exit /b 0
set "_NCT_REST=!_NCT_REST:~1!"
goto :nct_trim_ws

REM ## nct_scan
REM Scans _NCT_REST character-by-character when double quotes are present until unquoted whitespace is reached.
:nct_scan
if "!_NCT_REST!"=="" exit /b 0
set "_NCT_CH=!_NCT_REST:~0,1!"
set "_NCT_CH_NOQ=!_NCT_CH!"
for /f "delims=" %%Q in ("!_NCT_DQ!") do set "_NCT_CH_NOQ=!_NCT_CH:%%Q=!"
if "!_NCT_CH_NOQ!"=="" (
    set "_NCT_RAW=!_NCT_RAW!!_NCT_CH!"
    set "_NCT_REST=!_NCT_REST:~1!"
    if "!_NCT_IN_Q!"=="0" (
        set "_NCT_IN_Q=1"
    ) else (
        set "_NCT_IN_Q=0"
    )
) else (
    if "!_NCT_IN_Q!"=="0" (
        if "!_NCT_CH!"==" " exit /b 0
        if "!_NCT_CH!"=="	" exit /b 0
    )
    set "_NCT_RAW=!_NCT_RAW!!_NCT_CH!"
    set "_NCT_REST=!_NCT_REST:~1!"
)
goto :nct_scan

REM ## cname_matches
REM Checks whether component name %~1 contains substring %~2 case-insensitively without delayed vars in a pipe.
:cname_matches
echo "%~1" | findstr /i /c:"%~2" >nul 2>&1
exit /b %errorlevel%

REM ## match_component
REM Resolves a short component name to its relative category/component path under _lib/.
:match_component
set "target="
set "action_pkg_norm="
if defined action_pkg set "action_pkg_norm=!action_pkg:\=/!"
set "action_pkg="
if defined action_pkg_norm set "action_pkg=!action_pkg_norm:/=\!"
if /i "!action_pkg!"=="cloud" (
    set "target=!SCRIPT_DIR!\infrastructure\resources\core"
) else if exist "!SCRIPT_DIR!\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\!action_pkg!"
) else if exist "!SCRIPT_DIR!\_lib\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\_lib\!action_pkg!"
) else if exist "!SCRIPT_DIR!\workloads\apps\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\workloads\apps\!action_pkg!"
) else if exist "!SCRIPT_DIR!\infrastructure\providers\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\infrastructure\providers\!action_pkg!"
) else if exist "!SCRIPT_DIR!\engine\common\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\engine\common\!action_pkg!"
)

REM Direct category search: _lib\<cat>\<pkg>\cli.cmd
if "!target!"=="" (
    for /d %%C in ("!SCRIPT_DIR!\_lib\*") do (
        if "!target!"=="" if exist "%%C\!action_pkg!\cli.cmd" (
            set "target=%%C\!action_pkg!"
        )
    )
)
if not "!target!"=="" (call :run_target & exit /b !errorlevel!)

set "match_count=0"
set "last_match="

for /d %%C in ("!SCRIPT_DIR!\_lib\*") do (
    for /d %%D in ("%%C\*") do (
        if "!target!"=="" if exist "%%D\cli.cmd" (
            set "cname=%%~nxD"
            if "!cname!"=="!action_pkg!" (
                set "target=%%D"
            ) else (
                call :cname_matches "!cname!" "!action_pkg!"
                if not errorlevel 1 (
                    set /a match_count+=1
                    set "last_match=%%D"
                )
            )
        )
    )
)
if not "!target!"=="" (call :run_target & exit /b !errorlevel!)

if "!match_count!" equ "1" set "target=!last_match!"
if not "!target!"=="" (call :run_target & exit /b !errorlevel!)

if "!match_count!" equ "0" (
    echo Error: Unknown component '!action_pkg!'. >&2
    exit /b 1
)

echo Error: Component '!action_pkg!' is ambiguous. Matches: >&2
for /d %%C in ("!SCRIPT_DIR!\_lib\*") do (
    for /d %%D in ("%%C\*") do (
        if exist "%%D\cli.cmd" (
            set "cname=%%~nxD"
            call :cname_matches "!cname!" "!action_pkg!"
            if not errorlevel 1 (
                echo   %%~nxC\!cname! >&2
            )
        )
    )
)
exit /b 1

REM ## run_target
REM Executes the lifecycle action on the matched component directory.
:run_target
if /i "!cmd!"=="use" if exist "!target!\manifest.json" (
    findstr /r /c:".tier.[ ]*:[ ]*.T2." "!target!\manifest.json" >nul 2>&1
    if not errorlevel 1 (
        echo Error: Cannot 'use' T2 system/sysroot recipe '!action_pkg!' in unprivileged userland; install into LIBSCRIPT_TARGET_SYSROOT instead. >&2
        exit /b 2
    )
)
if exist "!target!\cli.cmd" (
    if "%is_action%"=="0" (
        if not "%action_pkg%"=="cloud" (
            call "!target!\cli.cmd" !_REST_ARGS!
            exit /b !errorlevel!
        )
    )
    call "!target!\cli.cmd" !_SHIFTED_ARGS!
    exit /b !errorlevel!
) else (
    echo Error: Local CLI not found in "!target!" >&2
    exit /b 1
)
REM wincheck disable=CMD3005

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo LibScript Global CLI
echo ====================
echo.
echo Usage: %~nx0 [COMMAND] [PACKAGE_NAME] [VERSION]
echo.
echo Commands:
echo   list                                      List all available components
echo   search ^<query^>                            Search available components by name or description
echo   process-downloads [file]                  Process an aria2-formatted download list
echo   depends ^<package_name...^>                 Resolve and install component or OS dependencies
echo   install-deps [file]                       Install all dependencies defined in a JSON file (default: libscript.json)
echo   package-as ^<format^> [args...]             Package stack ^(msi, deb, rpm, apk, pkg, dmg, docker [--monolithic^|--compose], docker_compose^)
echo   scaffold [options]                        Generate a new component-package-manager interactively or from JSON
echo   install ^<package_name^> ^<version^>
echo   use ^<package_name^> ^<version^>
echo   download ^<package_name^> ^<version^>
echo   provision ^<provider^> ...                  Provision a cloud environment
echo   deprovision ^<provider^> ...                Deprovision a cloud environment
echo   deploy [repo_or_path] ...                 Git-driven application and cloud deployment workflow
echo   deploy-remote ^<user@host^>                 Idempotently deploy multiple apps to a remote host
echo   benchmark-ml [options...]                 Run TFRC zero-cost or local multi-backend ML benchmarks
echo   remove ^<package_name^> [version]
echo   uninstall ^<package_name^> [version]
echo   install-service ^<package_name^> ^<version^>
echo   run ^<package_name^> [version] [args...]
echo   which ^<package_name^> [version]
echo   exec ^<package_name^> [version] ^<cmd^> [args...]
echo   env [^<package_name^> [version] ^| --manifest [file] ^| ^<stack.json^>]
echo   info ^<package_name^> [version]
echo   ls ^<package_name^>
echo   ls-remote ^<package_name^> [version]
echo   uninstall-service ^<package_name^> ^<version^>
echo   status ^<package_name^> [version]
echo   test ^<package_name^> [version]
echo.
echo Options:
echo   --help, -h, /?, -?          Show this help text
echo   --version, -v               Show version
echo   --offline, -o               Enable offline execution mode (prohibits remote network requests)
echo   --force-offline             Strictly abort execution if network calls are attempted
echo   --online                    Explicitly enable online execution mode
echo   --cache-dir=^<dir^>           Set local artifact cache directory (LIBSCRIPT_CACHE_DIR)
echo   --download-dir=^<dir^>        Set temporary download staging directory (DOWNLOAD_DIR)
echo   --prefix=^<dir^>              Set local installation prefix
echo   --log-format=^<text^|json^>      Set log output format
echo   --log-level=^<0-4^>             Set minimum log level (0=DEBUG, 1=INFO, etc)
echo   --log-file=^<path^>             Set a file to mirror all logs to
echo   --service-name=^<name^>       Set a custom service/daemon name
echo   --secrets=^<dir^|url^>         Save generated secrets to a directory or OpenBao/Vault URL
echo   --listen=^<str^>              Global listen ^(port, addr:port, unix:socket^)
echo   --listen-port=^<port^>        Global port to listen on
echo   --listen-address=^<addr^>     Global address to listen on
echo   --listen-socket=^<socket^>    Global unix socket to listen on
echo   --variant=^<mode^>            Global variant policy ^(libscript, distro, distro-backing, distro-runtimes, vendor-repo, from-source^)
echo   --prefer-distro             Shorthand for --variant=distro ^(alias: --choose-official^)
echo   --prefer-libscript          Shorthand for --variant=libscript
echo   --distro-components=^<csv^>   Comma-separated components forced to use distro variant
echo   --libscript-components=^<csv^> Comma-separated components forced to use libscript variant
echo   --version-policy=^<pol^>      Distro version satisfaction policy ^(exact, major, distro-default^)
echo   --strict-variant            Abort with exit 65 instead of falling back to libscript ^(alias: --no-variant-fallback^)
echo.
exit /b 0
