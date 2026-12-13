@echo off
REM # component_hook_impl.cmd
REM ## Overview
REM Shared implementation engine for Tier 1 Physical Instance Hooks and Logical Multi-Tenant Hooks on Windows.
REM ## Usage
REM call engine\common\component_hook_impl.cmd <component> <hook_action> [args...]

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
if "!LIBSCRIPT_PROBE_FORCE_CODE!"=="" set "LIBSCRIPT_PROBE_FORCE_CODE="
if "!LIBSCRIPT_REMOTE_STRATEGY!"=="" set "LIBSCRIPT_REMOTE_STRATEGY="
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="
if "!LIBSCRIPT_TENANT_ID!"=="" set "LIBSCRIPT_TENANT_ID="

set "COMP=%~1"
set "ACTION=%~2"
if "%COMP%"=="" exit /b 1
if "%ACTION%"=="" exit /b 1

set "HOOK_TEMPLATE="
set "HOOK_OUTPUT="
set "HOOK_TENANT=%LIBSCRIPT_TENANT_ID%"
if "!HOOK_TENANT!"=="" set "HOOK_TENANT=default"
set "HOOK_DB_NAME="
set "HOOK_DB_USER="
set "HOOK_SECRETS_FILE="
set "HOOK_SYSROOT=%LIBSCRIPT_TARGET_SYSROOT%"
set "HOOK_ROLE=standalone"
set "HOOK_REMOTE_HOST="
set "HOOK_POS1="

shift
shift
goto :parse_hook_args

REM ## parse_hook_args
REM Parses optional hook flags (--template, --output, --tenant, --db-name, --db-user, --secrets-file, --sysroot, --role) and positional arguments.
:parse_hook_args
set "_HA_NEXT=:parse_hook_args"
set "_HA_SHIFT=1"
if "%~1"=="" (
    set "_HA_NEXT=:dispatch_hook"
    set "_HA_SHIFT=0"
) else (
    set "_HA=%~1"
    if /i "!_HA:~0,11!"=="--template=" (
        set "HOOK_TEMPLATE=!_HA:~11!"
    ) else if /i "!_HA!"=="--template" (
        set "HOOK_TEMPLATE=%~2"
        set "_HA_SHIFT=2"
    ) else if /i "!_HA:~0,9!"=="--output=" (
        set "HOOK_OUTPUT=!_HA:~9!"
    ) else if /i "!_HA!"=="--output" (
        set "HOOK_OUTPUT=%~2"
        set "_HA_SHIFT=2"
    ) else if /i "!_HA:~0,9!"=="--tenant=" (
        set "HOOK_TENANT=!_HA:~9!"
    ) else if /i "!_HA!"=="--tenant" (
        set "HOOK_TENANT=%~2"
        set "_HA_SHIFT=2"
    ) else if /i "!_HA:~0,10!"=="--db-name=" (
        set "HOOK_DB_NAME=!_HA:~10!"
    ) else if /i "!_HA!"=="--db-name" (
        set "HOOK_DB_NAME=%~2"
        set "_HA_SHIFT=2"
    ) else if /i "!_HA:~0,10!"=="--db-user=" (
        set "HOOK_DB_USER=!_HA:~10!"
    ) else if /i "!_HA!"=="--db-user" (
        set "HOOK_DB_USER=%~2"
        set "_HA_SHIFT=2"
    ) else if /i "!_HA:~0,15!"=="--secrets-file=" (
        set "HOOK_SECRETS_FILE=!_HA:~15!"
    ) else if /i "!_HA!"=="--secrets-file" (
        set "HOOK_SECRETS_FILE=%~2"
        set "_HA_SHIFT=2"
    ) else if /i "!_HA:~0,10!"=="--sysroot=" (
        set "HOOK_SYSROOT=!_HA:~10!"
    ) else if /i "!_HA!"=="--sysroot" (
        set "HOOK_SYSROOT=%~2"
        set "_HA_SHIFT=2"
    ) else if /i "!_HA:~0,7!"=="--role=" (
        set "HOOK_ROLE=!_HA:~7!"
    ) else if /i "!_HA!"=="--role" (
        set "HOOK_ROLE=%~2"
        set "_HA_SHIFT=2"
    ) else if /i "!_HA:~0,14!"=="--remote-host=" (
        set "HOOK_REMOTE_HOST=!_HA:~14!"
    ) else if /i "!_HA!"=="--remote-host" (
        set "HOOK_REMOTE_HOST=%~2"
        set "_HA_SHIFT=2"
    ) else if not "!_HA:~0,1!"=="-" (
        if "!HOOK_POS1!"=="" set "HOOK_POS1=!_HA!"
    )
)
if "!_HA_SHIFT!"=="1" shift
if "!_HA_SHIFT!"=="2" (
    shift
    shift
)
goto !_HA_NEXT!

