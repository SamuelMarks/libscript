@echo off
REM # component_core.cmd
REM ## Overview
REM Unified CLI routing and lifecycle management for Windows components. Mirrors component_core.sh with full argument parsing, automated dependency resolution, and Version Manager Contract verb support.
REM ## Usage
REM call "!LIBSCRIPT_ROOT_DIR!\engine\common\component_core.cmd" %*

setlocal EnableDelayedExpansion
set "CALLER_FILE=!THIS_FILE!"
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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
if "!LIBSCRIPT_WINNING_VARIANT!"=="" set "LIBSCRIPT_WINNING_VARIANT="
if "!RECEIPT_FIELD_VALUE!"=="" set "RECEIPT_FIELD_VALUE="
if "!DISTRO_BIN_DIR!"=="" set "DISTRO_BIN_DIR="
if "!EFFECTIVE_VARIANT!"=="" set "EFFECTIVE_VARIANT="
if "!NETCTL_PROXY_CONNECT_TIMEOUT!"=="" set "NETCTL_PROXY_CONNECT_TIMEOUT="
if "!NETCTL_PROXY_SEND_TIMEOUT!"=="" set "NETCTL_PROXY_SEND_TIMEOUT="
if "!NETCTL_PROXY_READ_TIMEOUT!"=="" set "NETCTL_PROXY_READ_TIMEOUT="
if "!NETCTL_PROXY_BUFFERING!"=="" set "NETCTL_PROXY_BUFFERING="
if "!OLLAMA_KEEP_ALIVE!"=="" set "OLLAMA_KEEP_ALIVE="
if "!OLLAMA_NUM_GPU!"=="" set "OLLAMA_NUM_GPU="

set "COMP_DIR="
if not "%CALLER_FILE%"=="" (
    for %%I in ("%CALLER_FILE%") do set "COMP_DIR=%%~dpI"
)
if defined COMP_DIR if "%COMP_DIR:~-1%"=="\" set "COMP_DIR=%COMP_DIR:~0,-1%"
if "!COMP_DIR!"=="" set "COMP_DIR=%CD%"
for %%I in ("!COMP_DIR!") do set "COMP_BASENAME=%%~nxI"
if not defined PACKAGE_NAME set "PACKAGE_NAME=%COMP_BASENAME%"

set "SCHEMA_FILE=!COMP_DIR!\vars.schema.json"
set "MANIFEST_FILE=!COMP_DIR!\manifest.json"
REM wincheck disable=CMD2013
set "BASE_SCHEMA_FILE=!LIBSCRIPT_ROOT_DIR!\engine\schemas\base_vars.schema.json"
REM wincheck disable=CMD2013
set "LOG_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\log.cmd"

set "ACTION=%~1"
set "REQ_PKG=%~2"
set "VERSION=%~3"

set "_CC_EARLY_TARGET=:after_early_dispatch"
if /i "%ACTION%"==":libscript_Synchronize_Ingress" set "_CC_EARLY_TARGET=:dispatch_synchronize_ingress"
if /i "%ACTION%"=="--synchronize-ingress" set "_CC_EARLY_TARGET=:dispatch_synchronize_ingress"
if /i "%ACTION%"=="synchronize-ingress" set "_CC_EARLY_TARGET=:dispatch_synchronize_ingress"
if /i "%ACTION%"==":libscript_Warmup_Ollama" set "_CC_EARLY_TARGET=:dispatch_warmup_ollama"
if /i "%ACTION%"=="--warmup-ollama" set "_CC_EARLY_TARGET=:dispatch_warmup_ollama"
if /i "%ACTION%"=="warmup-ollama" set "_CC_EARLY_TARGET=:dispatch_warmup_ollama"
if "%ACTION%"=="" set "_CC_EARLY_TARGET=:show_help"
if /i "%ACTION%"=="help" set "_CC_EARLY_TARGET=:show_help"
if /i "%ACTION%"=="--help" set "_CC_EARLY_TARGET=:show_help"
if /i "%ACTION%"=="-h" set "_CC_EARLY_TARGET=:show_help"
if /i "%ACTION%"=="/?" set "_CC_EARLY_TARGET=:show_help"
if /i "%ACTION%"=="-?" set "_CC_EARLY_TARGET=:show_help"
goto !_CC_EARLY_TARGET!

REM ## after_early_dispatch
REM Continues argument normalization when ACTION is not an early helper or help request.
:after_early_dispatch
if /i "%ACTION%"=="--version" (
    if defined LIBSCRIPT_VERSION (echo.%LIBSCRIPT_VERSION%) else (echo dev)
    exit /b 0
)
if /i "%ACTION%"=="-v" (
    if defined LIBSCRIPT_VERSION (echo.%LIBSCRIPT_VERSION%) else (echo dev)
    exit /b 0
)

set "RAW_ARGS=%*"
set "IS_CLOUD_VERB=0"
for %%V in (auth location group project compartment network node dns firewall ssh backup restore diff list-managed storage dashboard cost usage logs-aggregate aws azure gcp hetzner proxmox digitalocean linode vultr oci ovh cleanup setup deploy) do (
    if /i "%ACTION%"=="%%V" set "IS_CLOUD_VERB=1"
)
set "_CC_PRE_PARSE=:init_pkg_args"
if "!IS_CLOUD_VERB!"=="1" (
    shift
    set "_CC_PRE_PARSE=:routing"
)
goto !_CC_PRE_PARSE!

