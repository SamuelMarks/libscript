@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for ollama with reuse-else-create semantics.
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
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
if "!LIBSCRIPT_DRY_RUN!"=="" set "LIBSCRIPT_DRY_RUN="
if "!OLLAMA_DOWNLOAD_URL!"=="" set "OLLAMA_DOWNLOAD_URL="
if "!OLLAMA_RELEASES_URL!"=="" set "OLLAMA_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%OLLAMA_VERSION%"=="" set OLLAMA_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%OLLAMA_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "OLLAMA_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "OLLAMA_INSTALL_METHOD=libscript_native"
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
if "%ACTION%"=="configure" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="override-env" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="ensure-models" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="prune-models" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="install-service" (call :action_install_service & exit /b !errorlevel!)
if "%ACTION%"=="uninstall-service" (call :action_uninstall_service & exit /b !errorlevel!)
goto :action_install

REM ## find_existing_ollama
REM Checks LIBSCRIPT_HOME and system PATH for an existing ollama.exe binary.
:find_existing_ollama
if exist "%LIBSCRIPT_HOME%\ollama\%OLLAMA_VERSION%\bin\ollama.exe" exit /b 0
if exist "%LIBSCRIPT_HOME%\ollama\default\bin\ollama.exe" exit /b 0
where ollama >nul 2>&1
if not errorlevel 1 exit /b 0
exit /b 1

REM ## configure_cpu_amx_and_verify_gemma
REM Exports GGML_BACKEND_AMX=0 and OLLAMA_LLM_LIBRARY=cpu_avx2 on CPU-only Windows hosts and verifies authentic gemma:2b weights.
:configure_cpu_amx_and_verify_gemma
if "%GGML_BACKEND_AMX%"=="" set "GGML_BACKEND_AMX=0"
where nvidia-smi >nul 2>&1
if errorlevel 1 (
    if "%OLLAMA_LLM_LIBRARY%"=="" set "OLLAMA_LLM_LIBRARY=cpu_avx2"
    if "%OLLAMA_NUM_GPU%"=="" set "OLLAMA_NUM_GPU=0"
)
if "%LIBSCRIPT_DRY_RUN%"=="1" exit /b 0
where ollama >nul 2>&1
if errorlevel 1 exit /b 0
set "_CAVG_GEMMA_ID="
set "_CAVG_LLAMA_ID="
for /f "skip=1 tokens=1,2" %%A in ('ollama list 2^>nul') do (
    if /i "%%A"=="gemma:2b" set "_CAVG_GEMMA_ID=%%B"
    if /i "%%A"=="llama3.2:1b" set "_CAVG_LLAMA_ID=%%B"
)
if not "!_CAVG_GEMMA_ID!"=="" if not "!_CAVG_LLAMA_ID!"=="" (
    if /i "!_CAVG_GEMMA_ID!"=="!_CAVG_LLAMA_ID!" (
        echo [WARN] [OLLAMA] Restoring authentic 'gemma:2b' weights after detecting alias... >&2
        ollama rm "gemma:2b" >nul 2>&1
        ollama pull "gemma:2b"
    )
)
exit /b 0

REM ## action_ls
REM Lists all locally installed versions of the component under LIBSCRIPT_HOME.
:action_ls
if "%OLLAMA_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\ollama" ( dir /b "%LIBSCRIPT_HOME%\ollama" )
exit /b 0

REM ## resolve_ollama_win_url
REM Resolves the exact Ollama version, Windows architecture (amd64 or arm64), and default GitHub release archive URL.
:resolve_ollama_win_url
set "_ARCH=amd64"
if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "_ARCH=arm64"
set "_VER=%OLLAMA_VERSION%"
if /i "!_VER!"=="latest" set "_VER="
if /i "!_VER!"=="lts" set "_VER="
if /i "!_VER!"=="stable" set "_VER="
if "!_VER!"=="" (
    for /f "delims=" %%T in ('call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_resolve_github_tag "https://api.github.com/repos/ollama/ollama/releases/latest" 2^>nul') do if "!_VER!"=="" set "_VER=%%T"
)
if "!_VER!"=="" set "_VER=0.21.0"
if defined _VER (
    if /i "!_VER:~0,1!"=="v" set "_VER=!_VER:~1!"
)
set "_OL_WIN_URL=%OLLAMA_DOWNLOAD_URL%"
if "!_OL_WIN_URL!"=="" set "_OL_WIN_URL=https://github.com/ollama/ollama/releases/download/v!_VER!/ollama-windows-!_ARCH!.zip"
exit /b 0