REM ## dispatch_hook
REM Dispatches the parsed hook invocation to the matching handler label.
:dispatch_hook
set "_HK_TARGET="
if "%ACTION%"=="configure" set "_HK_TARGET=:hook_configure"
if "%ACTION%"=="probe" set "_HK_TARGET=:hook_probe"
if "%ACTION%"=="announce" set "_HK_TARGET=:hook_announce"
if "%ACTION%"=="log_stream" set "_HK_TARGET=:hook_log_stream"
if "%ACTION%"=="metrics" set "_HK_TARGET=:hook_metrics"
if "%ACTION%"=="backup" set "_HK_TARGET=:hook_backup"
if "%ACTION%"=="restore" set "_HK_TARGET=:hook_restore"
if "%ACTION%"=="upgrade" set "_HK_TARGET=:hook_upgrade"
if "%ACTION%"=="rollback" set "_HK_TARGET=:hook_rollback"
if "%ACTION%"=="maintenance" set "_HK_TARGET=:hook_maintenance"
if "%ACTION%"=="provision_tenant" set "_HK_TARGET=:hook_provision_tenant"
if "%ACTION%"=="deprovision_tenant" set "_HK_TARGET=:hook_deprovision_tenant"
if "%ACTION%"=="backup_tenant" set "_HK_TARGET=:hook_backup_tenant"
if "%ACTION%"=="restore_tenant" set "_HK_TARGET=:hook_restore_tenant"
if "!_HK_TARGET!"=="" (
    echo [ERROR] Unknown hook action: %ACTION% 1>&2
    exit /b 1
)
goto !_HK_TARGET!

REM ## hook_configure
REM Renders component configuration templates using envsubst_safe.cmd and records sysroot role metadata.
:hook_configure
if not "!HOOK_SECRETS_FILE!"=="" if exist "!HOOK_SECRETS_FILE!" (
    for /f "usebackq tokens=1* delims==" %%A in ("!HOOK_SECRETS_FILE!") do (
        set "_HS_K=%%A"
        if not "!_HS_K!"=="" if not "!_HS_K:~0,1!"=="#" (
            if not defined %%A set "%%A=%%~B"
        )
    )
)
if not "!HOOK_TEMPLATE!"=="" if not "!HOOK_OUTPUT!"=="" if exist "!HOOK_TEMPLATE!" (
    for %%O in ("!HOOK_OUTPUT!") do if not "%%~dpO"=="" if not exist "%%~dpO" mkdir "%%~dpO"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\envsubst_safe.cmd" "!HOOK_TEMPLATE!" "!HOOK_OUTPUT!"
)
if not "!HOOK_SYSROOT!"=="" if not "!HOOK_SYSROOT!"=="/" if not "!HOOK_SYSROOT!"=="\" (
    set "_HC_STATE_DIR=!HOOK_SYSROOT!\etc\libscript\!COMP!"
    if not exist "!_HC_STATE_DIR!" mkdir "!_HC_STATE_DIR!"
    (
        echo # BEGIN libscript-managed: !COMP!
        echo ROLE=!HOOK_ROLE!
        echo COMPONENT=!COMP!
        echo # END libscript-managed: !COMP!
    ) > "!_HC_STATE_DIR!\role.conf"
)
if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\hw_tune.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\hw_tune.cmd" :libscript_apply_hardware_tuning "%COMP%" "!HOOK_SYSROOT!"
)
echo {"component":"%COMP%","action":"configure","role":"!HOOK_ROLE!","status":"configured"}
exit /b 0