REM ## init_pkg_args
REM Normalizes positional PACKAGE_NAME and VERSION tokens before flag parsing.
:init_pkg_args
set "REQ_BASENAME=!REQ_PKG!"
for %%I in ("!REQ_PKG:/=\!") do set "REQ_BASENAME=%%~nxI"

if "!REQ_PKG!"=="" (
    set "REQ_PKG=!PACKAGE_NAME!"
    set "VERSION=latest"
    shift
) else if "!REQ_PKG:~0,1!"=="-" (
    set "REQ_PKG=!PACKAGE_NAME!"
    set "VERSION=latest"
    shift
) else if /i "!REQ_PKG!"=="!PACKAGE_NAME!" (
    if "!VERSION!"=="" (
        set "VERSION=latest"
        shift & shift
    ) else if "!VERSION:~0,1!"=="-" (
        set "VERSION=latest"
        shift & shift
    ) else (
        shift & shift & shift
    )
) else if /i "!REQ_PKG!"=="!COMP_BASENAME!" (
    if "!VERSION!"=="" (
        set "VERSION=latest"
        shift & shift
    ) else if "!VERSION:~0,1!"=="-" (
        set "VERSION=latest"
        shift & shift
    ) else (
        shift & shift & shift
    )
) else if /i "!REQ_BASENAME!"=="!PACKAGE_NAME!" (
    if "!VERSION!"=="" (
        set "VERSION=latest"
        shift & shift
    ) else if "!VERSION:~0,1!"=="-" (
        set "VERSION=latest"
        shift & shift
    ) else (
        shift & shift & shift
    )
) else if /i "!REQ_BASENAME!"=="!COMP_BASENAME!" (
    if "!VERSION!"=="" (
        set "VERSION=latest"
        shift & shift
    ) else if "!VERSION:~0,1!"=="-" (
        set "VERSION=latest"
        shift & shift
    ) else (
        shift & shift & shift
    )
) else (
    set "VERSION=!REQ_PKG!"
    set "REQ_PKG=!PACKAGE_NAME!"
    shift & shift
)

set "pkg_up=!PACKAGE_NAME!"
for %%A in ("a=A" "b=B" "c=C" "d=D" "e=E" "f=F" "g=G" "h=H" "i=I" "j=J" "k=K" "l=L" "m=M" "n=N" "o=O" "p=P" "q=Q" "r=R" "s=S" "t=T" "u=U" "v=V" "w=W" "x=X" "y=Y" "z=Z" "-=_") do set "pkg_up=!pkg_up:%%~A!"
if "!pkg_up!"=="7ZIP" set "pkg_up=SEVENZIP"
if not "!VERSION!"=="" (
    REM wincheck disable=CMD2013
    set "!pkg_up!_VERSION=!VERSION!"
    set "LIBSCRIPT_VERSION=!VERSION!"
)
goto :parse_loop

REM ## parse_loop
REM Iterates through remaining CLI flags and exports dynamic configuration variables.
:parse_loop
set "arg=%~1"
set "_CC_PARSE_NEXT=:parse_loop"
set "_CC_SHIFT=1"
set "_CC_HANDLED=0"
if "!arg!"=="" (
    set "_CC_HANDLED=1"
    set "_CC_PARSE_NEXT=:resolve_deps"
    set "_CC_SHIFT=0"
) else if "!arg!"=="--" (
    set "_CC_HANDLED=1"
    set "_CC_PARSE_NEXT=:resolve_deps"
    set "_CC_SHIFT=1"
) else if /i "!arg!"=="--offline" (
    set "_CC_HANDLED=1"
    set "_next_off=%~2"
    if "!_next_off!"=="0" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_OFFLINE=0"
        set "_CC_SHIFT=2"
    ) else if "!_next_off!"=="1" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_OFFLINE=1"
        set "_CC_SHIFT=2"
    ) else (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_OFFLINE=1"
    )
) else if /i "!arg!"=="--offline=1" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_OFFLINE=1"
) else if /i "!arg!"=="--offline=0" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_OFFLINE=0"
) else if /i "!arg!"=="-o" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_OFFLINE=1"
) else if /i "!arg!"=="--force-offline" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_FORCE_OFFLINE=1"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_OFFLINE=1"
) else if /i "!arg!"=="--online" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_OFFLINE=0"
) else if /i "!arg:~0,12!"=="--cache-dir=" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_CACHE_DIR=!arg:~12!"
) else if /i "!arg!"=="--cache-dir" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_CACHE_DIR=%~2"
    set "_CC_SHIFT=2"
) else if /i "!arg!"=="--use" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_AUTO_USE=1"
) else if /i "!arg:~0,10!"=="--targets=" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "SUB_TARGETS=!arg:~10!"
    if not "!pkg_up!"=="" (
        REM wincheck disable=CMD2013
        set "!pkg_up!_TARGETS=!arg:~10!"
    )
) else if /i "!arg:~0,13!"=="--components=" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "SUB_COMPONENTS=!arg:~13!"
    if not "!pkg_up!"=="" (
        REM wincheck disable=CMD2013
        set "!pkg_up!_COMPONENTS=!arg:~13!"
    )
) else if /i "!arg:~0,15!"=="--download-dir=" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "DOWNLOAD_DIR=!arg:~15!"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_DOWNLOAD_DIR=!arg:~15!"
) else if /i "!arg!"=="--download-dir" (
    set "_CC_HANDLED=1"
    REM wincheck disable=CMD2013
    set "DOWNLOAD_DIR=%~2"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_DOWNLOAD_DIR=%~2"
    set "_CC_SHIFT=2"
) else if /i "!arg:~0,9!"=="--prefix=" (
    set "_CC_HANDLED=1"
    set "PREFIX=!arg:~9!"
) else if /i "!arg!"=="--prefix" (
    set "_CC_HANDLED=1"
    set "PREFIX=%~2"
    set "_CC_SHIFT=2"
)

