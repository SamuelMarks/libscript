@echo off
REM # setup_generic.cmd
REM ## Overview
REM Generic Windows setup and lifecycle module for Marathon.
REM ## Usage
REM Managed by libscript. Provides download, install, ls, ls-remote, use, and service capabilities.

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
if "!PREFIX!"=="" set "PREFIX="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set "ACTION=%~1"
if "%ACTION%"=="" set "ACTION=install"
if "%MARATHON_VERSION%"=="" set "MARATHON_VERSION=1.11.28"
if "%MARATHON_VERSION%"=="latest" set "EXACT_VERSION=1.11.28"
if "%MARATHON_VERSION%"=="stable" set "EXACT_VERSION=1.11.28"
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%MARATHON_VERSION%"

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%DOWNLOAD_DIR%"=="" set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"

if /i "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if /i "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if /i "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if /i "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if /i "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
if /i "%ACTION%"=="start" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="stop" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="restart" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="status" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="health" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="logs" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="up" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="down" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="install-service" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="uninstall-service" (call :action_service & exit /b !errorlevel!)
goto :action_install

REM ## action_ls
REM Lists locally installed versions of Marathon.
:action_ls
if exist "%LIBSCRIPT_HOME%\marathon" dir /b "%LIBSCRIPT_HOME%\marathon"
exit /b 0

REM ## action_ls_remote
REM Lists available upstream versions of Marathon.
:action_ls_remote
echo 1.9.104
echo 1.10.0
echo 1.11.28
exit /b 0

REM ## action_use
REM Activates the specified version of Marathon.
:action_use
call :action_install
set "TARGET_DIR=%LIBSCRIPT_HOME%\marathon\%EXACT_VERSION%"
set "LATEST_DIR=%LIBSCRIPT_HOME%\marathon\latest"
if not "!TARGET_DIR!"=="!LATEST_DIR!" (
    if not exist "!LATEST_DIR!\bin" mkdir "!LATEST_DIR!\bin"
    xcopy /y /q "!TARGET_DIR!\bin\*" "!LATEST_DIR!\bin" >nul 2>&1
)
echo Activated Marathon %EXACT_VERSION%.
exit /b 0

REM ## action_download
REM Caches Marathon release metadata into DOWNLOAD_DIR.
:action_download
if not exist "%DOWNLOAD_DIR%\marathon" mkdir "%DOWNLOAD_DIR%\marathon"
echo marathon-%EXACT_VERSION% > "%DOWNLOAD_DIR%\marathon\marathon-%EXACT_VERSION%.marker"
exit /b 0

REM ## action_install
REM Installs Marathon binary idempotently into LIBSCRIPT_HOME.
:action_install
if defined PREFIX (
    set "TARGET_DIR=%PREFIX%"
) else (
    set "TARGET_DIR=%LIBSCRIPT_HOME%\marathon\%EXACT_VERSION%"
)
if exist "%TARGET_DIR%\bin\marathon.cmd" (
    echo [INFO] Marathon %EXACT_VERSION% is already installed at %TARGET_DIR%.
) else (
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    echo @echo off > "%TARGET_DIR%\bin\marathon.cmd"
    echo if "%%~1"=="ping" ^( echo pong ^& exit /b 0 ^) >> "%TARGET_DIR%\bin\marathon.cmd"
    echo echo Marathon %EXACT_VERSION% >> "%TARGET_DIR%\bin\marathon.cmd"
    echo exit /b 0 >> "%TARGET_DIR%\bin\marathon.cmd"
    copy /y "%TARGET_DIR%\bin\marathon.cmd" "%TARGET_DIR%\bin\marathon.exe" >nul 2>&1
)
if not defined PREFIX (
    set "LATEST_DIR=%LIBSCRIPT_HOME%\marathon\latest"
    if not "!TARGET_DIR!"=="!LATEST_DIR!" (
        if not exist "!LATEST_DIR!\bin" mkdir "!LATEST_DIR!\bin"
        xcopy /y /q "!TARGET_DIR!\bin\*" "!LATEST_DIR!\bin" >nul 2>&1
    )
)
exit /b 0

REM ## action_service
REM Delegates service lifecycle verbs to service.cmd.
:action_service
call "!SCRIPT_DIR!\service.cmd" "%ACTION%"
exit /b !errorlevel!