REM ## is_semver_tag
REM Returns 0 if %~1 matches a vX.Y.Z semver tag.
:is_semver_tag
echo.%~1| findstr /R "^v[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*$" >nul 2>&1
exit /b !ERRORLEVEL!

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%OLLAMA_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%OLLAMA_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%OLLAMA_RELEASES_URL%"
    exit /b 0
)
set "_OL_LS_OK=0"
where git >nul 2>&1
if not errorlevel 1 (
    for /f "tokens=2" %%R in ('git ls-remote --tags --refs "https://github.com/ollama/ollama.git" 2^>nul') do (
        set "_OL_REF=%%~nxR"
        call :is_semver_tag "!_OL_REF!"
        if not errorlevel 1 (
            echo.!_OL_REF!
            set "_OL_LS_OK=1"
        )
    )
)
if "!_OL_LS_OK!"=="0" (
    set "_OL_TAG="
    for /f "delims=" %%T in ('call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_resolve_github_tag "https://api.github.com/repos/ollama/ollama/releases/latest" 2^>nul') do if "!_OL_TAG!"=="" set "_OL_TAG=%%T"
    if not "!_OL_TAG!"=="" (
        echo.v!_OL_TAG!
    ) else (
        echo.v0.21.0
    )
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%OLLAMA_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%OLLAMA_VERSION%"=="latest" (set "EXACT_VERSION=%OLLAMA_VERSION%"
) else if "%OLLAMA_VERSION%"=="lts" (set "EXACT_VERSION=%OLLAMA_VERSION%"
) else (
    set "EXACT_VERSION=%OLLAMA_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%OLLAMA_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\ollama\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\ollama\%OLLAMA_VERSION%"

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
REM Downloads the ollama release archive into the local download cache.
:action_download
if "%OLLAMA_INSTALL_METHOD%"=="libscript_native" (
    if not "%FORCE_REINSTALL%"=="1" (
        call :find_existing_ollama
        if not errorlevel 1 (
            echo [REUSE] ollama is already installed; skipping download.
            exit /b 0
        )
    )
    call :resolve_ollama_win_url
    echo Downloading ollama !_VER! from !_OL_WIN_URL! to %DOWNLOAD_DIR%\ollama...
    if not exist "%DOWNLOAD_DIR%\ollama" mkdir "%DOWNLOAD_DIR%\ollama"
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_OL_WIN_URL!" "%DOWNLOAD_DIR%\ollama\ollama-%OLLAMA_VERSION%.zip"
)
exit /b 0

REM ## action_install
REM Installs the requested ollama version using the configured installation method.
:action_install
if not "%FORCE_REINSTALL%"=="1" (
    call :find_existing_ollama
    if not errorlevel 1 (
        call :configure_cpu_amx_and_verify_gemma
        echo [REUSE] ollama ^(%OLLAMA_VERSION%^) is already installed.
        exit /b 0
    )
)
if "%OLLAMA_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends ollama
    set "_SYS_RC=!errorlevel!"
    call :configure_cpu_amx_and_verify_gemma
    exit /b !_SYS_RC!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\ollama\%OLLAMA_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing ollama %OLLAMA_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\ollama\ollama-%OLLAMA_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\ollama\ollama-%OLLAMA_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\ollama\ollama-%OLLAMA_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\ollama\ollama-%OLLAMA_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else (
        call :resolve_ollama_win_url
        echo Downloading ollama !_VER! from !_OL_WIN_URL!...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_OL_WIN_URL!" "!_LS_TMP!\ollama.zip"
        if not exist "!_LS_TMP!\ollama.zip" (
            echo Failed to download ollama from !_OL_WIN_URL!. 1>&2
            exit /b 1
        )
        tar -xf "!_LS_TMP!\ollama.zip" -C "%TARGET_DIR%"
        if exist "%TARGET_DIR%\ollama.exe" if not exist "%TARGET_DIR%\bin\ollama.exe" (
            copy /y "%TARGET_DIR%\ollama.exe" "%TARGET_DIR%\bin\ollama.exe" >nul 2>&1
        )
        del /f /q "!_LS_TMP!\ollama.zip" >nul 2>&1
    )
) else (
    echo ollama %OLLAMA_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\ollama\%OLLAMA_VERSION%"
if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" (
        dir /al "%ALIAS_DIR%" >nul 2>&1
        if not errorlevel 1 rmdir "%ALIAS_DIR%" >nul 2>&1
    )
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
call :configure_cpu_amx_and_verify_gemma
exit /b 0

REM ## action_service
REM Routes service daemon control actions (start, stop, restart, status, configure, ensure-models, prune-models) to service.cmd.
:action_service
call :configure_cpu_amx_and_verify_gemma
if exist "%SCRIPT_DIR%\service.cmd" (
    set "STACK="
    call "%SCRIPT_DIR%\service.cmd" "%ACTION%" %*
    exit /b !errorlevel!
)
REM wincheck disable=CMD3005
REM ## action_install_service
REM Registers and configures the component as a persistent system service.
:action_install_service
goto :action_uninstall_service
REM ## action_uninstall_service
REM Stops and removes the registered system service for the component.
:action_uninstall_service
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "ollama" "%ACTION%" "%OLLAMA_VERSION%" "%OLLAMA_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\ollama\%OLLAMA_VERSION%\bin\ollama.exe" "%LIBSCRIPT_HOME%\ollama\%OLLAMA_VERSION%"
exit /b !errorlevel!