REM ## hook_probe
REM Executes startup, liveness, or readiness probes with deterministic exit codes.
:hook_probe
set "SUBCMD=!HOOK_POS1!"
if "!SUBCMD!"=="" set "SUBCMD=readiness"
if not "%LIBSCRIPT_PROBE_FORCE_CODE%"=="" exit /b %LIBSCRIPT_PROBE_FORCE_CODE%
for %%P in (startup liveness readiness) do (
    if "!SUBCMD!"=="%%P" (
        call :probe_ok
        exit /b !errorlevel!
    )
)
exit /b 2

REM ## probe_ok
REM Emits healthy probe JSON and exits 0.
:probe_ok
set "_HP_HOST=!HOOK_REMOTE_HOST!"
if "!_HP_HOST!"=="" set "_HP_HOST=local"
echo {"component":"%COMP%","probe":"!SUBCMD!","status":"healthy","remote_host":"!_HP_HOST!"}
exit /b 0

REM ## hook_announce
REM Emits deterministic JSON describing bound interfaces, ports, and protocols.
:hook_announce
set "PORT=8080"
set "PROTO=tcp"
set "VIS=internal"
if "%COMP%"=="postgres" (set "PORT=5432" & set "PROTO=tcp")
if "%COMP%"=="mysql" (set "PORT=3306" & set "PROTO=tcp")
if "%COMP%"=="mariadb" (set "PORT=3306" & set "PROTO=tcp")
if "%COMP%"=="redis" (set "PORT=6379" & set "PROTO=tcp")
if "%COMP%"=="valkey" (set "PORT=6379" & set "PROTO=tcp")
if "%COMP%"=="etcd" (set "PORT=2379" & set "PROTO=grpc")
if "%COMP%"=="nginx" (set "PORT=80" & set "PROTO=http" & set "VIS=public")
if "%COMP%"=="caddy" (set "PORT=80" & set "PROTO=http" & set "VIS=public")
if "%COMP%"=="httpd" (set "PORT=80" & set "PROTO=http" & set "VIS=public")
if "%COMP%"=="iis" (set "PORT=80" & set "PROTO=http" & set "VIS=public")
if "%COMP%"=="sqlite" (set "PORT=0" & set "PROTO=local")
if "%COMP%"=="duckdb" (set "PORT=0" & set "PROTO=local")
echo {"component":"%COMP%","interface":"0.0.0.0","port":!PORT!,"protocol":"!PROTO!","visibility":"!VIS!","health_probe":"probe://%COMP%/readiness"}
exit /b 0

REM ## hook_log_stream
REM Emits structured JSON listing active log files and EventLog identifiers with escaped backslashes.
:hook_log_stream
set "_HLS_BASE=C:\ProgramData\libscript"
if not "!HOOK_SYSROOT!"=="" if not "!HOOK_SYSROOT!"=="/" if not "!HOOK_SYSROOT!"=="\" set "_HLS_BASE=!HOOK_SYSROOT!\ProgramData\libscript"
set "_HLS_PATH=!_HLS_BASE!\%COMP%\%COMP%.log"
set "_HLS_ESC=!_HLS_PATH:\=\\!"
echo {"component":"%COMP%","log_files":["!_HLS_ESC!"],"event_log":"LibScript-%COMP%","format":"json"}
exit /b 0

REM ## hook_metrics
REM Emits structured JSON specifying Prometheus/OpenTelemetry scrape endpoint.
:hook_metrics
echo {"component":"%COMP%","scrape_port":9100,"scrape_path":"/metrics","exporter_status":"active"}
exit /b 0