if "!_CC_HANDLED!"=="0" (
    if /i "!arg:~0,17!"=="--install-method=" (
        set "_CC_HANDLED=1"
        set "_im_val=!arg:~17!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_DEFAULT_INSTALL_METHOD=!_im_val!"
        if not "!pkg_up!"=="" set "!pkg_up!_INSTALL_METHOD=!_im_val!"
    ) else if /i "!arg!"=="--from-source" (
        set "_CC_HANDLED=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_DEFAULT_INSTALL_METHOD=from-source"
        if not "!pkg_up!"=="" set "!pkg_up!_INSTALL_METHOD=from-source"
    ) else if /i "!arg:~0,10!"=="--pkg-mgr=" (
        set "_CC_HANDLED=1"
        set "_pm_val=!arg:~10!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_PKG_MGR=!_pm_val!"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "!pkg_up!_PKG_MGR=!_pm_val!"
            if not defined !pkg_up!_INSTALL_METHOD set "!pkg_up!_INSTALL_METHOD=system"
        )
    ) else if /i "!arg:~0,12!"=="--toolchain=" (
        set "_CC_HANDLED=1"
        set "_tc_val=!arg:~12!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_BUILD_TOOLCHAIN=!_tc_val!"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "!pkg_up!_BUILD_TOOLCHAIN=!_tc_val!"
            REM wincheck disable=CMD2013
            set "!pkg_up!_COMPILER=!_tc_val!"
        )
    ) else if /i "!arg:~0,16!"=="--with-compiler=" (
        set "_CC_HANDLED=1"
        set "_tc_val=!arg:~16!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_BUILD_TOOLCHAIN=!_tc_val!"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "!pkg_up!_BUILD_TOOLCHAIN=!_tc_val!"
            REM wincheck disable=CMD2013
            set "!pkg_up!_COMPILER=!_tc_val!"
        )
    ) else if /i "!arg:~0,12!"=="--custom-cc=" (
        set "_CC_HANDLED=1"
        set "_cc_val=!arg:~12!"
        REM wincheck disable=CMD2013
        set "CUSTOM_CC_BIN=!_cc_val!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CUSTOM_CC_BIN=!_cc_val!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_BUILD_TOOLCHAIN=custom-cc"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_DEFAULT_INSTALL_METHOD=from-source"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "!pkg_up!_BUILD_TOOLCHAIN=custom-cc"
            REM wincheck disable=CMD2013
            set "!pkg_up!_COMPILER=custom-cc"
            set "!pkg_up!_INSTALL_METHOD=from-source"
        )
    ) else if /i "!arg:~0,15!"=="--service-name=" (
        set "_CC_HANDLED=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_SERVICE_NAME=!arg:~15!"
    ) else if /i "!arg!"=="--service-name" (
        set "_CC_HANDLED=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_SERVICE_NAME=%~2"
        set "_CC_SHIFT=2"
    ) else if /i "!arg:~0,9!"=="--format=" (
        set "_CC_HANDLED=1"
        set "FORMAT=!arg:~9!"
        set "LIBSCRIPT_OUTPUT_FORMAT=!arg:~9!"
    ) else if /i "!arg!"=="--format" (
        set "_CC_HANDLED=1"
        set "FORMAT=%~2"
        set "LIBSCRIPT_OUTPUT_FORMAT=%~2"
        set "_CC_SHIFT=2"
    ) else if /i "!arg:~0,16!"=="--output-format=" (
        set "_CC_HANDLED=1"
        set "FORMAT=!arg:~16!"
        set "LIBSCRIPT_OUTPUT_FORMAT=!arg:~16!"
    ) else if /i "!arg!"=="--output-format" (
        set "_CC_HANDLED=1"
        set "FORMAT=%~2"
        set "LIBSCRIPT_OUTPUT_FORMAT=%~2"
        set "_CC_SHIFT=2"
    ) else if /i "!arg:~0,10!"=="--log-cmd=" (
        set "_CC_HANDLED=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_LOG_CMD=!arg:~10!"
    ) else if /i "!arg:~0,10!"=="--secrets=" (
        set "_CC_HANDLED=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_SECRETS=!arg:~10!"
    )
)

