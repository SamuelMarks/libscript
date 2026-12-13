@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for nodejs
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
if "!FORCE_REINSTALL!"=="" set "FORCE_REINSTALL="
if "!LIBSCRIPT_CACHE_DIR!"=="" set "LIBSCRIPT_CACHE_DIR="
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="
if "!NODEJS_DOWNLOAD_URL!"=="" set "NODEJS_DOWNLOAD_URL="
if "!NODEJS_RELEASES_URL!"=="" set "NODEJS_RELEASES_URL="
if "!NPM_CACHE!"=="" set "NPM_CACHE="
if "!YARN_OFFLINE_MIRROR!"=="" set "YARN_OFFLINE_MIRROR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
call :arg_parse_loop %*
goto :arg_parse_done

REM Parse offline and npm options
REM ## arg_parse_loop
REM Parses command-line arguments and populates configuration variables.
:arg_parse_loop
if "%~1"=="" exit /b 0
set "_NAP_SHIFT=1"
if /i "%~1"=="--offline" set "LIBSCRIPT_OFFLINE=1"
if /i "%~1"=="-o" set "LIBSCRIPT_OFFLINE=1"
if /i "%~1"=="--npm-cache" (
    set "NPM_CACHE=%~2"
    set "_NAP_SHIFT=2"
)
if /i "%~1"=="--yarn-offline-mirror" (
    set "YARN_OFFLINE_MIRROR=%~2"
    set "_NAP_SHIFT=2"
)
if "!_NAP_SHIFT!"=="2" (
    shift
    shift
) else (
    shift
)
goto :arg_parse_loop
REM ## arg_parse_done
REM Continues execution after command-line argument parsing completes.
:arg_parse_done

if "%LIBSCRIPT_OFFLINE%"=="1" (
    REM wincheck disable=CMD2013
    set "npm_config_offline=true"
    REM wincheck disable=CMD2013
    set "npm_config_prefer_offline=true"
    if "%NPM_CACHE%"=="" (
        if not "%LIBSCRIPT_CACHE_DIR%"=="" (
            set "NPM_CACHE=%LIBSCRIPT_CACHE_DIR%\npm"
        ) else (
            set "NPM_CACHE=!LIBSCRIPT_ROOT_DIR!\cache\npm"
        )
    )
    REM wincheck disable=CMD2013
    set "npm_config_cache=%NPM_CACHE%"
    if "%YARN_OFFLINE_MIRROR%"=="" set "YARN_OFFLINE_MIRROR=%NPM_CACHE%"
)

