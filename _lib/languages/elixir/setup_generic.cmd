@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for elixir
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
if "!ELIXIR_DOWNLOAD_URL!"=="" set "ELIXIR_DOWNLOAD_URL="
if "!ELIXIR_RELEASES_URL!"=="" set "ELIXIR_RELEASES_URL="
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%ELIXIR_VERSION%"=="" set ELIXIR_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%ELIXIR_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "ELIXIR_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "ELIXIR_INSTALL_METHOD=libscript_native"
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
if "%ELIXIR_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\elixir" ( dir /b "%LIBSCRIPT_HOME%\elixir" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%ELIXIR_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%ELIXIR_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%ELIXIR_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/elixir-lang/elixir" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%ELIXIR_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%ELIXIR_VERSION%"=="latest" (set "EXACT_VERSION=%ELIXIR_VERSION%"
) else if "%ELIXIR_VERSION%"=="lts" (set "EXACT_VERSION=%ELIXIR_VERSION%"
) else (
    set "EXACT_VERSION=%ELIXIR_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%ELIXIR_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\elixir\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\elixir\%ELIXIR_VERSION%"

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
if "%ELIXIR_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading elixir %ELIXIR_VERSION% to %DOWNLOAD_DIR%\elixir...
    if not exist "%DOWNLOAD_DIR%\elixir" mkdir "%DOWNLOAD_DIR%\elixir"
    if not "%ELIXIR_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%ELIXIR_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\elixir\elixir-%ELIXIR_VERSION%.zip"
    ) else (
        echo ELIXIR_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%ELIXIR_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends elixir
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\elixir\%ELIXIR_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing elixir %ELIXIR_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\elixir\elixir-%ELIXIR_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\elixir\elixir-%ELIXIR_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\elixir\elixir-%ELIXIR_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\elixir\elixir-%ELIXIR_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%ELIXIR_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%ELIXIR_DOWNLOAD_URL%" "!_LS_TMP!\elixir.zip"
        tar -xf "!_LS_TMP!\elixir.zip" -C "%TARGET_DIR%"
    ) else (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends erlang
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends elixir
        exit /b 0
    )
) else (
    echo elixir %ELIXIR_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\elixir\%ELIXIR_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "elixir" "%ACTION%" "%ELIXIR_VERSION%" "%ELIXIR_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\elixir\%ELIXIR_VERSION%\bin\elixir.exe" "%LIBSCRIPT_HOME%\elixir\%ELIXIR_VERSION%"
exit /b !errorlevel!