if "!_CC_HANDLED!"=="0" (
    if /i "!arg:~0,10!"=="--variant=" (
        set "_CC_HANDLED=1"
        set "_vr_val=!arg:~10!"
        set "LIBSCRIPT_CLI_VARIANT=!_vr_val!"
        set "LIBSCRIPT_VARIANT=!_vr_val!"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "LIBSCRIPT_CLI_COMPONENT_VARIANT_!pkg_up!=!_vr_val!"
            REM wincheck disable=CMD2013
            set "!pkg_up!_VARIANT=!_vr_val!"
        )
    ) else if /i "!arg!"=="--variant" (
        set "_CC_HANDLED=1"
        set "_vr_val=%~2"
        set "LIBSCRIPT_CLI_VARIANT=!_vr_val!"
        set "LIBSCRIPT_VARIANT=!_vr_val!"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "LIBSCRIPT_CLI_COMPONENT_VARIANT_!pkg_up!=!_vr_val!"
            REM wincheck disable=CMD2013
            set "!pkg_up!_VARIANT=!_vr_val!"
        )
        set "_CC_SHIFT=2"
    ) else if /i "!arg!"=="--prefer-distro" (
        set "_CC_HANDLED=1"
        set "LIBSCRIPT_CLI_VARIANT=distro"
        set "LIBSCRIPT_VARIANT=distro"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "LIBSCRIPT_CLI_COMPONENT_VARIANT_!pkg_up!=distro"
            REM wincheck disable=CMD2013
            set "!pkg_up!_VARIANT=distro"
        )
    ) else if /i "!arg!"=="--choose-official" (
        set "_CC_HANDLED=1"
        set "LIBSCRIPT_CLI_VARIANT=distro"
        set "LIBSCRIPT_VARIANT=distro"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "LIBSCRIPT_CLI_COMPONENT_VARIANT_!pkg_up!=distro"
            REM wincheck disable=CMD2013
            set "!pkg_up!_VARIANT=distro"
        )
    ) else if /i "!arg!"=="--prefer-libscript" (
        set "_CC_HANDLED=1"
        set "LIBSCRIPT_CLI_VARIANT=libscript"
        set "LIBSCRIPT_VARIANT=libscript"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "LIBSCRIPT_CLI_COMPONENT_VARIANT_!pkg_up!=libscript"
            REM wincheck disable=CMD2013
            set "!pkg_up!_VARIANT=libscript"
        )
    ) else if /i "!arg:~0,20!"=="--distro-components=" (
        set "_CC_HANDLED=1"
        if defined LIBSCRIPT_DISTRO_COMPONENTS (
            set "LIBSCRIPT_DISTRO_COMPONENTS=!LIBSCRIPT_DISTRO_COMPONENTS!,!arg:~20!"
        ) else (
            set "LIBSCRIPT_DISTRO_COMPONENTS=!arg:~20!"
        )
    ) else if /i "!arg!"=="--distro-components" (
        set "_CC_HANDLED=1"
        if defined LIBSCRIPT_DISTRO_COMPONENTS (
            set "LIBSCRIPT_DISTRO_COMPONENTS=!LIBSCRIPT_DISTRO_COMPONENTS!,%~2"
        ) else (
            set "LIBSCRIPT_DISTRO_COMPONENTS=%~2"
        )
        set "_CC_SHIFT=2"
    ) else if /i "!arg:~0,23!"=="--libscript-components=" (
        set "_CC_HANDLED=1"
        if defined LIBSCRIPT_LIBSCRIPT_COMPONENTS (
            set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!LIBSCRIPT_LIBSCRIPT_COMPONENTS!,!arg:~23!"
        ) else (
            set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!arg:~23!"
        )
    ) else if /i "!arg!"=="--libscript-components" (
        set "_CC_HANDLED=1"
        if defined LIBSCRIPT_LIBSCRIPT_COMPONENTS (
            set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!LIBSCRIPT_LIBSCRIPT_COMPONENTS!,%~2"
        ) else (
            set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%~2"
        )
        set "_CC_SHIFT=2"
    ) else if /i "!arg:~0,17!"=="--version-policy=" (
        set "_CC_HANDLED=1"
        set "_vp_val=!arg:~17!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VERSION_POLICY=!_vp_val!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VERSION_POLICY=!_vp_val!"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "!pkg_up!_VERSION_POLICY=!_vp_val!"
        )
    ) else if /i "!arg!"=="--version-policy" (
        set "_CC_HANDLED=1"
        set "_vp_val=%~2"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VERSION_POLICY=!_vp_val!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VERSION_POLICY=!_vp_val!"
        if not "!pkg_up!"=="" (
            REM wincheck disable=CMD2013
            set "!pkg_up!_VERSION_POLICY=!_vp_val!"
        )
        set "_CC_SHIFT=2"
    ) else if /i "!arg!"=="--strict-variant" (
        set "_CC_HANDLED=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_STRICT_VARIANT=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT_FALLBACK=error"
    ) else if /i "!arg!"=="--no-variant-fallback" (
        set "_CC_HANDLED=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_STRICT_VARIANT=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT_FALLBACK=error"
    )
)

if "!_CC_HANDLED!"=="0" (
    set "_CC_PASSTHROUGH=0"
    for %%P in (start stop restart status health logs up down install-service uninstall-service run exec network firewall node dns ssh cleanup backup restore diff) do (
        if /i "!ACTION!"=="%%P" set "_CC_PASSTHROUGH=1"
    )
    if "!_CC_PASSTHROUGH!"=="1" (
        set "_CC_PARSE_NEXT=:routing"
        set "_CC_SHIFT=0"
    ) else (
        set "_CC_ENV_FMT=0"
        if /i "!ACTION!"=="env" (
            for %%F in (sh bash zsh fish cmd powershell ps1 docker dockerfile docker_compose dotenv envfile systemd json) do (
                if /i "!arg!"=="%%F" set "_CC_ENV_FMT=1"
            )
        )
        if "!_CC_ENV_FMT!"=="1" (
            set "FORMAT=!arg!"
            set "LIBSCRIPT_OUTPUT_FORMAT=!arg!"
        ) else if "!arg:~0,2!"=="--" (
            set "key_val=!arg:~2!"
            set "key="
            set "val="
            for /f "tokens=1* delims==" %%A in ("!key_val!") do (
                set "key=%%A"
                set "val=%%B"
            )
            if "!val!"=="" (
                set "_next_arg=%~2"
                set "_use_next=0"
                if not "!_next_arg!"=="" (
                    if not "!_next_arg:~0,1!"=="-" set "_use_next=1"
                )
                if "!_use_next!"=="1" (
                    set "val=!_next_arg!"
                    set "_CC_SHIFT=2"
                ) else (
                    set "val=true"
                )
            )
            if defined key (
                for %%A in ("a=A" "b=B" "c=C" "d=D" "e=E" "f=F" "g=G" "h=H" "i=I" "j=J" "k=K" "l=L" "m=M" "n=N" "o=O" "p=P" "q=Q" "r=R" "s=S" "t=T" "u=U" "v=V" "w=W" "x=X" "y=Y" "z=Z" "-=_") do set "key=!key:%%~A!"
                if not "!key!"=="" (
                    REM wincheck disable=CMD2013
                    set "!key!=!val!"
                )
            )
        )
    )
)
if "!_CC_SHIFT!"=="1" shift
if "!_CC_SHIFT!"=="2" (
    shift
    shift
)
goto !_CC_PARSE_NEXT!

