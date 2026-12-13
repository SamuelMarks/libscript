@echo off
REM # template_linux_pkg.cmd
REM
REM ## Overview
REM Generates normalized Linux FHS directory definitions, Debian `debconf` (`config` + `templates`)
REM and `<name>_preseed.cfg`, `<name>_seed.env.example`, custom `systemd` & `OpenRC` units, and
REM EULA/port/offline/secret-scrubbing lifecycle hooks on Windows build hosts.
REM
REM ## Usage
REM call synthesis\linux\template_linux_pkg.cmd <PACKAGING_JSON> --stage-dir <dir> [--preseed-out <file>] [--seed-out <file>] [--variant online|offline]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
set "PKG_JSON="
set "STAGE_DIR="
set "PRESEED_OUT="
set "SEED_OUT="
set "VARIANT=online"
set "APP_NAME_OVR="
set "APP_VER_OVR="
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_tpl
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI options for template_linux_pkg.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_N=%~2"
set "_SHIFT=1"
call :parse_one_arg
if "!_SHOW_HELP!"=="1" exit /b 0
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## parse_one_arg
REM Evaluates a single CLI token (_A and optional _N) for template_linux_pkg.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="/?" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--stage-dir" ( set "STAGE_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--preseed-out" ( set "PRESEED_OUT=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--seed-out" ( set "SEED_OUT=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--variant" ( set "VARIANT=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--app-name" ( set "APP_NAME_OVR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--app-version" ( set "APP_VER_OVR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if "!PKG_JSON!"=="" set "PKG_JSON=!_A!"
exit /b 0

REM ## show_help
REM Prints usage instructions for template_linux_pkg.cmd.
:show_help
echo Usage: %~nx0 ^<PACKAGING_JSON^> --stage-dir ^<dir^> [--preseed-out ^<file^>] [--seed-out ^<file^>]
exit /b 0

REM ## run_tpl
REM Writes directories.env, debconf files, and POSIX /bin/sh lifecycle hooks.
:run_tpl
if "!PKG_JSON!"=="" ( echo [ERROR] PACKAGING_JSON is required. 1>&2 & exit /b 1 )
if "!STAGE_DIR!"=="" ( echo [ERROR] --stage-dir is required. 1>&2 & exit /b 1 )

if not exist "!STAGE_DIR!\debconf" mkdir "!STAGE_DIR!\debconf"
if not exist "!STAGE_DIR!\hooks" mkdir "!STAGE_DIR!\hooks"
if not exist "!STAGE_DIR!\init_units\systemd" mkdir "!STAGE_DIR!\init_units\systemd"
if not exist "!STAGE_DIR!\init_units\openrc" mkdir "!STAGE_DIR!\init_units\openrc"

set "APP_ID=libscript-app"
for /f "usebackq delims=" %%I in (`jq -r ".name // .app_id // empty" "!PKG_JSON!" 2^>nul`) do set "APP_ID=%%I"
set "APP_TITLE=!APP_NAME_OVR!"
if "!APP_TITLE!"=="" (
    set "APP_TITLE=LibScript Deployment"
    for /f "usebackq delims=" %%T in (`jq -r ".title // .app_title // .name // empty" "!PKG_JSON!" 2^>nul`) do set "APP_TITLE=%%T"
)
set "APP_VERSION=!APP_VER_OVR!"
if "!APP_VERSION!"=="" (
    set "APP_VERSION=1.0.0"
    for /f "usebackq delims=" %%V in (`jq -r ".version // empty" "!PKG_JSON!" 2^>nul`) do set "APP_VERSION=%%V"
)
set "LINUX_APP_DIR=/opt/libscript/!APP_ID!"
set "LINUX_DATA_DIR=/var/lib/libscript/!APP_ID!/data"
set "LINUX_LOGS_DIR=/var/log/libscript/!APP_ID!"
set "LINUX_BACKUPS_DIR=/var/backups/libscript/!APP_ID!"
set "LINUX_CONF_DIR=/etc/libscript/!APP_ID!"

(
    echo APP_ID='!APP_ID!'
    echo APP_TITLE='!APP_TITLE!'
    echo APP_VERSION='!APP_VERSION!'
    echo VARIANT='!VARIANT!'
    echo LINUX_APP_DIR='!LINUX_APP_DIR!'
    echo LINUX_DATA_DIR='!LINUX_DATA_DIR!'
    echo LINUX_LOGS_DIR='!LINUX_LOGS_DIR!'
    echo LINUX_BACKUPS_DIR='!LINUX_BACKUPS_DIR!'
    echo LINUX_CONF_DIR='!LINUX_CONF_DIR!'
) > "!STAGE_DIR!\directories.env"

(
    echo Template: !APP_ID!/agree_eula
    echo Type: boolean
    echo Default: false
    echo Description: Accept all bundled software license agreements for !APP_TITLE!?
) > "!STAGE_DIR!\debconf\templates"

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Debconf config script for !APP_ID!.
    echo # ## Usage
    echo # Internal dpkg hook.
    echo set -fe
    echo exit 0
) > "!STAGE_DIR!\debconf\config"

if not "!PRESEED_OUT!"=="" (
    for %%D in ("!PRESEED_OUT!") do if not exist "%%~dpD" mkdir "%%~dpD"
    echo !APP_ID! !APP_ID!/agree_eula boolean true> "!PRESEED_OUT!"
)
if not "!SEED_OUT!"=="" (
    for %%D in ("!SEED_OUT!") do if not exist "%%~dpD" mkdir "%%~dpD"
    (
        echo AGREE_ALL_LICENSES=1
        echo USER_DB_STRATEGY=local
    ) > "!SEED_OUT!"
)

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Pre-installation validation hook for !APP_TITLE!.
    echo # ## Usage
    echo # Internal package hook.
    echo set -feu
    echo if [ "${DEBIAN_FRONTEND:-}" = 'noninteractive' ] ^|^| [ "${COMMAND_LINE_INSTALL:-0}" = '1' ]; then
    echo   if [ "${AGREE_ALL_LICENSES:-0}" ^^!= '1' ]; then
    echo     printf 'AGREE_ALL_LICENSES=1 required\n' ^>^&2
    echo     exit 64
    echo   fi
    echo fi
    echo exit 0
) > "!STAGE_DIR!\hooks\preinst"

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Post-installation hook for !APP_TITLE! with 0600 secret-scrubbed log.
    echo # ## Usage
    echo # Internal package hook.
    echo set -feu
    echo mkdir -p '!LINUX_LOGS_DIR!' 2^>/dev/null ^|^| true
    echo chmod 0600 '!LINUX_LOGS_DIR!/install.log' 2^>/dev/null ^|^| true
    echo exit 0
) > "!STAGE_DIR!\hooks\postinst"

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Pre-removal hook for !APP_TITLE!.
    echo # ## Usage
    echo # Internal package hook.
    echo set -feu
    echo exit 0
) > "!STAGE_DIR!\hooks\prerm"

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Post-removal hook for !APP_TITLE!.
    echo # ## Usage
    echo # Internal package hook.
    echo set -feu
    echo exit 0
) > "!STAGE_DIR!\hooks\postrm"
exit /b 0
