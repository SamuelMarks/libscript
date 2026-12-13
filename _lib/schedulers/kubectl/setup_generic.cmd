@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for kubectl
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
if "!KUBECTL_RELEASES_URL!"=="" set "KUBECTL_RELEASES_URL="
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%KUBECTL_VERSION%"=="" set KUBECTL_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%KUBECTL_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "KUBECTL_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "KUBECTL_INSTALL_METHOD=libscript_native"
    )
)

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
goto :action_install

REM ## action_ls
REM Lists all locally installed versions of the component under LIBSCRIPT_HOME.
:action_ls
if "%KUBECTL_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
dir /b "%LIBSCRIPT_HOME%\kubectl\" 2>nul
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%KUBECTL_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%KUBECTL_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%KUBECTL_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/kubectl" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%KUBECTL_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "kubectl" "default" "%KUBECTL_VERSION%"
exit /b 0

REM ## action_download
REM Downloads the component release archive into the local offline cache directory.
:action_download
if "%KUBECTL_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading kubectl %KUBECTL_VERSION% to %DOWNLOAD_DIR%\kubectl...
    if not exist "%DOWNLOAD_DIR%\kubectl" mkdir "%DOWNLOAD_DIR%\kubectl"
    if not "%KUBECTL_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%KUBECTL_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\kubectl\kubectl-%KUBECTL_VERSION%.zip"
    ) else (
        echo KUBECTL_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%VERSION%"=="" set "VERSION=%KUBECTL_VERSION%"
if exist "%LIBSCRIPT_HOME%\kubectl\%VERSION%\bin\kubectl.exe" (
    echo [INFO] kubectl %VERSION% is already installed.
    exit /b 0
)
if "%KUBECTL_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends kubectl
    exit /b !errorlevel!
)
set "TARGET_DIR=%LIBSCRIPT_HOME%\kubectl\%VERSION%"
if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
set "_KVER=1.31.0"
if not "%VERSION%"=="latest" if not "%VERSION%"=="lts" if not "%VERSION%"=="" set "_KVER=%VERSION%"
set "_KARCH=amd64"
if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "_KARCH=arm64"
if "%KUBECTL_DOWNLOAD_URL%"=="" set "KUBECTL_DOWNLOAD_URL=https://dl.k8s.io/release/v!_KVER!/bin/windows/!_KARCH!/kubectl.exe"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!KUBECTL_DOWNLOAD_URL!" "%TARGET_DIR%\bin\kubectl.exe"
exit /b !errorlevel!