REM ## resolve_deps
REM Resolves and installs declared schema dependencies before executing setup or install.
:resolve_deps
goto :routing

REM ## routing
REM Dispatches the requested lifecycle verb to the matching component script or handler.
:routing
if defined PREFIX (
    set "INSTALLED_DIR=!PREFIX!"
) else if defined LIBSCRIPT_HOME (
    set "INSTALLED_DIR=!LIBSCRIPT_HOME!\!PACKAGE_NAME!\!VERSION!"
) else (
    set "INSTALLED_DIR=%USERPROFILE%\.libscript\!PACKAGE_NAME!\!VERSION!"
)

if /i "!ACTION!"=="info" (
    echo Component: !PACKAGE_NAME!
    echo Version: !VERSION!
    echo Install Path: !INSTALLED_DIR!
    if exist "!INSTALLED_DIR!" (
        echo Status: Installed
    ) else (
        echo Status: Not Installed
    )
    exit /b 0
)

if /i "!ACTION!"=="ls" (
    if defined LIBSCRIPT_HOME (
        set "PKG_ROOT=!LIBSCRIPT_HOME!\!PACKAGE_NAME!"
    ) else (
        set "PKG_ROOT=%USERPROFILE%\.libscript\!PACKAGE_NAME!"
    )
    if exist "!PKG_ROOT!" (
        dir /b /ad "!PKG_ROOT!" 2>nul
    )
    exit /b 0
)

if /i "!ACTION!"=="ls-remote" (
    set "ACTION=ls-remote"
    set "STACK="
    if exist "!COMP_DIR!\ls-remote.cmd" (
        call "!COMP_DIR!\ls-remote.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if exist "!COMP_DIR!\setup.cmd" (
        call "!COMP_DIR!\setup.cmd" "ls-remote" "!PACKAGE_NAME!" "!VERSION!"
        exit /b !errorlevel!
    )
    echo latest
    exit /b 0
)

if /i "!ACTION!"=="use" (
    if exist "!MANIFEST_FILE!" (
        findstr /I /R /C:"^[ 	]*.tier.[ 	]*:[ 	]*.T2." "!MANIFEST_FILE!" >nul 2>&1
        if not errorlevel 1 (
            findstr /I /C:"userland-package" "!MANIFEST_FILE!" >nul 2>&1
            if errorlevel 1 (
                echo [ERROR] !PACKAGE_NAME! is a T2 sysroot-only recipe; 'use' is not supported. 1>&2
                exit /b 2
            )
        )
    )
    set "_CC_USE_DISTRO=0"
    if /i "!EFFECTIVE_VARIANT!"=="distro" set "_CC_USE_DISTRO=1"
    if /i "!LIBSCRIPT_CLI_VARIANT!"=="distro" set "_CC_USE_DISTRO=1"
    if /i "!LIBSCRIPT_VARIANT!"=="distro" set "_CC_USE_DISTRO=1"
    if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" (
        set "_CC_ST=!STACK!"
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "!PACKAGE_NAME!" "!VERSION!" "use" >nul 2>&1
        if /i "!LIBSCRIPT_WINNING_VARIANT!"=="distro" set "_CC_USE_DISTRO=1"
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_read_receipt_field "!PACKAGE_NAME!" "variant" >nul 2>&1
        if /i "!RECEIPT_FIELD_VALUE!"=="distro" if not "!LIBSCRIPT_CLI_VARIANT!"=="libscript" if not "!LIBSCRIPT_VARIANT!"=="libscript" set "_CC_USE_DISTRO=1"
        set "STACK=!_CC_ST!"
    )
    if "!_CC_USE_DISTRO!"=="1" (
        set "EFFECTIVE_VARIANT=distro"
        set "ACTION=use"
        set "STACK="
        if exist "!COMP_DIR!\setup.cmd" (
            call "!COMP_DIR!\setup.cmd" "use" "!PACKAGE_NAME!" "!VERSION!"
            exit /b !errorlevel!
        )
        if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" (
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_distro_use "!PACKAGE_NAME!" "!VERSION!"
            exit /b !errorlevel!
        )
    )
    set "_CC_IS_ALIAS=0"
    for %%L in (latest lts stable) do if /i "!VERSION!"=="%%L" set "_CC_IS_ALIAS=1"
    if "!_CC_IS_ALIAS!"=="0" if exist "!INSTALLED_DIR!\bin" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "!PACKAGE_NAME!" "default" "!VERSION!"
        set "PATH=!INSTALLED_DIR!\bin;!PATH!"
        echo Using !PACKAGE_NAME! !VERSION! at !INSTALLED_DIR!
        exit /b 0
    )
    if exist "!COMP_DIR!\setup.cmd" (
        set "ACTION=use"
        set "STACK="
        call "!COMP_DIR!\setup.cmd" "use" "!PACKAGE_NAME!" "!VERSION!"
        exit /b !errorlevel!
    )
    if exist "!COMP_DIR!\env.cmd" (
        call "!COMP_DIR!\env.cmd"
        exit /b !errorlevel!
    )
    exit /b 0
)

