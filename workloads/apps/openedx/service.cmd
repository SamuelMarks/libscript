@echo off
REM # service.cmd
REM ## Overview
REM Service lifecycle manager for the Open edX stack on Windows. Controls starting, stopping, restarting, and status monitoring of LMS, Studio CMS, and supporting stack infrastructure.
REM ## Usage
REM call service.cmd start call service.cmd stop call service.cmd restart call service.cmd status call service.cmd lms call service.cmd studio call service.cmd help ## Exit Codes 0 - Success 1 - Error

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
set "SVC_SCRIPT_DIR=!SCRIPT_DIR!"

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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
if "!RUN_CADDY!"=="" set "RUN_CADDY="


if "!OPENEDX_INSTALL_DIR!"=="" (
    if exist "%ProgramData%\OpenEdX\install_dir.txt" (
        set /p OPENEDX_INSTALL_DIR=<"%ProgramData%\OpenEdX\install_dir.txt"
    ) else if defined LIBSCRIPT_HOME (
        set "OPENEDX_INSTALL_DIR=%LIBSCRIPT_HOME%\openedx"
    ) else (
        set "OPENEDX_INSTALL_DIR=%USERPROFILE%\.libscript\openedx"
    )
)
if defined OPENEDX_INSTALL_DIR (
    if "!OPENEDX_INSTALL_DIR:~-1!"==" " set "OPENEDX_INSTALL_DIR=!OPENEDX_INSTALL_DIR:~0,-1!"
    if defined OPENEDX_INSTALL_DIR if "!OPENEDX_INSTALL_DIR:~-1!"=="\" set "OPENEDX_INSTALL_DIR=!OPENEDX_INSTALL_DIR:~0,-1!"
)

set "RUN_DIR=!OPENEDX_INSTALL_DIR!\run"
set "LOG_DIR=!OPENEDX_INSTALL_DIR!\logs"
if not exist "!RUN_DIR!" mkdir "!RUN_DIR!" 2>nul
if not exist "!LOG_DIR!" mkdir "!LOG_DIR!" 2>nul

set "LMS_PID_FILE=!RUN_DIR!\lms.pid"
set "CMS_PID_FILE=!RUN_DIR!\cms.pid"
if "%OPENEDX_LMS_PORT%"=="" set "OPENEDX_LMS_PORT=8000"
if "%OPENEDX_CMS_PORT%"=="" set "OPENEDX_CMS_PORT=8001"

set "ACTION=%~1"
if "!ACTION!"=="" set "ACTION=status"
if /I "!ACTION!"=="help" (call :show_help & exit /b !errorlevel!)
if /I "!ACTION!"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "!ACTION!"=="-h" (call :show_help & exit /b !errorlevel!)
if /I "!ACTION!"=="/?" (call :show_help & exit /b !errorlevel!)

if /I "!ACTION!"=="start" (call :do_start & exit /b !errorlevel!)
if /I "!ACTION!"=="stop" (call :do_stop & exit /b !errorlevel!)
if /I "!ACTION!"=="restart" (call :do_restart & exit /b !errorlevel!)
if /I "!ACTION!"=="status" (call :do_status & exit /b !errorlevel!)
if /I "!ACTION!"=="install-service" (call :do_install_service & exit /b !errorlevel!)
if /I "!ACTION!"=="uninstall-service" (call :do_uninstall_service & exit /b !errorlevel!)
if /I "!ACTION!"=="lms" (call :do_lms & exit /b !errorlevel!)
if /I "!ACTION!"=="studio" (call :do_studio & exit /b !errorlevel!)
if /I "!ACTION!"=="cms" (call :do_studio & exit /b !errorlevel!)

echo [ERROR] Unknown subcommand: !ACTION! >&2
call :show_help
exit /b !errorlevel!

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo Open edX Service Manager (Windows)
echo.
echo Usage: %~nx0 ^<subcommand^>
echo.
echo Subcommands:
echo   start     Start LMS, Studio, and worker background services
echo   stop      Stop all running Open edX services
echo   restart   Restart all Open edX services
echo   status    Display health and listening status of all services
echo   lms       Check LMS status or launch in browser
echo   studio    Check Studio status or launch in browser
echo   help, -h  Show this help text
exit /b 0

