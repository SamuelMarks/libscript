@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for memcached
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
if "!MEMCACHED_RELEASES_URL!"=="" set "MEMCACHED_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%MEMCACHED_VERSION%"=="" set MEMCACHED_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%MEMCACHED_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "MEMCACHED_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "MEMCACHED_INSTALL_METHOD=libscript_native"
    )
)

REM Resolve download URL for Windows
if "%MEMCACHED_DOWNLOAD_URL%"=="" (
    set "_tmp_ver=%MEMCACHED_VERSION%"
)
if "%MEMCACHED_DOWNLOAD_URL%"=="" (
    if "%_tmp_ver%"=="latest" (
        where git >nul 2>&1
        if not errorlevel 1 (
            for /f "tokens=2" %%I in ('git ls-remote --tags --refs --sort=-v:refname "https://github.com/SamuelMarks/memcached-windows" 2^>nul') do (
                if "!_tmp_ver!"=="latest" set "_tmp_ver=%%~nxI"
            )
        )
    )
)
if "%MEMCACHED_DOWNLOAD_URL%"=="" (
    if "%_tmp_ver%"=="latest" set "_tmp_ver=1.6.45"
    if defined _tmp_ver (
        if "!_tmp_ver:~0,1!"=="v" set "_tmp_ver=!_tmp_ver:~1!"
    )
    if not "!_tmp_ver!"=="" (
        set "MEMCACHED_DOWNLOAD_URL=https://github.com/SamuelMarks/memcached-windows/releases/download/v!_tmp_ver!/Memcached-!_tmp_ver!-win64.zip"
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
if "%ACTION%"=="uninstall" (call :action_uninstall & exit /b !errorlevel!)
goto :action_install

REM ## action_ls
REM Lists all locally installed versions of the component under LIBSCRIPT_HOME.
:action_ls
if "%MEMCACHED_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\memcached" ( dir /b "%LIBSCRIPT_HOME%\memcached" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%MEMCACHED_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%MEMCACHED_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%MEMCACHED_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/SamuelMarks/memcached-windows" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%MEMCACHED_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%MEMCACHED_VERSION%"=="latest" (set "EXACT_VERSION=1.6.45"
) else if "%MEMCACHED_VERSION%"=="lts" (set "EXACT_VERSION=1.6.45"
) else (
    set "EXACT_VERSION=%MEMCACHED_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%MEMCACHED_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\memcached\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\memcached\%MEMCACHED_VERSION%"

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
if "%MEMCACHED_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading memcached %MEMCACHED_VERSION% to %DOWNLOAD_DIR%\memcached...
    if not exist "%DOWNLOAD_DIR%\memcached" mkdir "%DOWNLOAD_DIR%\memcached"
    if not "%MEMCACHED_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%MEMCACHED_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\memcached\memcached-%MEMCACHED_VERSION%.zip"
    ) else (
        echo MEMCACHED_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if /i "%MEMCACHED_INSTALL_METHOD%"=="from-source" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\source_builder.cmd" :libscript_build_component_from_source "memcached" "%MEMCACHED_VERSION%" "memcached" "c"
    exit /b !errorlevel!
)
if "%MEMCACHED_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends memcached
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\memcached\%MEMCACHED_VERSION%"
if not exist "%TARGET_DIR%\bin\memcached.exe" (
    echo Installing memcached %MEMCACHED_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\memcached\memcached-%MEMCACHED_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\memcached\memcached-%MEMCACHED_VERSION%.zip" -C "%TARGET_DIR%" "--strip-components=1" 2>nul || tar -xf "%DOWNLOAD_DIR%\memcached\memcached-%MEMCACHED_VERSION%.zip" -C "%TARGET_DIR%" 2>nul || powershell -NoProfile -Command "Expand-Archive -Path '%DOWNLOAD_DIR%\memcached\memcached-%MEMCACHED_VERSION%.zip' -DestinationPath '%TARGET_DIR%' -Force"
    ) else if exist "%DOWNLOAD_DIR%\memcached\memcached-%MEMCACHED_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\memcached\memcached-%MEMCACHED_VERSION%.tar.gz" -C "%TARGET_DIR%" "--strip-components=1" 2>nul || tar -xf "%DOWNLOAD_DIR%\memcached\memcached-%MEMCACHED_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%MEMCACHED_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%MEMCACHED_DOWNLOAD_URL%" "!_LS_TMP!\memcached.zip"
        tar -xf "!_LS_TMP!\memcached.zip" -C "%TARGET_DIR%" "--strip-components=1" 2>nul || tar -xf "!_LS_TMP!\memcached.zip" -C "%TARGET_DIR%" 2>nul || powershell -NoProfile -Command "Expand-Archive -Path '!_LS_TMP!\memcached.zip' -DestinationPath '%TARGET_DIR%' -Force"
        del /f /q "!_LS_TMP!\memcached.zip" 2>nul
    ) else (
        echo No download URL or cache available for memcached.
        exit /b 1
    )
    if not exist "%TARGET_DIR%\bin\memcached.exe" (
        for /d %%D in ("%TARGET_DIR%\Memcached-*") do (
            if exist "%%D\bin" (
                xcopy /E /I /Y "%%D\bin\*" "%TARGET_DIR%\bin" >nul 2>&1
            )
        )
    )
) else (
    echo memcached %MEMCACHED_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\memcached\%MEMCACHED_VERSION%"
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
goto :action_uninstall
REM ## action_uninstall
REM Uninstalls the component version from LIBSCRIPT_HOME.
:action_uninstall
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "memcached" "%ACTION%" "%MEMCACHED_VERSION%" "%MEMCACHED_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\memcached\%MEMCACHED_VERSION%\bin\memcached.exe" "%LIBSCRIPT_HOME%\memcached\%MEMCACHED_VERSION%"
exit /b !errorlevel!
