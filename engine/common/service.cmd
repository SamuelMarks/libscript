@echo off
REM # LibScript Service Management Module (Windows Batch)
REM ## Overview
REM This module provides operations to start, stop, and manage Windows SCM services (`sc.exe`, including
REM WinGet/Chocolatey native service units like `postgresql-x64-16`, `MySQL80`, `MariaDB`, `Redis`, `RabbitMQ`) as well as fallback background runner daemons.
REM ## Usage
REM ```batch call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" start <service_name> ```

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
if "!RECEIPT_FIELD_VALUE!"=="" set "RECEIPT_FIELD_VALUE="
if "!LIBSCRIPT_IMAGE_BUILD!"=="" set "LIBSCRIPT_IMAGE_BUILD="
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="
if "!LIBSCRIPT_DATA_DIR!"=="" set "LIBSCRIPT_DATA_DIR="
if "!LIBSCRIPT_INIT_SYSTEM!"=="" set "LIBSCRIPT_INIT_SYSTEM="
if "!INIT_SYSTEM!"=="" set "INIT_SYSTEM="
if "!LIBSCRIPT_FORCE_FALLBACK_DAEMON!"=="" set "LIBSCRIPT_FORCE_FALLBACK_DAEMON="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "_ACTION=%~1"
set "_SERVICE=%~2"
if "%_ACTION:~0,1%"==":" (
    set "_ACTION=%~2"
    set "_SERVICE=%~3"
)

if /i "%_ACTION%"=="up" set "_ACTION=start"
if /i "%_ACTION%"=="down" set "_ACTION=stop"
if /i "%_ACTION%"=="query" set "_ACTION=status"
if /i "%_ACTION%"=="reload-or-restart" set "_ACTION=reload"
if /i "%_ACTION%"=="remove" set "_ACTION=uninstall"
if /i "%_ACTION%"=="uninstall-service" set "_ACTION=uninstall"
if /i "%_ACTION%"=="daemon-reload" if "%_SERVICE%"=="" set "_SERVICE=system"

if "%_ACTION%"=="" (
    echo [ERROR] Usage: service.cmd ^<action^> ^<service_name^> >&2
    exit /b 1
)
if "%_SERVICE%"=="" (
    echo [ERROR] Usage: service.cmd ^<action^> ^<service_name^> >&2
    exit /b 1
)

call :libscript_service "%_ACTION%" "%_SERVICE%"
exit /b %ERRORLEVEL%

REM ## resolve_scm_unit
REM Resolves canonical or libscript_<comp> names to installed Windows SCM service names (receipt or SCM probe).
:resolve_scm_unit
set "_RSU_IN=%~1"
set "_RSU_BARE=!_RSU_IN:libscript_=!"
set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"
if exist "!VR_CMD!" (
    call "!VR_CMD!" :libscript_read_receipt_field "!_RSU_BARE!" "variant" >nul 2>&1
    if /i "!RECEIPT_FIELD_VALUE!"=="distro" (
        call "!VR_CMD!" :libscript_read_receipt_field "!_RSU_BARE!" "service_unit" >nul 2>&1
        if not "!RECEIPT_FIELD_VALUE!"=="" (
            set "_SVC_NAME=!RECEIPT_FIELD_VALUE!"
            exit /b 0
        )
    )
)
sc.exe query "!_RSU_IN!" >nul 2>&1
if not errorlevel 1 exit /b 0
if /i "!_RSU_BARE!"=="postgres" (
    for %%S in (postgresql-x64-17 postgresql-x64-16 postgresql-x64-15 postgresql) do (
        sc.exe query "%%S" >nul 2>&1
        if not errorlevel 1 ( set "_SVC_NAME=%%S" & exit /b 0 )
    )
)
if /i "!_RSU_BARE!"=="mysql" (
    for %%S in (MySQL84 MySQL80 MySQL) do (
        sc.exe query "%%S" >nul 2>&1
        if not errorlevel 1 ( set "_SVC_NAME=%%S" & exit /b 0 )
    )
)
if /i "!_RSU_BARE!"=="mariadb" (
    sc.exe query "MariaDB" >nul 2>&1
    if not errorlevel 1 ( set "_SVC_NAME=MariaDB" & exit /b 0 )
)
if /i "!_RSU_BARE!"=="redis" (
    for %%S in (Redis Memurai Valkey) do (
        sc.exe query "%%S" >nul 2>&1
        if not errorlevel 1 ( set "_SVC_NAME=%%S" & exit /b 0 )
    )
)
if /i "!_RSU_BARE!"=="valkey" (
    for %%S in (Valkey valkey-server Redis Memurai) do (
        sc.exe query "%%S" >nul 2>&1
        if not errorlevel 1 ( set "_SVC_NAME=%%S" & exit /b 0 )
    )
)
if /i "!_RSU_BARE!"=="rabbitmq" (
    sc.exe query "RabbitMQ" >nul 2>&1
    if not errorlevel 1 ( set "_SVC_NAME=RabbitMQ" & exit /b 0 )
)
if /i "!_RSU_BARE!"=="httpd" (
    for %%S in (Apache2.4 Apache2 Apache httpd) do (
        sc.exe query "%%S" >nul 2>&1
        if not errorlevel 1 ( set "_SVC_NAME=%%S" & exit /b 0 )
    )
)
if /i "!_RSU_BARE!"=="apache" (
    for %%S in (Apache2.4 Apache2 Apache httpd) do (
        sc.exe query "%%S" >nul 2>&1
        if not errorlevel 1 ( set "_SVC_NAME=%%S" & exit /b 0 )
    )
)
if /i "!_RSU_BARE!"=="apache2" (
    for %%S in (Apache2.4 Apache2 Apache httpd) do (
        sc.exe query "%%S" >nul 2>&1
        if not errorlevel 1 ( set "_SVC_NAME=%%S" & exit /b 0 )
    )
)
exit /b 0

