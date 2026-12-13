@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for huggingface-cli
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
if "!HUGGINGFACE_CLI_DOWNLOAD_URL!"=="" set "HUGGINGFACE_CLI_DOWNLOAD_URL="
if "!HUGGINGFACE_CLI_RELEASES_URL!"=="" set "HUGGINGFACE_CLI_RELEASES_URL="
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%HUGGINGFACE_CLI_VERSION%"=="" set HUGGINGFACE_CLI_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%HUGGINGFACE_CLI_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "HUGGINGFACE_CLI_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "HUGGINGFACE_CLI_INSTALL_METHOD=libscript_native"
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
if "%HUGGINGFACE_CLI_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\huggingface-cli" ( dir /b "%LIBSCRIPT_HOME%\huggingface-cli" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%HUGGINGFACE_CLI_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%HUGGINGFACE_CLI_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%HUGGINGFACE_CLI_RELEASES_URL%"
) else (
    echo ls-remote not fully implemented natively yet.
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%HUGGINGFACE_CLI_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%HUGGINGFACE_CLI_VERSION%"=="latest" (for /f "usebackq tokens=*" %%a in (`call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_resolve_github_tag "https://api.github.com/repos/huggingface/huggingface_hub/releases/latest"`) do set "EXACT_VERSION=%%a"
) else if "%HUGGINGFACE_CLI_VERSION%"=="lts" (for /f "usebackq tokens=*" %%a in (`call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_resolve_github_tag "https://api.github.com/repos/huggingface/huggingface_hub/releases/latest"`) do set "EXACT_VERSION=%%a"
) else (
    set "EXACT_VERSION=%HUGGINGFACE_CLI_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%HUGGINGFACE_CLI_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\huggingface-cli\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\huggingface-cli\%HUGGINGFACE_CLI_VERSION%"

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
if "%HUGGINGFACE_CLI_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading huggingface-cli %HUGGINGFACE_CLI_VERSION% to %DOWNLOAD_DIR%\huggingface-cli...
    if not exist "%DOWNLOAD_DIR%\huggingface-cli" mkdir "%DOWNLOAD_DIR%\huggingface-cli"
    if not "%HUGGINGFACE_CLI_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%HUGGINGFACE_CLI_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\huggingface-cli\huggingface-cli-%HUGGINGFACE_CLI_VERSION%.zip"
    ) else (
        echo HUGGINGFACE_CLI_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%HUGGINGFACE_CLI_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends huggingface-cli
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\huggingface-cli\%HUGGINGFACE_CLI_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing huggingface-cli %HUGGINGFACE_CLI_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\huggingface-cli\huggingface-cli-%HUGGINGFACE_CLI_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\huggingface-cli\huggingface-cli-%HUGGINGFACE_CLI_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\huggingface-cli\huggingface-cli-%HUGGINGFACE_CLI_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\huggingface-cli\huggingface-cli-%HUGGINGFACE_CLI_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%HUGGINGFACE_CLI_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%HUGGINGFACE_CLI_DOWNLOAD_URL%" "!_LS_TMP!\huggingface-cli.zip"
        tar -xf "!_LS_TMP!\huggingface-cli.zip" -C "%TARGET_DIR%"
    ) else (
        if exist "C:\Program Files\Python312" set "PATH=C:\Program Files\Python312;C:\Program Files\Python312\Scripts;!PATH!"
        if exist "%LOCALAPPDATA%\Programs\Python\Python312-arm64" set "PATH=%LOCALAPPDATA%\Programs\Python\Python312-arm64;%LOCALAPPDATA%\Programs\Python\Python312-arm64\Scripts;!PATH!"
        if exist "%LOCALAPPDATA%\Programs\Python\Python312" set "PATH=%LOCALAPPDATA%\Programs\Python\Python312;%LOCALAPPDATA%\Programs\Python\Python312\Scripts;!PATH!"
        where python >nul 2>&1
        if errorlevel 1 (
            set "STACK="
            call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install python latest
            if exist "C:\Program Files\Python312" set "PATH=C:\Program Files\Python312;C:\Program Files\Python312\Scripts;!PATH!"
            if exist "%LOCALAPPDATA%\Programs\Python\Python312-arm64" set "PATH=%LOCALAPPDATA%\Programs\Python\Python312-arm64;%LOCALAPPDATA%\Programs\Python\Python312-arm64\Scripts;!PATH!"
            if exist "%LOCALAPPDATA%\Programs\Python\Python312" set "PATH=%LOCALAPPDATA%\Programs\Python\Python312;%LOCALAPPDATA%\Programs\Python\Python312\Scripts;!PATH!"
        )
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\python_env.cmd" libscript_python_venv "" "%TARGET_DIR%\venv" >nul 2>&1
        if exist "%TARGET_DIR%\venv\Scripts\pip.exe" (
            "%TARGET_DIR%\venv\Scripts\pip.exe" install -q -U "huggingface_hub[cli]" 2>nul || "%TARGET_DIR%\venv\Scripts\pip.exe" install -q -U "huggingface_hub"
            if exist "%TARGET_DIR%\venv\Scripts\huggingface-cli.exe" copy /y "%TARGET_DIR%\venv\Scripts\huggingface-cli.exe" "%TARGET_DIR%\bin\huggingface-cli.exe" >nul 2>&1
            if exist "%TARGET_DIR%\venv\Scripts\hf.exe" copy /y "%TARGET_DIR%\venv\Scripts\hf.exe" "%TARGET_DIR%\bin\hf.exe" >nul 2>&1
        ) else (
            python -m pip install -q -U "huggingface_hub[cli]" 2>nul || python -m pip install -q -U "huggingface_hub"
        )
        if not exist "%TARGET_DIR%\bin\huggingface-cli.cmd" (
            (
                echo @echo off
                echo if exist "%TARGET_DIR%\venv\Scripts\huggingface-cli.exe" ^(
                echo     "%TARGET_DIR%\venv\Scripts\huggingface-cli.exe" %%*
                echo     exit /b %%errorlevel%%
                echo ^)
                echo python -m huggingface_hub.commands.huggingface_cli %%*
            ) > "%TARGET_DIR%\bin\huggingface-cli.cmd"
        )
    )
) else (
    echo huggingface-cli %HUGGINGFACE_CLI_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\huggingface-cli\%HUGGINGFACE_CLI_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "huggingface-cli" "%ACTION%" "%HUGGINGFACE_CLI_VERSION%" "%HUGGINGFACE_CLI_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\huggingface-cli\%HUGGINGFACE_CLI_VERSION%\bin\huggingface-cli.exe" "%LIBSCRIPT_HOME%\huggingface-cli\%HUGGINGFACE_CLI_VERSION%"
exit /b !errorlevel!
