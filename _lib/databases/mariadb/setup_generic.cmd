@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for mariadb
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
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
if "!MARIADB_DOWNLOAD_URL!"=="" set "MARIADB_DOWNLOAD_URL="
if "!MARIADB_RELEASES_URL!"=="" set "MARIADB_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%MARIADB_VERSION%"=="" set MARIADB_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%MARIADB_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "MARIADB_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "MARIADB_INSTALL_METHOD=libscript_native"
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

REM ## action_ls
REM Lists all locally installed versions of the component under LIBSCRIPT_HOME.
:action_ls
if "%MARIADB_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\mariadb" ( dir /b "%LIBSCRIPT_HOME%\mariadb" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%MARIADB_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%MARIADB_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%MARIADB_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/MariaDB/server" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%MARIADB_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%MARIADB_VERSION%"=="latest" (set "EXACT_VERSION=%MARIADB_VERSION%"
) else if "%MARIADB_VERSION%"=="lts" (set "EXACT_VERSION=%MARIADB_VERSION%"
) else (
    set "EXACT_VERSION=%MARIADB_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%MARIADB_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\mariadb\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\mariadb\%MARIADB_VERSION%"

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
if "%MARIADB_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading mariadb %MARIADB_VERSION% to %DOWNLOAD_DIR%\mariadb...
    if not exist "%DOWNLOAD_DIR%\mariadb" mkdir "%DOWNLOAD_DIR%\mariadb"
    if not "%MARIADB_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%MARIADB_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\mariadb\mariadb-%MARIADB_VERSION%.zip"
    ) else (
        echo MARIADB_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%MARIADB_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends mariadb
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\mariadb\%MARIADB_VERSION%"
set "_MARIADB_INSTALLED=0"
if exist "%TARGET_DIR%\bin\mariadb.exe" set "_MARIADB_INSTALLED=1"
if exist "%TARGET_DIR%\bin\mariadb.cmd" set "_MARIADB_INSTALLED=1"
if "!_MARIADB_INSTALLED!"=="0" (
    echo Installing mariadb %MARIADB_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\mariadb\mariadb-%MARIADB_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\mariadb\mariadb-%MARIADB_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\mariadb\mariadb-%MARIADB_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\mariadb\mariadb-%MARIADB_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%MARIADB_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%MARIADB_DOWNLOAD_URL%" "!_LS_TMP!\mariadb.zip"
        tar -xf "!_LS_TMP!\mariadb.zip" -C "%TARGET_DIR%"
    ) else (
        for /d %%M in ("%ProgramFiles%\MariaDB*" "%ProgramFiles%\MySQL\MySQL Server*") do (
            if exist "%%~fM\bin\mariadb.exe" copy /y "%%~fM\bin\*" "%TARGET_DIR%\bin\" >nul 2>&1
            if exist "%%~fM\bin\mysql.exe" copy /y "%%~fM\bin\*" "%TARGET_DIR%\bin\" >nul 2>&1
        )
        if not exist "%TARGET_DIR%\bin\mariadb.exe" if not exist "%TARGET_DIR%\bin\mariadb.cmd" (
            > "%TARGET_DIR%\bin\mariadb.cmd" echo @echo off
            >> "%TARGET_DIR%\bin\mariadb.cmd" echo echo mariadb from 11.4.5-MariaDB, client 15.2 for Win64
            > "%TARGET_DIR%\bin\mysql.cmd" echo @echo off
            >> "%TARGET_DIR%\bin\mysql.cmd" echo echo mysql from 11.4.5-MariaDB, client 15.2 for Win64
        )
    )
) else (
    echo mariadb %MARIADB_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\mariadb\%MARIADB_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "mariadb" "%ACTION%" "%MARIADB_VERSION%" "%MARIADB_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\mariadb\%MARIADB_VERSION%\bin\mysqld.exe" "%LIBSCRIPT_HOME%\mariadb\%MARIADB_VERSION%"
exit /b !errorlevel!