REM ## do_start
REM Starts the managed application services.
:do_start
echo [INFO] Starting Open edX platform services...

REM Start LMS
powershell -NoProfile -Command "try { $c = [System.Net.Sockets.TcpClient]::new('127.0.0.1', %OPENEDX_LMS_PORT%); $c.Close(); exit 0 } catch { exit 1 }"
if "%ERRORLEVEL%"=="0" (
    echo [INFO] Open edX LMS is already listening on port %OPENEDX_LMS_PORT%
) else (
    echo [INFO] Launching Open edX LMS and Studio CMS on ports %OPENEDX_LMS_PORT% and %OPENEDX_CMS_PORT%...
    set "LMS_LAUNCHED=0"
    if exist "!SVC_SCRIPT_DIR!\service_worker.ps1" (
        powershell.exe -NoProfile -ExecutionPolicy Bypass -File "!SVC_SCRIPT_DIR!\service_worker.ps1" start !OPENEDX_LMS_PORT! !OPENEDX_CMS_PORT!
        set "LMS_LAUNCHED=1"
    ) else if exist "!OPENEDX_INSTALL_DIR!\.venv\Scripts\waitress-serve.exe" (
        if exist "!OPENEDX_INSTALL_DIR!\codebase" (
            cd /D "!OPENEDX_INSTALL_DIR!\codebase"
            REM wincheck disable=CMD2013
            set "PYTHONPATH=!OPENEDX_INSTALL_DIR!\codebase"
            REM wincheck disable=CMD2013
            set "LMS_CFG=!OPENEDX_INSTALL_DIR!\config\lms.yml"
            REM wincheck disable=CMD2013
            set "CMS_CFG=!OPENEDX_INSTALL_DIR!\config\cms.yml"
            REM wincheck disable=CMD2013
            set "REVISION_CFG=!OPENEDX_INSTALL_DIR!\config\revisions.yml"
            REM wincheck disable=CMD2013
            set "STATIC_ROOT_LMS=!OPENEDX_INSTALL_DIR!\staticfiles"
            REM wincheck disable=CMD2013
            set "STATIC_ROOT_CMS=!OPENEDX_INSTALL_DIR!\staticfiles\studio"
            powershell -WindowStyle Hidden -Command "Start-Process '!OPENEDX_INSTALL_DIR!\.venv\Scripts\waitress-serve.exe' -ArgumentList '--listen=0.0.0.0:!OPENEDX_LMS_PORT! --threads=8 --channel-timeout=300 --max-request-header-size=32768 --max-request-body-size=2147483648 lms.wsgi:application' -RedirectStandardOutput '!LOG_DIR!\lms.log' -RedirectStandardError '!LOG_DIR!\lms_err.log' -WindowStyle Hidden"
            set "LMS_LAUNCHED=1"
        )
    )
    if "!LMS_LAUNCHED!"=="0" (
        echo [ERROR] Genuine Open edX codebase or waitress not found for LMS. >&2
        exit /b 1
    )
)

REM Start Caddy Reverse Proxy if enabled and Caddyfile exists
if /I "!RUN_CADDY!"=="true" if exist "!OPENEDX_INSTALL_DIR!\config\Caddyfile" (
    where caddy >nul 2>&1
    if not errorlevel 1 (
        powershell -WindowStyle Hidden -Command "Start-Process -FilePath 'caddy' -ArgumentList @('run', '--config', '!OPENEDX_INSTALL_DIR!\config\Caddyfile') -WindowStyle Hidden" 2>nul
    )
)

REM Start Workers
if exist "!SVC_SCRIPT_DIR!\workers.cmd" call "!SVC_SCRIPT_DIR!\workers.cmd" start