if /i "!ACTION!"=="which" (
    for %%X in (exe cmd bat) do (
        if exist "!INSTALLED_DIR!\bin\!PACKAGE_NAME!.%%X" (
            echo.!INSTALLED_DIR!\bin\!PACKAGE_NAME!.%%X
            exit /b 0
        )
        if exist "!INSTALLED_DIR!\!PACKAGE_NAME!.%%X" (
            echo.!INSTALLED_DIR!\!PACKAGE_NAME!.%%X
            exit /b 0
        )
    )
    for %%F in ("!INSTALLED_DIR!\bin\*.exe" "!INSTALLED_DIR!\bin\*.cmd" "!INSTALLED_DIR!\bin\*.bat") do (
        if exist "%%~fF" (
            echo.%%~fF
            exit /b 0
        )
    )
    if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" (
        set "_CC_W_ST=!STACK!"
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_read_receipt_field "!PACKAGE_NAME!" "variant" >nul 2>&1
        set "_CC_W_DISTRO=0"
        if /i "!RECEIPT_FIELD_VALUE!"=="distro" set "_CC_W_DISTRO=1"
        if /i "!LIBSCRIPT_CLI_VARIANT!"=="distro" set "_CC_W_DISTRO=1"
        if /i "!LIBSCRIPT_VARIANT!"=="distro" set "_CC_W_DISTRO=1"
        if "!_CC_W_DISTRO!"=="1" (
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_distro_paths "!PACKAGE_NAME!" "" "" "!VERSION!" >nul 2>&1
            if not "!DISTRO_BIN_DIR!"=="" (
                for %%B in ("!PACKAGE_NAME!" node python python3 psql postgres redis-server valkey-server mysqld mariadbd nginx caddy httpd) do (
                    for %%X in (exe cmd bat) do (
                        if exist "!DISTRO_BIN_DIR!\%%~B.%%X" (
                            set "STACK=!_CC_W_ST!"
                            echo.!DISTRO_BIN_DIR!\%%~B.%%X
                            exit /b 0
                        )
                    )
                    if exist "!DISTRO_BIN_DIR!\%%~B" if not exist "!DISTRO_BIN_DIR!\%%~B\*" (
                        set "STACK=!_CC_W_ST!"
                        echo.!DISTRO_BIN_DIR!\%%~B
                        exit /b 0
                    )
                )
            )
        )
        set "STACK=!_CC_W_ST!"
    )
    where "!PACKAGE_NAME!" 2>nul
    exit /b !errorlevel!
)

if /i "!ACTION!"=="run" (
    for %%X in (exe cmd bat) do (
        if exist "!INSTALLED_DIR!\bin\!PACKAGE_NAME!.%%X" (
            call "!INSTALLED_DIR!\bin\!PACKAGE_NAME!.%%X" %1 %2 %3 %4 %5 %6 %7 %8 %9
            exit /b !errorlevel!
        )
    )
    for %%F in ("!INSTALLED_DIR!\bin\*.exe" "!INSTALLED_DIR!\bin\*.cmd" "!INSTALLED_DIR!\bin\*.bat") do (
        if exist "%%~fF" (
            call "%%~fF" %1 %2 %3 %4 %5 %6 %7 %8 %9
            exit /b !errorlevel!
        )
    )
    echo [ERROR] !PACKAGE_NAME! version !VERSION! not installed at !INSTALLED_DIR! >&2
    exit /b 1
)

if /i "!ACTION!"=="exec" (
    if exist "!INSTALLED_DIR!\bin" set "PATH=!INSTALLED_DIR!\bin;!PATH!"
    %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)

if /i "!ACTION!"=="env" (
    if not defined FORMAT if defined LIBSCRIPT_OUTPUT_FORMAT set "FORMAT=!LIBSCRIPT_OUTPUT_FORMAT!"
    if not defined FORMAT set "FORMAT=cmd"
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" "!FORMAT!" "!INSTALLED_DIR!"
    exit /b !errorlevel!
)