REM ## _svc_is_running
REM Returns 0 if Windows SCM reports service (%~1) in the RUNNING state.
:_svc_is_running
sc.exe query "%~1" 2>nul | findstr /I /C:"RUNNING" >nul 2>&1
exit /b !errorlevel!

REM ## libscript_service
REM Executes Windows service management commands using sc.exe or fallback runner.
:libscript_service
set "_SVC_ACT=%~1"
set "_SVC_NAME=%~2"
if "%LIBSCRIPT_IMAGE_BUILD%"=="1" (
    echo [INFO] [SYSROOT] Deferring live service action '!_SVC_ACT!' for '!_SVC_NAME!' during offline image synthesis.
    exit /b 0
)
if defined LIBSCRIPT_TARGET_SYSROOT if not "!LIBSCRIPT_TARGET_SYSROOT!"=="/" if not "!LIBSCRIPT_TARGET_SYSROOT!"=="\" (
    echo [INFO] [SYSROOT] Deferring live service action '!_SVC_ACT!' for '!_SVC_NAME!' during offline image synthesis.
    exit /b 0
)
call :resolve_scm_unit "!_SVC_NAME!"
set "_DATA_BASE=!_LS_TMP!\data"
if defined LIBSCRIPT_DATA_DIR set "_DATA_BASE=!LIBSCRIPT_DATA_DIR!"
set "_SVC_DIR=!_DATA_BASE!\!_SVC_NAME!"
set "_PID_FILE=!_SVC_DIR!\service.pid"
set "_RUN_FILE=!_SVC_DIR!\run_!_SVC_NAME!.cmd"
set "_LOG_FILE=!_SVC_DIR!\service.log"

set "_INIT_SYS=%LIBSCRIPT_INIT_SYSTEM%"
if "!_INIT_SYS!"=="" set "_INIT_SYS=%INIT_SYSTEM%"
if "%LIBSCRIPT_FORCE_FALLBACK_DAEMON%"=="1" set "_INIT_SYS=fallback"

if /i "!_INIT_SYS!"=="fallback" (
    call :fallback_service
    exit /b !ERRORLEVEL!
)
if /i "!_INIT_SYS!"=="none" (
    call :fallback_service
    exit /b !ERRORLEVEL!
)

