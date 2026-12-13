@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for go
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
if "!GO_DOWNLOAD_URL!"=="" set "GO_DOWNLOAD_URL="
if "!GO_RELEASES_URL!"=="" set "GO_RELEASES_URL="
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
call :arg_parse_loop %*
goto :arg_parse_done

REM Parse offline and go options
REM ## arg_parse_loop
REM Parses command-line arguments and populates configuration variables.
:arg_parse_loop
if "%~1"=="" exit /b 0
if /i "%~1"=="--offline" set "LIBSCRIPT_OFFLINE=1"
if /i "%~1"=="-o" set "LIBSCRIPT_OFFLINE=1"
if /i "%~1"=="--go-vendor" set "GO_VENDOR=1"
shift
goto :arg_parse_loop
REM ## arg_parse_done
REM Continues execution after command-line argument parsing completes.
:arg_parse_done

if "%LIBSCRIPT_OFFLINE%"=="1" (
    REM wincheck disable=CMD2013
    set "GOPROXY=off"
    set "GOFLAGS=%GOFLAGS% -mod=vendor"
)
if "%GO_VENDOR%"=="1" (
    REM wincheck disable=CMD2013
    set "GOPROXY=off"
    set "GOFLAGS=%GOFLAGS% -mod=vendor"
)

if "%ACTION%"=="" set ACTION=install
if "%GO_VERSION%"=="" set GO_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%GO_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "GO_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "GO_INSTALL_METHOD=libscript_native"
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
if "%GO_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\go" ( dir /b "%LIBSCRIPT_HOME%\go" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%GO_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%GO_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%GO_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/golang/go" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%GO_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%GO_VERSION%"=="latest" (set "EXACT_VERSION=%GO_VERSION%"
) else if "%GO_VERSION%"=="lts" (set "EXACT_VERSION=%GO_VERSION%"
) else (
    set "EXACT_VERSION=%GO_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%GO_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\go\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\go\%GO_VERSION%"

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
if "%GO_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading go %GO_VERSION% to %DOWNLOAD_DIR%\go...
    if not exist "%DOWNLOAD_DIR%\go" mkdir "%DOWNLOAD_DIR%\go"
    if not "%GO_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%GO_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\go\go-%GO_VERSION%.zip"
    ) else (
        echo GO_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%GO_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends go
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\go\%GO_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing go %GO_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\go\go-%GO_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\go\go-%GO_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\go\go-%GO_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\go\go-%GO_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%GO_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%GO_DOWNLOAD_URL%" "!_LS_TMP!\go.zip"
        tar -xf "!_LS_TMP!\go.zip" -C "%TARGET_DIR%"
    ) else (
        echo No download URL or cache available for go.
        exit /b 1
    )
) else (
    echo go %GO_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\go\%GO_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "go" "%ACTION%" "%GO_VERSION%" "%GO_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\go\%GO_VERSION%\bin\go.exe" "%LIBSCRIPT_HOME%\go\%GO_VERSION%"
exit /b !errorlevel!
