@echo off
:: # libscript.cmd
::
:: ## Overview
:: Main entry point for the libscript framework.
:: 
:: ## Usage
:: Execute this script to access global libscript functionality.

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found

:: Source logging (must be after SCRIPT_DIR)
set "LOG_CMD=!SCRIPT_DIR!\engine\common\log.cmd"
goto :opt_loop

:: Global Option Parsing
:: ## opt_loop
:: Parses leading global CLI flags before dispatching the subcommand.
:opt_loop
set "arg=%~1"
if "!arg!"=="" goto :run_cmd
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
if "!arg:~0,12!"=="--cache-dir=" (
    set "LIBSCRIPT_CACHE_DIR=!arg:~12!"
    set "is_opt=1"
)
if /i "!arg!"=="--cache-dir" (
    set "LIBSCRIPT_CACHE_DIR=%~2"
    shift
    set "is_opt=1"
)
if "!arg:~0,15!"=="--download-dir=" (
    set "DOWNLOAD_DIR=!arg:~15!"
    set "LIBSCRIPT_DOWNLOAD_DIR=!arg:~15!"
    set "is_opt=1"
)
if /i "!arg!"=="--download-dir" (
    set "DOWNLOAD_DIR=%~2"
    set "LIBSCRIPT_DOWNLOAD_DIR=%~2"
    shift
    set "is_opt=1"
)
if "!arg:~0,9!"=="--prefix=" (
    set "PREFIX=!arg:~9!"
    set "is_opt=1"
)
if "!arg:~0,13!"=="--log-format=" (
    set "LIBSCRIPT_LOG_FORMAT=!arg:~13!"
    set "is_opt=1"
)
if "!arg:~0,12!"=="--log-level=" (
    set "LIBSCRIPT_LOG_LEVEL=!arg:~12!"
    set "is_opt=1"
)
if "!arg:~0,11!"=="--log-file=" (
    set "LIBSCRIPT_LOG_FILE=!arg:~11!"
    set "is_opt=1"
)
if "!arg:~0,10!"=="--secrets=" (
    set "LIBSCRIPT_SECRETS=!arg:~10!"
    set "is_opt=1"
)
if "!arg:~0,10!"=="--variant=" (
    set "LIBSCRIPT_CLI_VARIANT=!arg:~10!"
    set "LIBSCRIPT_VARIANT=!arg:~10!"
    set "is_opt=1"
)
if /i "!arg!"=="--variant" (
    set "LIBSCRIPT_CLI_VARIANT=%~2"
    set "LIBSCRIPT_VARIANT=%~2"
    shift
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
if "!arg:~0,20!"=="--distro-components=" (
    set "LIBSCRIPT_DISTRO_COMPONENTS=!arg:~20!"
    set "is_opt=1"
)
if /i "!arg!"=="--distro-components" (
    set "LIBSCRIPT_DISTRO_COMPONENTS=%~2"
    shift
    set "is_opt=1"
)
if "!arg:~0,23!"=="--libscript-components=" (
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!arg:~23!"
    set "is_opt=1"
)
if /i "!arg!"=="--libscript-components" (
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%~2"
    shift
    set "is_opt=1"
)
if "!arg:~0,17!"=="--version-policy=" (
    set "LIBSCRIPT_CLI_VERSION_POLICY=!arg:~17!"
    set "LIBSCRIPT_VERSION_POLICY=!arg:~17!"
    set "is_opt=1"
)
if /i "!arg!"=="--version-policy" (
    set "LIBSCRIPT_CLI_VERSION_POLICY=%~2"
    set "LIBSCRIPT_VERSION_POLICY=%~2"
    shift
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

if "!is_opt!"=="1" (
    shift
    goto :opt_loop
)
:: wincheck disable=CMD3005

:: ## run_cmd
:: Dispatches the requested CLI verb to the resolved component script.
:run_cmd
set "cmd=%~1"
if "%cmd%"=="" goto show_help
if /i "%cmd%"=="help" goto show_help
if /i "%cmd%"=="--help" goto show_help
if /i "%cmd%"=="-h" goto show_help
if /i "%cmd%"=="/?" goto show_help
if /i "%cmd%"=="-?" goto show_help

if /i "%cmd%"=="--version" (
    if defined LIBSCRIPT_VERSION (
        echo.%LIBSCRIPT_VERSION%
    ) else (
        echo dev
    )
    exit /b 0
)
if /i "%cmd%"=="-v" (
    if defined LIBSCRIPT_VERSION (
        echo.%LIBSCRIPT_VERSION%
    ) else (
        echo dev
    )
    exit /b 0
)

if defined STACK (
    set "STACK=!STACK::%THIS_FILE%:=:!"
    if "!STACK!"==":" set "STACK="
)
for %%Q in (ls-remote ls which env info search db-search list semver) do (
    if /i "%cmd%"=="%%Q" set "STACK="
)

set "_REST_ARGS="
for /f "tokens=1* delims= " %%I in ("%*") do set "_REST_ARGS=%%J"

:: Delegate commands to sub-scripts
if /i "%cmd%"=="list" ( call "!SCRIPT_DIR!\cli\commands\core\list.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="search" ( call "!SCRIPT_DIR!\cli\commands\core\search.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="provision" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="deprovision" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="cluster" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="import-image" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="publish-marketplace" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="infrastructure" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="rapid-experiment" ( call "!SCRIPT_DIR!\experiments\cli\rapid_experiment.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="backup" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="export-remote" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="restore" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="import-remote" ( call "!SCRIPT_DIR!\infrastructure\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="netctl" (
    call "%LIBSCRIPT_ROOT_DIR%\_lib\networking\netctl\cli.cmd" !_REST_ARGS!
    exit /b !errorlevel!
)
if /i "%cmd%"=="deploy" ( call "!SCRIPT_DIR!\workloads\services\deploy.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="deploy-remote" ( call "!SCRIPT_DIR!\workloads\services\deploy-remote.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="synthesize" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="synthesize-image" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="package-as" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="build-image" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="build-installer" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="hydrate-cache" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="install-deps" ( call "!SCRIPT_DIR!\cli\commands\deps\install.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="depends" (
    if "!_REST_ARGS!"=="" (
        echo Error: at least one package_name is required for depends 1>&2
        exit /b 1
    )
    call "!SCRIPT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends !_REST_ARGS!
    exit /b !errorlevel!
)
if /i "%cmd%"=="db-search" ( call "!SCRIPT_DIR!\cli\commands\registry\search.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="update-db" ( call "!SCRIPT_DIR!\cli\commands\registry\update.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="semver" ( call "!SCRIPT_DIR!\cli\commands\core\semver.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="scaffold" ( call "!SCRIPT_DIR!\cli\commands\scaffold\scaffold.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="new-component" ( call "!SCRIPT_DIR!\cli\commands\scaffold\scaffold.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="config" ( call "!SCRIPT_DIR!\cli\commands\config\config.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="repogen" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="distro" ( call "!SCRIPT_DIR!\synthesis\cli.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="workload" ( call "!SCRIPT_DIR!\workloads\engine.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="payload" ( call "!SCRIPT_DIR!\workloads\engine.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="constellation" ( call "!SCRIPT_DIR!\workloads\constellations\engine.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="stack" ( call "!SCRIPT_DIR!\workloads\cli.cmd" stack !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="app" ( call "!SCRIPT_DIR!\workloads\cli.cmd" app !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="trait" ( call "!SCRIPT_DIR!\traits\engine.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="experiment" ( call "!SCRIPT_DIR!\experiments\cli\cli.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="experiments" ( call "!SCRIPT_DIR!\experiments\cli\cli.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="resolve-env" ( call "!SCRIPT_DIR!\cli\commands\resolve_env.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="cloud" ( call "!SCRIPT_DIR!\infrastructure\resources\core\cli.cmd" !_REST_ARGS! & exit /b !errorlevel! )
if /i "%cmd%"=="train" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="infer" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="serve-ml" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="eval-ml" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="benchmark-ml" ( call "!SCRIPT_DIR!\workloads\ai\actions.cmd" %* & exit /b !errorlevel! )
if /i "%cmd%"=="env" (
    if /i "%~2"=="--manifest" (
        set "_env_manifest=%~3"
        if "!_env_manifest!"=="" set "_env_manifest=libscript.json"
        call "!SCRIPT_DIR!\engine\common\env_printer.cmd" --manifest "!_env_manifest!" "%~4"
        exit /b !errorlevel!
    )
    if "%~2"=="" (
        call "!SCRIPT_DIR!\engine\common\env_printer.cmd" --manifest "libscript.json" "cmd"
        exit /b !errorlevel!
    )
)

if /i "%cmd%"=="start" set "is_docker_cmd=1"
if /i "%cmd%"=="stop" set "is_docker_cmd=1"
if /i "%cmd%"=="status" set "is_docker_cmd=1"
if /i "%cmd%"=="logs" set "is_docker_cmd=1"
if /i "%cmd%"=="health" set "is_docker_cmd=1"
if /i "%cmd%"=="restart" set "is_docker_cmd=1"
if /i "%cmd%"=="up" set "is_docker_cmd=1"
if /i "%cmd%"=="down" set "is_docker_cmd=1"
if /i "%cmd%"=="deprovision-db" set "is_docker_cmd=1"
if /i "%cmd%"=="export-state" set "is_docker_cmd=1"
if /i "%cmd%"=="import-state" set "is_docker_cmd=1"
if /i "%cmd%"=="prepare-storage" set "is_docker_cmd=1"
if /i "%cmd%"=="uninstall-service" (
    if "%~2"=="" set "is_docker_cmd=1"
    if /i "%~2"=="libscript.json" set "is_docker_cmd=1"
    echo.%~2 | findstr /i "\.json$" >nul && set "is_docker_cmd=1"
)

if "!is_docker_cmd!"=="1" (
    if not "%LIBSCRIPT_INTERNAL_START%"=="1" (
        call "!SCRIPT_DIR!\workloads\services\actions.cmd" %*
        exit /b !errorlevel!
    )
)

set "is_action=0"
set "req_version=0"
if /i "%cmd%"=="use" ( set "is_action=1" & set "req_version=1" )
if /i "%cmd%"=="install" ( set "is_action=1" )
if /i "%cmd%"=="download" ( set "is_action=1" )
if /i "%cmd%"=="install-service" ( set "is_action=1" )
if /i "%cmd%"=="uninstall-service" ( set "is_action=1" )

if /i "%cmd%"=="remove" set "is_action=1"
if /i "%cmd%"=="uninstall" set "is_action=1"
if /i "%cmd%"=="status" set "is_action=1"
if /i "%cmd%"=="health" set "is_action=1"
if /i "%cmd%"=="start" set "is_action=1"
if /i "%cmd%"=="stop" set "is_action=1"
if /i "%cmd%"=="restart" set "is_action=1"
if /i "%cmd%"=="logs" set "is_action=1"
if /i "%cmd%"=="up" set "is_action=1"
if /i "%cmd%"=="down" set "is_action=1"
if /i "%cmd%"=="test" set "is_action=1"
if /i "%cmd%"=="run" ( set "is_action=1" & set "req_version=1" )
if /i "%cmd%"=="which" ( set "is_action=1" & set "req_version=1" )
if /i "%cmd%"=="exec" ( set "is_action=1" & set "req_version=1" )
if /i "%cmd%"=="env" ( set "is_action=1" & set "req_version=1" )
if /i "%cmd%"=="serve" ( set "is_action=1" & set "req_version=1" )
if /i "%cmd%"=="route" ( set "is_action=1" & set "req_version=1" )
if /i "%cmd%"=="ls" set "is_action=1"
if /i "%cmd%"=="ls-remote" set "is_action=1"
if /i "%cmd%"=="target-add" set "is_action=1"
if /i "%cmd%"=="target-rm" set "is_action=1"
if /i "%cmd%"=="target-ls" set "is_action=1"
if /i "%cmd%"=="component-add" set "is_action=1"
if /i "%cmd%"=="component-ls" set "is_action=1"
if /i "%cmd%"=="list-managed" ( set "action_pkg=cloud" & goto match_component )
if /i "%cmd%"=="backup" ( set "action_pkg=cloud" & goto match_component )
if /i "%cmd%"=="restore" ( set "action_pkg=cloud" & goto match_component )
if /i "%cmd%"=="diff" ( set "action_pkg=cloud" & goto match_component )


if "%is_action%"=="1" (
    if "%~2"=="" (
        echo Error: package_name is required for %cmd% 1>&2
        exit /b 1
    )
    if "!req_version!"=="1" (
        if "%~3"=="" (
            echo Error: version is required for %cmd% 1>&2
            exit /b 1
        )
    )
    set "action_pkg=%~2"
    goto match_component
) else (
    set "action_pkg=%cmd%"
    goto match_component
)
:: wincheck disable=CMD3005

:: ## match_component
:: Resolves a short component name to its relative category/component path under _lib/.
:match_component
set "target="
set "action_pkg_norm=!action_pkg:\=/!"
set "action_pkg=!action_pkg_norm:/=\!"
if /i "!action_pkg!"=="cloud" (
    set "target=!SCRIPT_DIR!\infrastructure\resources\core"
    goto run_target
)
if exist "!SCRIPT_DIR!\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\!action_pkg!"
    goto run_target
)
if exist "!SCRIPT_DIR!\_lib\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\_lib\!action_pkg!"
    goto run_target
)
if exist "!SCRIPT_DIR!\workloads\apps\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\workloads\apps\!action_pkg!"
    goto run_target
)
if exist "!SCRIPT_DIR!\infrastructure\providers\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\infrastructure\providers\!action_pkg!"
    goto run_target
)
if exist "!SCRIPT_DIR!\engine\common\!action_pkg!\cli.cmd" (
    set "target=!SCRIPT_DIR!\engine\common\!action_pkg!"
    goto run_target
)

:: Direct category search: _lib\<cat>\<pkg>\cli.cmd
for /d %%C in ("!SCRIPT_DIR!\_lib\*") do (
    if exist "%%C\!action_pkg!\cli.cmd" (
        set "target=%%C\!action_pkg!"
        goto run_target
    )
)

set "match_count=0"
set "last_match="

for /d %%C in ("!SCRIPT_DIR!\_lib\*") do (
    for /d %%D in ("%%C\*") do (
        if exist "%%D\cli.cmd" (
            set "cname=%%~nxD"
            if "!cname!"=="!action_pkg!" (
                set "target=%%D"
                goto run_target
            )
            echo "!cname!" | findstr /i "!action_pkg!" >nul 2>&1
            if not errorlevel 1 (
                set /a match_count+=1
                set "last_match=%%D"
            )
        )
    )
)

if "!match_count!" equ "1" (
    set "target=!last_match!"
    goto run_target
)

if "!match_count!" equ "0" (
    echo Error: Unknown component '!action_pkg!'. >&2
    exit /b 1
)

echo Error: Component '!action_pkg!' is ambiguous. Matches: >&2
for /d %%C in ("!SCRIPT_DIR!\_lib\*") do (
    for /d %%D in ("%%C\*") do (
        if exist "%%D\cli.cmd" (
            set "cname=%%~nxD"
            echo "!cname!" | findstr /i "!action_pkg!" >nul 2>&1
            if not errorlevel 1 (
                echo   %%~nxC\!cname! >&2
            )
        )
    )
)
exit /b 1

:: ## run_target
:: Executes the lifecycle action on the matched component directory.
:run_target
if /i "%cmd%"=="use" if exist "!target!\manifest.json" (
    findstr /r /c:"\"tier\"[ ]*:[ ]*\"T2\"" "!target!\manifest.json" >nul 2>&1
    if not errorlevel 1 (
        echo Error: Cannot 'use' T2 system/sysroot recipe '!action_pkg!' in unprivileged userland; install into LIBSCRIPT_TARGET_SYSROOT instead. >&2
        exit /b 2
    )
)
if exist "!target!\cli.cmd" (
    if "%is_action%"=="0" (
        if not "%action_pkg%"=="cloud" (
            call "!target!\cli.cmd" %2 %3 %4 %5 %6 %7 %8 %9
            exit /b !errorlevel!
        )
    )
    call "!target!\cli.cmd" %*
    exit /b !errorlevel!
) else (
    echo Error: Local CLI not found in "!target!" >&2
    exit /b 1
)
:: wincheck disable=CMD3005

:: ## show_help
:: Displays command-line usage instructions and available options.
:show_help
echo LibScript Global CLI
echo ====================
echo.
echo Usage: %~nx0 [COMMAND] [PACKAGE_NAME] [VERSION]
echo.
echo Commands:
echo   list                                      List all available components
echo   search ^<query^>                            Search available components by name or description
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
echo   run ^<package_name^> ^<version^> [args...]
echo   which ^<package_name^> ^<version^>
echo   exec ^<package_name^> ^<version^> ^<cmd^> [args...]
echo   env ^<package_name^> ^<version^>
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
echo   --secrets=^<dir^|url^>         Save generated secrets to a directory or OpenBao/Vault URL
echo   --variant=^<mode^>            Global variant policy ^(libscript, distro, distro-backing, distro-runtimes, vendor-repo, from-source^)
echo   --prefer-distro             Shorthand for --variant=distro ^(alias: --choose-official^)
echo   --prefer-libscript          Shorthand for --variant=libscript
echo   --distro-components=^<csv^>   Comma-separated components forced to use distro variant
echo   --libscript-components=^<csv^> Comma-separated components forced to use libscript variant
echo   --version-policy=^<pol^>      Distro version satisfaction policy ^(exact, major, distro-default^)
echo   --strict-variant            Abort with exit 65 instead of falling back to libscript ^(alias: --no-variant-fallback^)
echo.
exit /b 0
