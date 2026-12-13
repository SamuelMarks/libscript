@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for aws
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
if "!AWS_RELEASES_URL!"=="" set "AWS_RELEASES_URL="
if "!AWS_DOWNLOAD_URL!"=="" set "AWS_DOWNLOAD_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%AWS_VERSION%"=="" set AWS_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%AWS_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "AWS_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "AWS_INSTALL_METHOD=libscript_native"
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
if /i "%ACTION%"=="group" (call :action_group %* & exit /b !errorlevel!)
if /i "%ACTION%"=="project" (call :action_group %* & exit /b !errorlevel!)
if /i "%ACTION%"=="network" (call :action_network %* & exit /b !errorlevel!)
if /i "%ACTION%"=="firewall" (call :action_firewall %* & exit /b !errorlevel!)
if /i "%ACTION%"=="storage" (call :action_storage %* & exit /b !errorlevel!)
if /i "%ACTION%"=="dns" (call :action_dns %* & exit /b !errorlevel!)
if /i "%ACTION%"=="auth" (call :action_auth %* & exit /b !errorlevel!)
if /i "%ACTION%"=="location" (call :action_location %* & exit /b !errorlevel!)
if /i "%ACTION%"=="node" (call :action_node %* & exit /b !errorlevel!)
if /i "%~1"=="group" (call :action_group %* & exit /b !errorlevel!)
if /i "%~1"=="project" (call :action_group %* & exit /b !errorlevel!)
if /i "%~1"=="network" (call :action_network %* & exit /b !errorlevel!)
if /i "%~1"=="firewall" (call :action_firewall %* & exit /b !errorlevel!)
if /i "%~1"=="storage" (call :action_storage %* & exit /b !errorlevel!)
if /i "%~1"=="dns" (call :action_dns %* & exit /b !errorlevel!)
if /i "%~1"=="auth" (call :action_auth %* & exit /b !errorlevel!)
if /i "%~1"=="location" (call :action_location %* & exit /b !errorlevel!)
if /i "%~1"=="node" (call :action_node %* & exit /b !errorlevel!)
goto :action_install

REM ## action_ls
REM Lists all locally installed versions of the component under LIBSCRIPT_HOME.
:action_ls
if "%AWS_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\aws" ( dir /b "%LIBSCRIPT_HOME%\aws" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%AWS_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%AWS_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%AWS_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/swoodford/aws" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%AWS_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%AWS_VERSION%"=="latest" (set "EXACT_VERSION=%AWS_VERSION%"
) else if "%AWS_VERSION%"=="lts" (set "EXACT_VERSION=%AWS_VERSION%"
) else (
    set "EXACT_VERSION=%AWS_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%AWS_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\aws\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\aws\%AWS_VERSION%"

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
if "%AWS_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading aws %AWS_VERSION% to %DOWNLOAD_DIR%\aws...
    if not exist "%DOWNLOAD_DIR%\aws" mkdir "%DOWNLOAD_DIR%\aws"
    if not "%AWS_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%AWS_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\aws\aws-%AWS_VERSION%.zip"
    ) else (
        echo AWS_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%AWS_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends aws
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\aws\%AWS_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing aws %AWS_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\aws\aws-%AWS_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\aws\aws-%AWS_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\aws\aws-%AWS_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\aws\aws-%AWS_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%AWS_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%AWS_DOWNLOAD_URL%" "!_LS_TMP!\aws.zip"
        tar -xf "!_LS_TMP!\aws.zip" -C "%TARGET_DIR%"
    ) else (
        echo No download URL or cache available for aws.
        exit /b 1
    )
) else (
    echo aws %AWS_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\aws\%AWS_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "aws" "%ACTION%" "%AWS_VERSION%" "%AWS_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\aws\%AWS_VERSION%\bin\aws.exe" "%LIBSCRIPT_HOME%\aws\%AWS_VERSION%"
exit /b !errorlevel!

REM ## action_group
REM Delegates group/project actions to aws cli.cmd.
:action_group
goto :action_network
REM ## action_network
REM Delegates network actions to aws cli.cmd.
:action_network
goto :action_firewall
REM ## action_firewall
REM Delegates firewall actions to aws cli.cmd.
:action_firewall
goto :action_storage
REM ## action_storage
REM Delegates storage actions to aws cli.cmd.
:action_storage
goto :action_dns
REM ## action_dns
REM Delegates dns actions to aws cli.cmd.
:action_dns
goto :action_auth
REM ## action_auth
REM Delegates auth actions to aws cli.cmd.
:action_auth
goto :action_location
REM ## action_location
REM Delegates location actions to aws cli.cmd.
:action_location
goto :action_node
REM ## action_node
REM Delegates node actions to aws cli.cmd.
:action_node
set "STACK="
call "!SCRIPT_DIR!\cli.cmd" %*
exit /b !errorlevel!