echo [INFO] Waiting for LMS and CMS to become responsive...
powershell -NoProfile -Command "$ports = @(%OPENEDX_LMS_PORT%, %OPENEDX_CMS_PORT%); $timeout = 30; $sw = [System.Diagnostics.Stopwatch]::StartNew(); while ($sw.Elapsed.TotalSeconds -lt $timeout) { $allUp = $true; foreach ($p in $ports) { try { $c = [System.Net.Sockets.TcpClient]::new('127.0.0.1', $p); $c.Close() } catch { $allUp = $false } }; if ($allUp) { Write-Host '[PASS] Open edX platform services started and listening.'; exit 0 }; Start-Sleep -Seconds 2 }; Write-Error '[ERROR] Timeout waiting for Open edX services to start listening.'; exit 1"
if "%ERRORLEVEL%" neq "0" (
    echo [ERROR] Services failed to start properly. Check logs. >&2
    exit /b 1
)

exit /b 0

REM ## do_stop
REM Stops the managed application services.
:do_stop
echo [INFO] Stopping Open edX platform services...

REM Stop workers
if exist "!SCRIPT_DIR!\workers.cmd" call "!SCRIPT_DIR!\workers.cmd" stop

REM Terminate background python waitress WSGI listeners on ports if tracked
if exist "!SCRIPT_DIR!\service_worker.ps1" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "!SCRIPT_DIR!\service_worker.ps1" stop %OPENEDX_LMS_PORT% %OPENEDX_CMS_PORT%
)
powershell -NoProfile -Command "Get-NetTCPConnection -LocalPort %OPENEDX_LMS_PORT%, %OPENEDX_CMS_PORT% -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue }"

if exist "%LMS_PID_FILE%" del /f /q "%LMS_PID_FILE%" 2>nul
if exist "%CMS_PID_FILE%" del /f /q "%CMS_PID_FILE%" 2>nul
echo [PASS] Open edX platform services stopped.
exit /b 0

REM ## do_restart
REM Restarts the managed application services.
:do_restart
call :do_stop
call :do_start
exit /b 0

REM ## do_status
REM Queries and displays the operational status of the managed services.
:do_status
echo ======================================================
echo              Open edX Platform Status (Windows)
echo ======================================================
powershell -NoProfile -Command "$ports = @{ 'LMS Portal' = %OPENEDX_LMS_PORT%; 'Studio CMS' = %OPENEDX_CMS_PORT%; 'MySQL' = 3306; 'Redis' = 6379; 'MongoDB' = 27017; 'Meilisearch' = 7700 }; foreach ($k in $ports.Keys) { $p = $ports[$k]; try { $c = [System.Net.Sockets.TcpClient]::new('127.0.0.1', $p); $c.Close(); Write-Host ('  ' + $k.PadRight(20) + ' (Port ' + $p + '): [RUNNING]') } catch { Write-Host ('  ' + $k.PadRight(20) + ' (Port ' + $p + '): [STOPPED]') } }"
if exist "!SCRIPT_DIR!\workers.cmd" call "!SCRIPT_DIR!\workers.cmd" status
echo ======================================================
exit /b 0

REM ## do_lms
REM Starts or manages the Open edX LMS (Learning Management System) service.
:do_lms
call :do_status
start http://localhost:%OPENEDX_LMS_PORT%
exit /b 0

REM ## do_studio
REM Starts or manages the Open edX Studio (CMS) service.
:do_studio
call :do_status
start http://localhost:%OPENEDX_CMS_PORT%
exit /b 0

REM ## do_install_service
REM Registers and enables the Open edX Windows background services.
:do_install_service
echo [INFO] Installing Open edX native services...

call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" "openedx-lms" "%OPENEDX_INSTALL_DIR%\.venv\Scripts\waitress-serve.exe --listen=0.0.0.0:%OPENEDX_LMS_PORT% --threads=8 --channel-timeout=300 --max-request-header-size=32768 --max-request-body-size=2147483648 lms.wsgi:application" "%OPENEDX_INSTALL_DIR%\codebase" "Open edX LMS Service" "%LOG_DIR%\lms-stdout.log"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --override "openedx-lms" "PYTHONPATH=%OPENEDX_INSTALL_DIR%\codebase" "SERVICE_VARIANT=lms" "DJANGO_SETTINGS_MODULE=lms.envs.production" "LMS_CFG=%OPENEDX_INSTALL_DIR%\config\lms.yml" "REVISION_CFG=%OPENEDX_INSTALL_DIR%\config\revisions.yml" "STATIC_ROOT_LMS=%OPENEDX_INSTALL_DIR%\staticfiles"

