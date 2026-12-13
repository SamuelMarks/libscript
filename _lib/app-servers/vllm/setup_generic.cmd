@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for vllm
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
if "!VLLM_DOWNLOAD_URL!"=="" set "VLLM_DOWNLOAD_URL="
if "!VLLM_RELEASES_URL!"=="" set "VLLM_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%VLLM_VERSION%"=="" set VLLM_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%VLLM_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "VLLM_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "VLLM_INSTALL_METHOD=libscript_native"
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
if "%VLLM_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\vllm" ( dir /b "%LIBSCRIPT_HOME%\vllm" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%VLLM_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%VLLM_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%VLLM_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/vllm-project/vllm" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%VLLM_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%VLLM_VERSION%"=="latest" (set "EXACT_VERSION=%VLLM_VERSION%"
) else if "%VLLM_VERSION%"=="lts" (set "EXACT_VERSION=%VLLM_VERSION%"
) else (
    set "EXACT_VERSION=%VLLM_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%VLLM_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\vllm\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\vllm\%VLLM_VERSION%"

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
REM Downloads the vllm release archive into the local download cache.
:action_download
if "%VLLM_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading vllm %VLLM_VERSION% to %DOWNLOAD_DIR%\vllm...
    if not exist "%DOWNLOAD_DIR%\vllm" mkdir "%DOWNLOAD_DIR%\vllm"
    if not "%VLLM_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%VLLM_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\vllm\vllm-%VLLM_VERSION%.zip"
    ) else (
        echo VLLM_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs the requested vllm version using the configured installation method.
:action_install
if "%VLLM_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends vllm
    exit /b !errorlevel!
)

if "%VLLM_VERSION%"=="latest" (set "EXACT_VERSION=%VLLM_VERSION%"
) else if "%VLLM_VERSION%"=="lts" (set "EXACT_VERSION=%VLLM_VERSION%"
) else (
    set "EXACT_VERSION=%VLLM_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%VLLM_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\vllm\%EXACT_VERSION%"
if exist "%TARGET_DIR%\Scripts" (
    echo vllm %VLLM_VERSION% is already installed.
    call :create_alias
    exit /b !errorlevel!
)

echo Installing vllm %VLLM_VERSION% natively to %TARGET_DIR%...
call "!LIBSCRIPT_ROOT_DIR!\engine\common\python_env.cmd" libscript_python_venv "%TARGET_DIR%"

if "%EXACT_VERSION%"=="latest" (
    "%TARGET_DIR%\Scripts\pip.exe" install --upgrade vllm
) else (
    "%TARGET_DIR%\Scripts\pip.exe" install "vllm==%EXACT_VERSION%"
)

if not errorlevel 1 (
    call :create_alias
    exit /b !errorlevel!
)

if /i not "%VLLM_INSTALL_METHOD%"=="from-source" (
    echo Failed to install vllm via pip ^(set VLLM_INSTALL_METHOD=from-source to build from source^).
    exit /b 1
)
echo Failed to install vllm via pip. Building from source...
set "VLLM_SRC_DIR=%DOWNLOAD_DIR%\vllm-src"
if not exist "%VLLM_SRC_DIR%\.git" (
    if exist "%VLLM_SRC_DIR%" rmdir /s /q "%VLLM_SRC_DIR%" >nul 2>&1
    git clone "https://github.com/vllm-project/vllm.git" "%VLLM_SRC_DIR%"
) else (
    echo vLLM source already present, pulling latest...
    pushd "%VLLM_SRC_DIR%"
    git fetch --all
    git reset --hard @{upstream}
    popd
)
pushd "%VLLM_SRC_DIR%"
if not "%EXACT_VERSION%"=="latest" (
    git checkout "v%EXACT_VERSION%" || git checkout "%EXACT_VERSION%"
)
"%TARGET_DIR%\Scripts\pip.exe" install -e .
if errorlevel 1 (
    echo Failed to build vllm from source.
    popd
    exit /b 1
)
popd
goto :create_alias

REM ## create_alias
REM Creates the version alias directory or junction for the installed component.
:create_alias
set "ALIAS_DIR=%LIBSCRIPT_HOME%\vllm\%VLLM_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "vllm" "%ACTION%" "%VLLM_VERSION%" "%VLLM_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\vllm\%VLLM_VERSION%\bin\vllm.exe" "%LIBSCRIPT_HOME%\vllm\%VLLM_VERSION%"
exit /b !errorlevel!