if /i "%_SVC_ACT%"=="start" (
    sc.exe query "!_SVC_NAME!" >nul 2>&1
    if not errorlevel 1 (
        sc.exe start "!_SVC_NAME!"
        exit /b !ERRORLEVEL!
    )
    call :fallback_service
    exit /b !ERRORLEVEL!
)
if /i "%_SVC_ACT%"=="stop" (
    sc.exe query "!_SVC_NAME!" >nul 2>&1
    if not errorlevel 1 (
        sc.exe stop "!_SVC_NAME!"
        exit /b !ERRORLEVEL!
    )
    call :fallback_service
    exit /b !ERRORLEVEL!
)
if /i "%_SVC_ACT%"=="restart" (
    sc.exe query "!_SVC_NAME!" >nul 2>&1
    if not errorlevel 1 (
        sc.exe stop "!_SVC_NAME!" >nul 2>&1
        timeout /t 2 /nobreak >nul 2>&1
        sc.exe start "!_SVC_NAME!"
        exit /b !ERRORLEVEL!
    )
    call :fallback_service
    exit /b !ERRORLEVEL!
)
if /i "%_SVC_ACT%"=="reload" (
    sc.exe query "!_SVC_NAME!" >nul 2>&1
    if not errorlevel 1 (
        sc.exe stop "!_SVC_NAME!" >nul 2>&1
        timeout /t 1 /nobreak >nul 2>&1
        sc.exe start "!_SVC_NAME!"
        exit /b !ERRORLEVEL!
    )
    call :fallback_service
    exit /b !ERRORLEVEL!
)
if /i "%_SVC_ACT%"=="daemon-reload" (
    exit /b 0
)
if /i "%_SVC_ACT%"=="status" (
    sc.exe query "!_SVC_NAME!" >nul 2>&1
    if not errorlevel 1 (
        sc.exe query "!_SVC_NAME!"
        exit /b !ERRORLEVEL!
    )
    call :fallback_service
    exit /b !ERRORLEVEL!
)
if /i "%_SVC_ACT%"=="is-active" (
    call :_svc_is_running "!_SVC_NAME!"
    if not errorlevel 1 exit /b 0
    if exist "!_PID_FILE!" exit /b 0
    exit /b 1
)
if /i "%_SVC_ACT%"=="enable" (
    sc.exe config "!_SVC_NAME!" start= auto >nul 2>&1
    exit /b 0
)
if /i "%_SVC_ACT%"=="disable" (
    sc.exe config "!_SVC_NAME!" start= disabled >nul 2>&1
    exit /b 0
)
if /i "%_SVC_ACT%"=="uninstall" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" uninstall "!_SVC_NAME!"
    exit /b !ERRORLEVEL!
)
if /i "%_SVC_ACT%"=="health" (
    call :_svc_is_running "!_SVC_NAME!"
    if not errorlevel 1 exit /b 0
    if exist "!_PID_FILE!" exit /b 0
    exit /b 1
)
if /i "%_SVC_ACT%"=="logs" (
    if exist "!_LOG_FILE!" (
        type "!_LOG_FILE!"
        exit /b 0
    )
    echo [WARN] Logs not natively supported via sc.exe for !_SVC_NAME!
    exit /b 0
)
echo [ERROR] Unknown service action: %_SVC_ACT% >&2
exit /b 1

REM ## fallback_service
REM Manages background runner processes using PID markers when sc.exe is not used.
:fallback_service
if /i "%_SVC_ACT%"=="start" (
    if exist "!_RUN_FILE!" (
        start "!_SVC_NAME!" /B cmd.exe /v:on /c "!_RUN_FILE!" <nul
        echo running > "!_PID_FILE!"
        exit /b 0
    )
    exit /b 0
)
if /i "%_SVC_ACT%"=="stop" (
    taskkill /fi "WINDOWTITLE eq !_SVC_NAME!" /f >nul 2>&1
    if exist "!_PID_FILE!" del /f /q "!_PID_FILE!" >nul 2>&1
    exit /b 0
)
if /i "%_SVC_ACT%"=="restart" (
    taskkill /fi "WINDOWTITLE eq !_SVC_NAME!" /f >nul 2>&1
    if exist "!_PID_FILE!" del /f /q "!_PID_FILE!" >nul 2>&1
    if exist "!_RUN_FILE!" (
        start "!_SVC_NAME!" /B cmd.exe /v:on /c "!_RUN_FILE!" <nul
        echo running > "!_PID_FILE!"
    )
    exit /b 0
)
if /i "%_SVC_ACT%"=="reload" (
    taskkill /fi "WINDOWTITLE eq !_SVC_NAME!" /f >nul 2>&1
    if exist "!_PID_FILE!" del /f /q "!_PID_FILE!" >nul 2>&1
    if exist "!_RUN_FILE!" (
        start "!_SVC_NAME!" /B cmd.exe /v:on /c "!_RUN_FILE!" <nul
        echo running > "!_PID_FILE!"
    )
    exit /b 0
)
if /i "%_SVC_ACT%"=="daemon-reload" (
    exit /b 0
)
if /i "%_SVC_ACT%"=="is-active" (
    if exist "!_PID_FILE!" exit /b 0
    exit /b 1
)
if /i "%_SVC_ACT%"=="status" (
    if exist "!_PID_FILE!" (
        echo [RUNNING] !_SVC_NAME!
        exit /b 0
    )
    echo [STOPPED] !_SVC_NAME!
    exit /b 1
)
if /i "%_SVC_ACT%"=="uninstall" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" uninstall "!_SVC_NAME!"
    exit /b !ERRORLEVEL!
)
if /i "%_SVC_ACT%"=="logs" (
    if exist "!_LOG_FILE!" type "!_LOG_FILE!"
    exit /b 0
)
exit /b 0