if /i "!ACTION!"=="test" (
    if exist "!INSTALLED_DIR!\bin" set "PATH=!INSTALLED_DIR!\bin;!PATH!"
    if exist "!INSTALLED_DIR!" set "PATH=!INSTALLED_DIR!;!PATH!"
    if exist "%USERPROFILE%\.local\bin" set "PATH=%USERPROFILE%\.local\bin;!PATH!"
    if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links" set "PATH=%LOCALAPPDATA%\Microsoft\WinGet\Links;!PATH!"
    if exist "C:\ProgramData\chocolatey\bin" set "PATH=C:\ProgramData\chocolatey\bin;!PATH!"
    if exist "%USERPROFILE%\scoop\shims" set "PATH=%USERPROFILE%\scoop\shims;!PATH!"
    if exist "%ProgramFiles%\7-Zip" set "PATH=%ProgramFiles%\7-Zip;!PATH!"
    if exist "%ProgramFiles%\qemu" set "PATH=%ProgramFiles%\qemu;!PATH!"
    if exist "%ProgramFiles%\Oracle\VirtualBox" set "PATH=%ProgramFiles%\Oracle\VirtualBox;!PATH!"
    if exist "%ProgramFiles%\Vagrant\bin" set "PATH=%ProgramFiles%\Vagrant\bin;!PATH!"
    if exist "C:\HashiCorp\Vagrant\bin" set "PATH=C:\HashiCorp\Vagrant\bin;!PATH!"
    if exist "%ProgramFiles%\Git\cmd" set "PATH=%ProgramFiles%\Git\cmd;!PATH!"
    if exist "%ProgramFiles%\LLVM\bin" set "PATH=%ProgramFiles%\LLVM\bin;!PATH!"
    if exist "%ProgramFiles%\Go\bin" set "PATH=%ProgramFiles%\Go\bin;!PATH!"
    if exist "%ProgramFiles%\dotnet" set "PATH=%ProgramFiles%\dotnet;!PATH!"
    if exist "%ProgramFiles%\Amazon\AWSCLIV2" set "PATH=%ProgramFiles%\Amazon\AWSCLIV2;!PATH!"
    if exist "%ProgramFiles%\Microsoft SDKs\Azure\CLI2\wbin" set "PATH=%ProgramFiles%\Microsoft SDKs\Azure\CLI2\wbin;!PATH!"
    if exist "%ProgramFiles(x86)%\Microsoft SDKs\Azure\CLI2\wbin" set "PATH=%ProgramFiles(x86)%\Microsoft SDKs\Azure\CLI2\wbin;!PATH!"
    if exist "%LOCALAPPDATA%\Google\Cloud SDK\google-cloud-sdk\bin" set "PATH=%LOCALAPPDATA%\Google\Cloud SDK\google-cloud-sdk\bin;!PATH!"
    if exist "%ProgramFiles(x86)%\Google\Cloud SDK\google-cloud-sdk\bin" set "PATH=%ProgramFiles(x86)%\Google\Cloud SDK\google-cloud-sdk\bin;!PATH!"
    if exist "%ProgramFiles%\Google\Cloud SDK\google-cloud-sdk\bin" set "PATH=%ProgramFiles%\Google\Cloud SDK\google-cloud-sdk\bin;!PATH!"
    if exist "%USERPROFILE%\.libscript\nodejs\latest" set "PATH=%USERPROFILE%\.libscript\nodejs\latest;!PATH!"
    if exist "%USERPROFILE%\.libscript\nodejs\default" set "PATH=%USERPROFILE%\.libscript\nodejs\default;!PATH!"
    if exist "C:\msys64\clangarm64\bin" set "PATH=C:\msys64\clangarm64\bin;!PATH!"
    if exist "C:\msys64\ucrt64\bin" set "PATH=C:\msys64\ucrt64\bin;!PATH!"
    if exist "C:\msys64\mingw64\bin" set "PATH=C:\msys64\mingw64\bin;!PATH!"
    if exist "C:\msys64\usr\bin" set "PATH=C:\msys64\usr\bin;!PATH!"
    if exist "C:\ProgramData\chocolatey\lib\elixir\tools\bin" set "PATH=C:\ProgramData\chocolatey\lib\elixir\tools\bin;!PATH!"
    for /d %%E in ("%ProgramFiles%\erl*") do (
        if exist "%%~fE\bin" set "PATH=%%~fE\bin;!PATH!"
    )
    for /d %%T in ("C:\tools\*") do (
        if exist "%%~fT\bin" (
            set "PATH=%%~fT\bin;!PATH!"
        ) else if exist "%%~fT" (
            set "PATH=%%~fT;!PATH!"
        )
    )
    if exist "%ProgramFiles%\CMake\bin" set "PATH=%ProgramFiles%\CMake\bin;!PATH!"
    if exist "%ProgramFiles%\nodejs" set "PATH=%ProgramFiles%\nodejs;!PATH!"
    for /d %%P in ("C:\Python*" "%ProgramFiles%\Python*" "%LOCALAPPDATA%\Programs\Python\Python*") do (
        if exist "%%~fP\Scripts" set "PATH=%%~fP\Scripts;!PATH!"
        if exist "%%~fP\python.exe" set "PATH=%%~fP;!PATH!"
    )
    if exist "%USERPROFILE%\.cargo\bin" set "PATH=%USERPROFILE%\.cargo\bin;!PATH!"
    for /d %%P in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\MartinStorsjo.LLVM-MinGW*\llvm-mingw*\bin") do (
        if exist "%%~fP" set "PATH=%%~fP;!PATH!"
    )
    set "STACK="
    if exist "!COMP_DIR!\test.cmd" (
        call "!COMP_DIR!\test.cmd"
        exit /b !errorlevel!
    )
    echo Error: test.cmd not found in !COMP_DIR! 1>&2
    exit /b 1
)

if /i "!ACTION!"=="uninstall" set "ACTION=remove"
if /i "!ACTION!"=="remove" (
    if exist "!COMP_DIR!\uninstall.cmd" (
        call "!COMP_DIR!\uninstall.cmd"
        exit /b !errorlevel!
    )
    if exist "!COMP_DIR!\uninstall_generic.cmd" (
        call "!COMP_DIR!\uninstall_generic.cmd"
        exit /b !errorlevel!
    )
    if exist "!INSTALLED_DIR!" (
        rmdir /s /q "!INSTALLED_DIR!" 2>nul
    )
    exit /b 0
)

set "_CC_ACT_TARGET=:default_action"
for %%S in (start stop restart status health logs up down install-service uninstall-service) do (
    if /i "!ACTION!"=="%%S" set "_CC_ACT_TARGET=:service_action"
)
goto !_CC_ACT_TARGET!

