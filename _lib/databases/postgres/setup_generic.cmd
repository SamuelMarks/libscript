@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for postgres
REM
REM ## Usage
REM Managed by libscript. Provides download, install, ls, ls-remote, use capabilities.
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
if "!FORCE_REINSTALL!"=="" set "FORCE_REINSTALL="
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
if "!POSTGRES_DOWNLOAD_URL!"=="" set "POSTGRES_DOWNLOAD_URL="
if "!POSTGRES_RELEASES_URL!"=="" set "POSTGRES_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%POSTGRES_VERSION%"=="" set POSTGRES_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%POSTGRES_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "POSTGRES_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "POSTGRES_INSTALL_METHOD=libscript_native"
    )
)

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
if "%ACTION%"=="start" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="stop" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="restart" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="status" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="health" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="logs" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="up" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="down" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="install-service" (call :action_install_service & exit /b !errorlevel!)
if "%ACTION%"=="uninstall-service" (call :action_uninstall_service & exit /b !errorlevel!)
goto :action_install

REM ## libscript_postgres_is_ready
REM Checks whether PostgreSQL client/server or service is already installed and ready on Windows.
:libscript_postgres_is_ready
where pg_isready >nul 2>&1
if not errorlevel 1 (
    pg_isready -h 127.0.0.1 -p 5432 -q >nul 2>&1
    if not errorlevel 1 exit /b 0
)
where psql >nul 2>&1
if not errorlevel 1 (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" is-active postgresql >nul 2>&1
    if not errorlevel 1 exit /b 0
    where postgres >nul 2>&1
    if not errorlevel 1 exit /b 0
)
exit /b 1

REM ## action_ls
REM Lists all locally installed versions of the component under LIBSCRIPT_HOME.
:action_ls
if "%POSTGRES_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\postgres" ( dir /b "%LIBSCRIPT_HOME%\postgres" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%POSTGRES_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%POSTGRES_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%POSTGRES_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/postgres/postgres" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%POSTGRES_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%POSTGRES_VERSION%"=="latest" (set "EXACT_VERSION=%POSTGRES_VERSION%"
) else if "%POSTGRES_VERSION%"=="lts" (set "EXACT_VERSION=%POSTGRES_VERSION%"
) else (
    set "EXACT_VERSION=%POSTGRES_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%POSTGRES_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\postgres\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\postgres\%POSTGRES_VERSION%"

if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" (
        dir /al "%ALIAS_DIR%" >nul 2>&1
        if not errorlevel 1 rmdir "%ALIAS_DIR%" >nul 2>&1
    )
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
exit /b 0

REM ## action_download
REM Downloads the component release archive into the local offline cache directory.
:action_download
if "%POSTGRES_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading postgres %POSTGRES_VERSION% to %DOWNLOAD_DIR%\postgres...
    if not exist "%DOWNLOAD_DIR%\postgres" mkdir "%DOWNLOAD_DIR%\postgres"
    if not "%POSTGRES_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%POSTGRES_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\postgres\postgres-%POSTGRES_VERSION%.zip"
    ) else (
        echo POSTGRES_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if /i "%POSTGRES_INSTALL_METHOD%"=="from-source" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\source_builder.cmd" :libscript_build_component_from_source "postgres" "%POSTGRES_VERSION%" "postgres" "c"
    exit /b !errorlevel!
)
if not "%FORCE_REINSTALL%"=="1" (
    call :libscript_postgres_is_ready
    if not errorlevel 1 (
        echo [REUSE] PostgreSQL ^(%POSTGRES_VERSION%^) is already installed and ready.
        exit /b 0
    )
)
if "%POSTGRES_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends postgres
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\postgres\%POSTGRES_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing postgres %POSTGRES_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\postgres\postgres-%POSTGRES_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\postgres\postgres-%POSTGRES_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\postgres\postgres-%POSTGRES_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\postgres\postgres-%POSTGRES_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%POSTGRES_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%POSTGRES_DOWNLOAD_URL%" "!_LS_TMP!\postgres.zip"
        tar -xf "!_LS_TMP!\postgres.zip" -C "%TARGET_DIR%"
    ) else (
        echo No download URL or cache available for postgres.
        exit /b 1
    )
) else (
    echo postgres %POSTGRES_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\postgres\%POSTGRES_VERSION%"
if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" (
        dir /al "%ALIAS_DIR%" >nul 2>&1
        if not errorlevel 1 rmdir "%ALIAS_DIR%" >nul 2>&1
    )
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
exit /b 0

REM ## action_service
REM Routes service daemon control actions (start, stop, restart, status) to the common handler.
:action_service
goto :action_install_service
REM ## action_install_service
REM Registers and configures the component as a persistent system service.
:action_install_service
goto :action_uninstall_service
REM ## action_uninstall_service
REM Stops and removes the registered system service for the component.
:action_uninstall_service
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "postgres" "%ACTION%" "%POSTGRES_VERSION%" "%POSTGRES_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\postgres\%POSTGRES_VERSION%\bin\postgres.exe" "%LIBSCRIPT_HOME%\postgres\%POSTGRES_VERSION%"
exit /b !errorlevel!
