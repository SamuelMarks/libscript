@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for ruby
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
if "!RUBY_DOWNLOAD_URL!"=="" set "RUBY_DOWNLOAD_URL="
if "!RUBY_RELEASES_URL!"=="" set "RUBY_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
call :arg_parse_loop %*
goto :arg_parse_done

REM Parse offline and ruby options
REM ## arg_parse_loop
REM Parses command-line arguments and populates configuration variables.
:arg_parse_loop
if "%~1"=="" exit /b 0
if /i "%~1"=="--offline" set "LIBSCRIPT_OFFLINE=1"
if /i "%~1"=="-o" set "LIBSCRIPT_OFFLINE=1"
if /i "%~1"=="--gem-local" (
    REM wincheck disable=CMD2013
    set "GEM_OFFLINE=1"
)
shift
goto :arg_parse_loop
REM ## arg_parse_done
REM Continues execution after command-line argument parsing completes.
:arg_parse_done

if "%LIBSCRIPT_OFFLINE%"=="1" (
    REM wincheck disable=CMD2013
    set "GEM_OFFLINE=1"
    REM wincheck disable=CMD2013
    set "BUNDLE_LOCAL=true"
)

if "%ACTION%"=="" set ACTION=install
if "%RUBY_VERSION%"=="" set RUBY_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%RUBY_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "RUBY_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "RUBY_INSTALL_METHOD=system"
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
if "%RUBY_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\ruby" ( dir /b "%LIBSCRIPT_HOME%\ruby" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%RUBY_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%RUBY_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%RUBY_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/ruby/ruby" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%RUBY_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%RUBY_VERSION%"=="latest" (set "EXACT_VERSION=%RUBY_VERSION%"
) else if "%RUBY_VERSION%"=="lts" (set "EXACT_VERSION=%RUBY_VERSION%"
) else (
    set "EXACT_VERSION=%RUBY_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%RUBY_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\ruby\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\ruby\%RUBY_VERSION%"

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
if "%RUBY_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading ruby %RUBY_VERSION% to %DOWNLOAD_DIR%\ruby...
    if not exist "%DOWNLOAD_DIR%\ruby" mkdir "%DOWNLOAD_DIR%\ruby"
    if not "%RUBY_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%RUBY_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\ruby\ruby-%RUBY_VERSION%.zip"
    ) else (
        echo RUBY_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%RUBY_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends ruby
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\ruby\%RUBY_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing ruby %RUBY_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\ruby\ruby-%RUBY_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\ruby\ruby-%RUBY_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\ruby\ruby-%RUBY_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\ruby\ruby-%RUBY_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%RUBY_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%RUBY_DOWNLOAD_URL%" "!_LS_TMP!\ruby.zip"
        tar -xf "!_LS_TMP!\ruby.zip" -C "%TARGET_DIR%"
    ) else (
        echo No download URL or cache available for ruby.
        exit /b 1
    )
) else (
    echo ruby %RUBY_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\ruby\%RUBY_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "ruby" "%ACTION%" "%RUBY_VERSION%" "%RUBY_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\ruby\%RUBY_VERSION%\bin\ruby.exe" "%LIBSCRIPT_HOME%\ruby\%RUBY_VERSION%"
exit /b !errorlevel!