if "%ACTION%"=="" set ACTION=install
if "%NODEJS_VERSION%"=="" set NODEJS_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method (default natively handled by libscript)
if "%NODEJS_INSTALL_METHOD%"=="" (
    set "NODEJS_INSTALL_METHOD=libscript_native"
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

REM ## find_local_matching_nodejs
REM Checks LIBSCRIPT_HOME\nodejs for an existing Node.js installation matching NODEJS_VERSION.
:find_local_matching_nodejs
set "_FLM_DIR="
set "_FLM_REQ=%NODEJS_VERSION%"
set "_FLM_REQ=!_FLM_REQ:v=!"
set "_FLM_REQ=!_FLM_REQ:.x=!"
if exist "%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%\bin\node.exe" (
    set "_FLM_DIR=%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%"
    exit /b 0
)
if exist "%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%\node.exe" (
    set "_FLM_DIR=%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%"
    exit /b 0
)
if exist "%LIBSCRIPT_HOME%\nodejs" (
    for /d %%D in ("%LIBSCRIPT_HOME%\nodejs\*") do (
        set "_CAND_NODE="
        if exist "%%~fD\bin\node.exe" set "_CAND_NODE=%%~fD\bin\node.exe"
        if exist "%%~fD\node.exe" set "_CAND_NODE=%%~fD\node.exe"
        if defined _CAND_NODE (
            for /f "delims=" %%V in ('"!_CAND_NODE!" -v 2^>nul') do (
                set "_NV=%%V"
                set "_NV=!_NV:v=!"
                if /i "!_FLM_REQ!"=="latest" (
                    set "_FLM_DIR=%%~fD"
                    exit /b 0
                )
                if /i "!_FLM_REQ!"=="lts" (
                    set "_FLM_DIR=%%~fD"
                    exit /b 0
                )
                call :starts_with_node_ver "!_NV!" "!_FLM_REQ!."
                if not errorlevel 1 (
                    set "_FLM_DIR=%%~fD"
                    exit /b 0
                )
            )
        )
    )
)
exit /b 1

REM ## starts_with_node_ver
REM Returns 0 if version string %~1 begins with prefix %~2.
:starts_with_node_ver
echo.%~1| findstr /b /c:"%~2" >nul 2>&1
exit /b !ERRORLEVEL!

REM ## action_ls
REM Lists all locally installed versions of the component under LIBSCRIPT_HOME.
:action_ls
if "%NODEJS_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\nodejs" ( dir /b "%LIBSCRIPT_HOME%\nodejs" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download from https://nodejs.org/dist/index.json.
:action_ls_remote
if "%NODEJS_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
set "_NODE_IDX_URL=%NODEJS_RELEASES_URL%"
if "!_NODE_IDX_URL!"=="" set "_NODE_IDX_URL=https://nodejs.org/dist/index.json"
set "_NODE_JQ="
where jq >nul 2>&1 && set "_NODE_JQ=jq"
if "!_NODE_JQ!"=="" (
    if exist "%LIBSCRIPT_HOME%\bin\jq.exe" set "_NODE_JQ=%LIBSCRIPT_HOME%\bin\jq.exe"
    if "!_NODE_JQ!"=="" if exist "%LIBSCRIPT_HOME%\jq\default\bin\jq.exe" set "_NODE_JQ=%LIBSCRIPT_HOME%\jq\default\bin\jq.exe"
)
if "!_NODE_JQ!"=="" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install jq latest >nul 2>&1
    where jq >nul 2>&1 && set "_NODE_JQ=jq"
    if "!_NODE_JQ!"=="" if exist "%LIBSCRIPT_HOME%\bin\jq.exe" set "_NODE_JQ=%LIBSCRIPT_HOME%\bin\jq.exe"
    if "!_NODE_JQ!"=="" if exist "%LIBSCRIPT_HOME%\jq\default\bin\jq.exe" set "_NODE_JQ=%LIBSCRIPT_HOME%\jq\default\bin\jq.exe"
)
set "_NODE_IDX_TMP=!_LS_TMP!\ls_node_index_!RANDOM!_!RANDOM!.json"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_NODE_IDX_URL!" "!_NODE_IDX_TMP!" "SKIP" >nul 2>&1
if not exist "!_NODE_IDX_TMP!" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "!_NODE_IDX_URL!" > "!_NODE_IDX_TMP!" 2>nul
)
if exist "!_NODE_IDX_TMP!" (
    if not "!_NODE_JQ!"=="" (
        "!_NODE_JQ!" -r --arg v "v" ".[].version | ltrimstr($v)" "!_NODE_IDX_TMP!" 2>nul
    ) else (
        findstr /C:"version" "!_NODE_IDX_TMP!"
    )
    del /f /q "!_NODE_IDX_TMP!" >nul 2>&1
    exit /b 0
)
echo 22.14.0
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%NODEJS_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%NODEJS_VERSION%"=="latest" (set "EXACT_VERSION=%NODEJS_VERSION%"
) else if "%NODEJS_VERSION%"=="lts" (set "EXACT_VERSION=%NODEJS_VERSION%"
) else (
    set "EXACT_VERSION=%NODEJS_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%NODEJS_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\nodejs\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%"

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
if "%NODEJS_INSTALL_METHOD%"=="libscript_native" (
    if not "%FORCE_REINSTALL%"=="1" (
        call :find_local_matching_nodejs
        if not errorlevel 1 (
            echo [REUSE] Node.js %NODEJS_VERSION% is already installed locally; skipping download.
            exit /b 0
        )
    )
    echo Downloading nodejs %NODEJS_VERSION% to %DOWNLOAD_DIR%\nodejs...
    if not exist "%DOWNLOAD_DIR%\nodejs" mkdir "%DOWNLOAD_DIR%\nodejs"
    if not "%NODEJS_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%NODEJS_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\nodejs\nodejs-%NODEJS_VERSION%.zip"
    ) else (
        echo NODEJS_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if not "%FORCE_REINSTALL%"=="1" (
    call :find_local_matching_nodejs
    if not errorlevel 1 (
        set "ALIAS_DIR=%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%"
        if not "!_FLM_DIR!"=="!ALIAS_DIR!" (
            if exist "!ALIAS_DIR!" rmdir "!ALIAS_DIR!" 2>nul
            mklink /J "!ALIAS_DIR!" "!_FLM_DIR!" >nul 2>&1
        )
        set "DEFAULT_DIR=%LIBSCRIPT_HOME%\nodejs\default"
        if not "!_FLM_DIR!"=="!DEFAULT_DIR!" (
            if exist "!DEFAULT_DIR!" rmdir "!DEFAULT_DIR!" 2>nul
            mklink /J "!DEFAULT_DIR!" "!_FLM_DIR!" >nul 2>&1
        )
        echo [REUSE] nodejs %NODEJS_VERSION% is already installed at !_FLM_DIR!.
        exit /b 0
    )
)
if "%NODEJS_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends nodejs
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%"
set "_NODE_INSTALLED=0"
if exist "%TARGET_DIR%\bin\node.exe" set "_NODE_INSTALLED=1"
if exist "%TARGET_DIR%\node.exe" set "_NODE_INSTALLED=1"
if "!_NODE_INSTALLED!"=="0" (
    echo Installing nodejs %NODEJS_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    set "_NODE_CACHED="
    if defined LIBSCRIPT_CACHE_DIR (
        for %%Z in ("!LIBSCRIPT_CACHE_DIR!\runtimes\node*.zip") do set "_NODE_CACHED=%%~fZ"
    )
    if exist "!LIBSCRIPT_ROOT_DIR!\cache\runtimes" (
        for %%Z in ("!LIBSCRIPT_ROOT_DIR!\cache\runtimes\node*.zip") do set "_NODE_CACHED=%%~fZ"
    )
    if defined _NODE_CACHED (
        echo Extracting Node.js from offline cache !_NODE_CACHED!...
        tar -xf "!_NODE_CACHED!" -C "%TARGET_DIR%" "--strip-components=1" 2>nul || tar -xf "!_NODE_CACHED!" -C "%TARGET_DIR%"
        if exist "%TARGET_DIR%\node.exe" copy /y "%TARGET_DIR%\node.exe" "%TARGET_DIR%\bin\node.exe" >nul 2>&1
    ) else if exist "%DOWNLOAD_DIR%\nodejs\nodejs-%NODEJS_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\nodejs\nodejs-%NODEJS_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\nodejs\nodejs-%NODEJS_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\nodejs\nodejs-%NODEJS_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%NODEJS_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%NODEJS_DOWNLOAD_URL%" "!_LS_TMP!\nodejs.zip"
        tar -xf "!_LS_TMP!\nodejs.zip" -C "%TARGET_DIR%"
    ) else (
        set "_NODE_ARCH=x64"
        if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "_NODE_ARCH=arm64"
        set "_NODE_VER=%NODEJS_VERSION%"
        if /i "!_NODE_VER!"=="latest" set "_NODE_VER=v22.14.0"
        if /i "!_NODE_VER!"=="lts" set "_NODE_VER=v22.14.0"
        if /i "!_NODE_VER!"=="22" set "_NODE_VER=v22.14.0"
        if /i "!_NODE_VER!"=="22.x" set "_NODE_VER=v22.14.0"
        if /i "!_NODE_VER!"=="20" set "_NODE_VER=v20.18.0"
        if /i "!_NODE_VER!"=="20.x" set "_NODE_VER=v20.18.0"
        if not "!_NODE_VER:~0,1!"=="v" set "_NODE_VER=v!_NODE_VER!"
        set "_NODE_URL=https://nodejs.org/dist/!_NODE_VER!/node-!_NODE_VER!-win-!_NODE_ARCH!.zip"
        echo Downloading Node.js from !_NODE_URL!...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_NODE_URL!" "!_LS_TMP!\nodejs.zip"
        set "_NODE_DL_OK=0"
        if not errorlevel 1 (
            if exist "!_LS_TMP!\nodejs.zip" set "_NODE_DL_OK=1"
        )
        if "!_NODE_DL_OK!"=="1" (
            tar -xf "!_LS_TMP!\nodejs.zip" -C "%TARGET_DIR%" "--strip-components=1" 2>nul || tar -xf "!_LS_TMP!\nodejs.zip" -C "%TARGET_DIR%"
            if exist "%TARGET_DIR%\node.exe" copy /y "%TARGET_DIR%\node.exe" "%TARGET_DIR%\bin\node.exe" >nul 2>&1
            del /f /q "!_LS_TMP!\nodejs.zip" 2>nul
        ) else (
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends nodejs
        )
    )
) else (
    echo nodejs %NODEJS_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%"
if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" (
        dir /al "%ALIAS_DIR%" >nul 2>&1
        if not errorlevel 1 rmdir "%ALIAS_DIR%" >nul 2>&1
    )
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
set "DEFAULT_DIR=%LIBSCRIPT_HOME%\nodejs\default"
if not "%TARGET_DIR%"=="%DEFAULT_DIR%" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "nodejs" "default" "%NODEJS_VERSION%"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "nodejs" "%ACTION%" "%NODEJS_VERSION%" "%NODEJS_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%\bin\nodejs.exe" "%LIBSCRIPT_HOME%\nodejs\%NODEJS_VERSION%"
exit /b !errorlevel!