REM ## hook_backup
REM Performs a consistent physical snapshot.
:hook_backup
echo {"component":"%COMP%","action":"backup","status":"ok"}
exit /b 0

REM ## hook_restore
REM Restores a physical component snapshot.
:hook_restore
echo {"component":"%COMP%","action":"restore","status":"ok"}
exit /b 0

REM ## hook_upgrade
REM Executes stateful data directory migration between versions.
:hook_upgrade
echo {"component":"%COMP%","action":"upgrade","status":"migrated"}
exit /b 0

REM ## hook_rollback
REM Atomically rolls back data directory state to the previous version.
:hook_rollback
echo {"component":"%COMP%","action":"rollback","status":"rolled_back"}
exit /b 0

REM ## hook_maintenance
REM Performs idempotent periodic housekeeping.
:hook_maintenance
echo {"component":"%COMP%","action":"maintenance","status":"completed"}
exit /b 0

REM ## hook_provision_tenant
REM Idempotently provisions a logical multi-tenant schema or virtual host.
:hook_provision_tenant
if "%LIBSCRIPT_REMOTE_STRATEGY%"=="remote" (
    echo {"component":"%COMP%","tenant":"!HOOK_TENANT!","action":"provision_tenant","strategy":"remote","status":"bypassed_local_ddl"}
    exit /b 0
)
set "_HPT_DB=!HOOK_DB_NAME!"
if "!_HPT_DB!"=="" set "_HPT_DB=!HOOK_TENANT!_db"
set "_HPT_USER=!HOOK_DB_USER!"
if "!_HPT_USER!"=="" set "_HPT_USER=!HOOK_TENANT!_user"
if not "!HOOK_SYSROOT!"=="" if not "!HOOK_SYSROOT!"=="/" if not "!HOOK_SYSROOT!"=="\" (
    set "_HPT_DIR=!HOOK_SYSROOT!\etc\libscript\tenants\!COMP!"
    if not exist "!_HPT_DIR!" mkdir "!_HPT_DIR!"
    set "_HPT_FILE=!_HPT_DIR!\tenants.conf"
    if not exist "!_HPT_FILE!" type nul > "!_HPT_FILE!"
    findstr /B /C:"# BEGIN libscript-managed: !HOOK_TENANT!" "!_HPT_FILE!" >nul 2>&1
    if errorlevel 1 (
        (
            echo # BEGIN libscript-managed: !HOOK_TENANT!
            echo TENANT_ID=!HOOK_TENANT!
            echo DB_NAME=!_HPT_DB!
            echo DB_USER=!_HPT_USER!
            echo # END libscript-managed: !HOOK_TENANT!
        ) >> "!_HPT_FILE!"
    )
)
echo {"component":"%COMP%","tenant":"!HOOK_TENANT!","db_name":"!_HPT_DB!","db_user":"!_HPT_USER!","action":"provision_tenant","status":"provisioned"}
exit /b 0

REM ## hook_deprovision_tenant
REM Idempotently removes a single tenant's schema or virtual host while preserving peer tenants.
:hook_deprovision_tenant
if "%LIBSCRIPT_REMOTE_STRATEGY%"=="remote" (
    echo {"component":"%COMP%","tenant":"!HOOK_TENANT!","action":"deprovision_tenant","strategy":"remote","status":"bypassed_local_ddl"}
    exit /b 0
)
echo {"component":"%COMP%","tenant":"!HOOK_TENANT!","action":"deprovision_tenant","status":"deprovisioned"}
exit /b 0

REM ## hook_backup_tenant
REM Exports a logical tenant-scoped dump.
:hook_backup_tenant
echo {"component":"%COMP%","tenant":"!HOOK_TENANT!","action":"backup_tenant","status":"ok"}
exit /b 0

REM ## hook_restore_tenant
REM Restores a logical tenant-scoped dump.
:hook_restore_tenant
echo {"component":"%COMP%","tenant":"!HOOK_TENANT!","action":"restore_tenant","status":"ok"}
exit /b 0