REM ## service_action
REM Routes service daemon verbs (start, stop, status, logs, install-service) to component scripts.
:service_action
for %%D in (start stop restart install-service uninstall-service) do (
    if /i "!ACTION!"=="%%D" (
        if exist "!COMP_DIR!\manifest.json" (
            findstr /I /C:"service-daemon" "!COMP_DIR!\manifest.json" >nul 2>&1
            if errorlevel 1 (
                echo [ERROR] Action '!ACTION!' requires capability 'service-daemon' ^(!PACKAGE_NAME! is not a service daemon^). >&2
                exit /b 1
            )
        )
    )
)
if exist "!COMP_DIR!\!ACTION!.cmd" (
    call "!COMP_DIR!\!ACTION!.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if exist "!COMP_DIR!\service.cmd" (
    call "!COMP_DIR!\service.cmd" "!ACTION!" "!PACKAGE_NAME!" "!VERSION!"
    exit /b !errorlevel!
)
if exist "!COMP_DIR!\setup.cmd" (
    call "!COMP_DIR!\setup.cmd" "!ACTION!" %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
exit /b 0

REM ## default_action
REM Routes download, install, setup, or custom verbs to component scripts.
:default_action
set "STACK="
if /i not "!ACTION!"=="install" if /i not "!ACTION!"=="setup" (
    if exist "!COMP_DIR!\!ACTION!.cmd" (
        call "!COMP_DIR!\!ACTION!.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
)
if exist "!COMP_DIR!\setup.cmd" (
    if "!IS_CLOUD_VERB!"=="1" (
        call "!COMP_DIR!\setup.cmd" !RAW_ARGS!
        exit /b !errorlevel!
    )
    call "!COMP_DIR!\setup.cmd" "!ACTION!" %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
echo Error: setup.cmd not found in !COMP_DIR! 1>&2
exit /b 1

REM ## show_help
REM Displays standardized CLI usage, supported versions, and schema options.
:show_help
echo Usage: cli.cmd [COMMAND] [PACKAGE_NAME] [VERSION] [OPTIONS]
echo.
echo Commands:
echo   download, install, ls, ls-remote, use, start, stop, restart, status, health,
echo   logs, install-service, uninstall-service, uninstall, test, env, which, run, exec
echo.
if exist "%MANIFEST_FILE%" (
    where jq >nul 2>&1
    if "!errorlevel!" equ "0" (
        for /f "delims=" %%A in ('jq -r --arg sep ": " --arg e "" "if .title and .description then .title + $sep + .description elif .title then .title elif .description then .description else $e end" "%MANIFEST_FILE%"') do (
            if not "%%A"=="" echo.  %%A
        )
        for /f "delims=" %%A in ('jq -r --arg p "Supported Versions: " --arg s ", " "if .versions then $p + (.versions | join($s)) else empty end" "%MANIFEST_FILE%"') do (
            if not "%%A"=="" echo.  %%A
        )
    )
)
echo.
echo Component Options:
where jq >nul 2>&1
if "!errorlevel!" equ "0" (
    if exist "%SCHEMA_FILE%" (
        jq -r --arg pfx "  --" --arg eq "=" --arg none "none" --arg e "" "(.properties // {}) | to_entries[] | $pfx + .key + $eq + ((.value.default // $none) | tostring) + ([9] | implode) + (.value.description // $e)" "%SCHEMA_FILE%" 2>nul
    )
    echo.
    echo Global Framework Flags:
    echo   --offline, -o       Use local cache only without network requests
    echo   --cache-dir=DIR     Override LIBSCRIPT_CACHE_DIR
    echo   --prefix=DIR        Override installation prefix
    echo   ^(See engine\schemas\base_vars.schema.json for all core LIBSCRIPT_* variables^)
) else (
    echo   ^(jq is required for dynamic options list^)
)
exit /b 0

REM ## libscript_Synchronize_Ingress
REM Delegates declarative .ingress proxy synchronization to _lib\networking\netctl\lib\ingress_sync.cmd.
:libscript_Synchronize_Ingress
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\networking\netctl\lib\ingress_sync.cmd" "%~1" "%~2" "%~3" "%~4"
exit /b !ERRORLEVEL!

REM ## libscript_Warmup_Ollama
REM Delegates Ollama model pre-warming to _lib\app-servers\ollama\warmup.cmd.
:libscript_Warmup_Ollama
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\app-servers\ollama\warmup.cmd" "%~1"
exit /b !ERRORLEVEL!

REM ## dispatch_synchronize_ingress
REM Runs :libscript_Synchronize_Ingress and exports NETCTL_PROXY_* to the caller scope.
:dispatch_synchronize_ingress
call :libscript_Synchronize_Ingress "%~2" "%~3" "%~4" "%~5"
endlocal & (
    set "NETCTL_PROXY_CONNECT_TIMEOUT=%NETCTL_PROXY_CONNECT_TIMEOUT%"
    set "NETCTL_PROXY_SEND_TIMEOUT=%NETCTL_PROXY_SEND_TIMEOUT%"
    set "NETCTL_PROXY_READ_TIMEOUT=%NETCTL_PROXY_READ_TIMEOUT%"
    set "NETCTL_PROXY_BUFFERING=%NETCTL_PROXY_BUFFERING%"
)
exit /b 0

REM ## dispatch_warmup_ollama
REM Runs :libscript_Warmup_Ollama and exports OLLAMA_KEEP_ALIVE and OLLAMA_NUM_GPU to the caller scope.
:dispatch_warmup_ollama
call :libscript_Warmup_Ollama "%~2"
endlocal & (
    set "OLLAMA_KEEP_ALIVE=%OLLAMA_KEEP_ALIVE%"
    set "OLLAMA_NUM_GPU=%OLLAMA_NUM_GPU%"
)
exit /b 0