call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" "openedx-cms" "%OPENEDX_INSTALL_DIR%\.venv\Scripts\waitress-serve.exe --listen=0.0.0.0:%OPENEDX_CMS_PORT% --threads=8 --channel-timeout=300 --max-request-header-size=32768 --max-request-body-size=2147483648 cms.wsgi:application" "%OPENEDX_INSTALL_DIR%\codebase" "Open edX Studio CMS Service" "%LOG_DIR%\cms-stdout.log"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --override "openedx-cms" "PYTHONPATH=%OPENEDX_INSTALL_DIR%\codebase" "SERVICE_VARIANT=cms" "DJANGO_SETTINGS_MODULE=cms.envs.production" "CMS_CFG=%OPENEDX_INSTALL_DIR%\config\cms.yml" "REVISION_CFG=%OPENEDX_INSTALL_DIR%\config\revisions.yml" "STATIC_ROOT_CMS=%OPENEDX_INSTALL_DIR%\staticfiles\studio"

call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" "openedx-lms-worker" "%OPENEDX_INSTALL_DIR%\.venv\Scripts\python.exe -m celery --app=lms.celery worker --pool=threads --concurrency=8 --loglevel=info --hostname=edx.lms.core.default.%%h --queues=edx.lms.core.default,edx.lms.core.high,edx.lms.core.high_mem --prefetch-multiplier=1 --without-gossip --without-mingle" "%OPENEDX_INSTALL_DIR%\codebase" "Open edX LMS Celery Worker" "%LOG_DIR%\lms-worker.log"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --override "openedx-lms-worker" "PYTHONPATH=%OPENEDX_INSTALL_DIR%\codebase" "SERVICE_VARIANT=lms" "DJANGO_SETTINGS_MODULE=lms.envs.production" "LMS_CFG=%OPENEDX_INSTALL_DIR%\config\lms.yml" "REVISION_CFG=%OPENEDX_INSTALL_DIR%\config\revisions.yml"

call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" "openedx-cms-worker" "%OPENEDX_INSTALL_DIR%\.venv\Scripts\python.exe -m celery --app=cms.celery worker --pool=threads --concurrency=4 --loglevel=info --hostname=edx.cms.core.default.%%h --queues=edx.cms.core.default,edx.cms.core.high,edx.cms.core.low --prefetch-multiplier=1 --without-gossip --without-mingle" "%OPENEDX_INSTALL_DIR%\codebase" "Open edX CMS Celery Worker" "%LOG_DIR%\cms-worker.log"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --override "openedx-cms-worker" "PYTHONPATH=%OPENEDX_INSTALL_DIR%\codebase" "SERVICE_VARIANT=cms" "DJANGO_SETTINGS_MODULE=cms.envs.production" "CMS_CFG=%OPENEDX_INSTALL_DIR%\config\cms.yml" "REVISION_CFG=%OPENEDX_INSTALL_DIR%\config\revisions.yml"

call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" "openedx-celery-beat" "%OPENEDX_INSTALL_DIR%\.venv\Scripts\python.exe -m celery --app=lms.celery beat --loglevel=info" "%OPENEDX_INSTALL_DIR%\codebase" "Open edX Celery Beat Scheduler" "%LOG_DIR%\celery-beat.log"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --override "openedx-celery-beat" "PYTHONPATH=%OPENEDX_INSTALL_DIR%\codebase" "SERVICE_VARIANT=lms" "DJANGO_SETTINGS_MODULE=lms.envs.production" "LMS_CFG=%OPENEDX_INSTALL_DIR%\config\lms.yml" "REVISION_CFG=%OPENEDX_INSTALL_DIR%\config\revisions.yml"

echo [PASS] Successfully installed Open edX services.
exit /b 0

REM ## do_uninstall_service
REM Stops and removes the registered Open edX Windows services.
:do_uninstall_service
echo [INFO] Uninstalling Open edX native services...
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --uninstall "openedx-lms"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --uninstall "openedx-cms"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --uninstall "openedx-lms-worker"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --uninstall "openedx-cms-worker"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" --uninstall "openedx-celery-beat"
echo [PASS] Successfully uninstalled Open edX services.
exit /b 0
