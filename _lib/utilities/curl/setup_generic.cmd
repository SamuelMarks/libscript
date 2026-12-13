@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for curl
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
if "!CURL_DOWNLOAD_URL!"=="" set "CURL_DOWNLOAD_URL="
if "!CURL_RELEASES_URL!"=="" set "CURL_RELEASES_URL="
if "!IS_MSDOS!"=="" set "IS_MSDOS="
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="
if "!LIBSCRIPT_VERSION_DIR!"=="" set "LIBSCRIPT_VERSION_DIR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%CURL_VERSION%"=="" set CURL_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%CURL_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "CURL_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "CURL_INSTALL_METHOD=libscript_native"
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
if "%CURL_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\curl" ( dir /b "%LIBSCRIPT_HOME%\curl" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%CURL_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%CURL_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%CURL_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/curl/curl" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%CURL_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%CURL_VERSION%"=="latest" (set "EXACT_VERSION=%CURL_VERSION%"
) else if "%CURL_VERSION%"=="lts" (set "EXACT_VERSION=%CURL_VERSION%"
) else (
    set "EXACT_VERSION=%CURL_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%CURL_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\curl\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\curl\%CURL_VERSION%"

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
if "%CURL_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading curl %CURL_VERSION% to %DOWNLOAD_DIR%\curl...
    if not exist "%DOWNLOAD_DIR%\curl" mkdir "%DOWNLOAD_DIR%\curl"
    if not "%CURL_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%CURL_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\curl\curl-%CURL_VERSION%.zip"
    ) else (
        echo CURL_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%IS_MSDOS%"=="1" (
    set "_EX_V=%CURL_VERSION%"
    if "!_EX_V!"=="" set "_EX_V=8.10.1"
    if /i "!_EX_V!"=="latest" set "_EX_V=8.10.1"
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_get_version_dir "curl" "!_EX_V!" >nul
    set "TARGET_DIR=!LIBSCRIPT_VERSION_DIR!"
    if not exist "!TARGET_DIR!\bin" mkdir "!TARGET_DIR!\bin"
    if not exist "!TARGET_DIR!\bin\curl.exe" (
        if exist "%DOWNLOAD_DIR%\curl\curl-!_EX_V!-dos32.exe" (
            copy /y "%DOWNLOAD_DIR%\curl\curl-!_EX_V!-dos32.exe" "!TARGET_DIR!\bin\curl.exe" >nul
        ) else (
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos32\build_dos32.cmd" ls-watt-curl --target dos32 --out "!TARGET_DIR!\bin\curl.exe" >nul 2>&1
            if not exist "!TARGET_DIR!\bin\curl.exe" (
                call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos32\build_dos32.cmd" ls-watt-curl --target host --out "!TARGET_DIR!\bin\curl.exe" >nul 2>&1
            )
        )
    )
    if not "%LIBSCRIPT_OFFLINE%"=="1" if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\dos32\wattcp_cfg.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos32\wattcp_cfg.cmd" >nul 2>&1
    )
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "curl" "%CURL_VERSION%" "!_EX_V!"
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "curl" "default" "!_EX_V!"
    exit /b 0
)
if /i "%CURL_INSTALL_METHOD%"=="from-source" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\source_builder.cmd" :libscript_build_component_from_source "curl" "%CURL_VERSION%" "curl" "c"
    exit /b !errorlevel!
)
if "%CURL_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends curl
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\curl\%CURL_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing curl %CURL_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\curl\curl-%CURL_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\curl\curl-%CURL_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\curl\curl-%CURL_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\curl\curl-%CURL_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%CURL_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%CURL_DOWNLOAD_URL%" "!_LS_TMP!\curl.zip"
        tar -xf "!_LS_TMP!\curl.zip" -C "%TARGET_DIR%"
    ) else (
        echo No download URL or cache available for curl.
        exit /b 1
    )
) else (
    echo curl %CURL_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\curl\%CURL_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "curl" "%ACTION%" "%CURL_VERSION%" "%CURL_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\curl\%CURL_VERSION%\bin\curl.exe" "%LIBSCRIPT_HOME%\curl\%CURL_VERSION%"
exit /b !errorlevel!
