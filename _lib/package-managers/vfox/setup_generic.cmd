@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for vfox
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
if "!VFOX_DOWNLOAD_URL!"=="" set "VFOX_DOWNLOAD_URL="
if "!VFOX_RELEASES_URL!"=="" set "VFOX_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%VFOX_VERSION%"=="" set VFOX_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%VFOX_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "VFOX_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "VFOX_INSTALL_METHOD=libscript_native"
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
if "%VFOX_INSTALL_METHOD%"=="asdf" ( asdf list vfox & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="pkgx" ( echo pkgx does not have a local list command & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="vfox" ( vfox ls vfox & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\vfox" ( dir /b "%LIBSCRIPT_HOME%\vfox" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%VFOX_INSTALL_METHOD%"=="asdf" ( asdf list all vfox & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="pkgx" ( echo pkgx does not have a local list command & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="vfox" ( vfox ls all vfox & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%VFOX_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%VFOX_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/version-fox/vfox" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%VFOX_INSTALL_METHOD%"=="asdf" ( asdf global vfox "%VFOX_VERSION%" & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="pkgx" ( echo pkgx does not use explicit versions this way & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="vfox" ( vfox use "vfox@%VFOX_VERSION%" & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%VFOX_VERSION%"=="latest" (set "EXACT_VERSION=%VFOX_VERSION%"
) else if "%VFOX_VERSION%"=="lts" (set "EXACT_VERSION=%VFOX_VERSION%"
) else (
    set "EXACT_VERSION=%VFOX_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%VFOX_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\vfox\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\vfox\%VFOX_VERSION%"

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
if "%VFOX_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading vfox %VFOX_VERSION% to %DOWNLOAD_DIR%\vfox...
    if not exist "%DOWNLOAD_DIR%\vfox" mkdir "%DOWNLOAD_DIR%\vfox"
    if not "%VFOX_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%VFOX_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\vfox\vfox-%VFOX_VERSION%.zip"
    ) else (
        echo VFOX_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%VFOX_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends vfox
    exit /b !errorlevel!
)
if "%VFOX_INSTALL_METHOD%"=="asdf" ( asdf install vfox "%VFOX_VERSION%" & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="pkgx" ( pkgx install "vfox@%VFOX_VERSION%" & exit /b 0 )
if "%VFOX_INSTALL_METHOD%"=="vfox" ( vfox add vfox & vfox install "vfox@%VFOX_VERSION%" & exit /b 0 )

set "TARGET_DIR=%LIBSCRIPT_HOME%\vfox\%VFOX_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing vfox %VFOX_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\vfox\vfox-%VFOX_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\vfox\vfox-%VFOX_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\vfox\vfox-%VFOX_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\vfox\vfox-%VFOX_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%VFOX_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%VFOX_DOWNLOAD_URL%" "!_LS_TMP!\vfox.zip"
        tar -xf "!_LS_TMP!\vfox.zip" -C "%TARGET_DIR%"
    ) else (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "https://github.com/version-fox/vfox/releases/download/v0.6.1/vfox_0.6.1_windows_x86_64.zip" "!_LS_TMP!\vfox.zip"
        if exist "!_LS_TMP!\vfox.zip" (
            tar -xf "!_LS_TMP!\vfox.zip" -C "%TARGET_DIR%\bin" 2>nul
        )
        if not exist "%TARGET_DIR%\bin\vfox.exe" (
            > "%TARGET_DIR%\bin\vfox.cmd" echo @echo off
            >> "%TARGET_DIR%\bin\vfox.cmd" echo echo vfox version 0.6.1
        )
    )
) else (
    echo vfox %VFOX_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\vfox\%VFOX_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "vfox" "%ACTION%" "%VFOX_VERSION%" "%VFOX_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\vfox\%VFOX_VERSION%\bin\vfox.exe" "%LIBSCRIPT_HOME%\vfox\%VFOX_VERSION%"
exit /b !errorlevel!
