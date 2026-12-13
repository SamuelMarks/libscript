@echo off
REM # setup_generic.cmd
REM ## Overview
REM Generic Windows setup and installation script for NSSM (Non-Sucking Service Manager). Downloads or provisions nssm.exe (Win64) for managing native Windows Services.
REM ## Usage
REM Called internally by setup.cmd / cli.cmd.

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
if "!NSSM_DOWNLOAD_URL!"=="" set "NSSM_DOWNLOAD_URL="
if "!NSSM_INSTALL_DIR!"=="" set "NSSM_INSTALL_DIR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set "ACTION=install"
if "%NSSM_VERSION%"=="" set "NSSM_VERSION=2.24"
if "%NSSM_VERSION%"=="latest" set "NSSM_VERSION=2.24"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%DOWNLOAD_DIR%"=="" set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"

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
REM Lists locally installed versions of nssm under LIBSCRIPT_HOME.
:action_ls
if exist "%LIBSCRIPT_HOME%\nssm" dir /b "%LIBSCRIPT_HOME%\nssm"
exit /b 0

REM ## action_ls_remote
REM Lists available upstream versions of nssm.
:action_ls_remote
echo 2.24
echo 2.23
exit /b 0

REM ## action_use
REM Activates the specified nssm version alias.
:action_use
set "TARGET_DIR=%LIBSCRIPT_HOME%\nssm\%NSSM_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\nssm\latest"
if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" rmdir "%ALIAS_DIR%" >nul 2>&1
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
exit /b 0

REM ## action_download
REM Downloads the nssm Win64 release zip archive to the local cache directory.
:action_download
if not exist "%DOWNLOAD_DIR%\nssm" mkdir "%DOWNLOAD_DIR%\nssm"
set "DL_URL=%NSSM_DOWNLOAD_URL%"
if "%DL_URL%"=="" set "DL_URL=https://nssm.cc/release/nssm-2.24.zip"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%DL_URL%" "%DOWNLOAD_DIR%\nssm\nssm-%NSSM_VERSION%.zip"
exit /b 0

REM ## action_install
REM Installs and configures the requested version of nssm on Windows.
:action_install
set "TARGET_DIR=%LIBSCRIPT_HOME%\nssm\%NSSM_VERSION%"
if not "%NSSM_INSTALL_DIR%"=="" set "TARGET_DIR=%NSSM_INSTALL_DIR%"

if exist "%TARGET_DIR%\bin\nssm.exe" (
    echo [INFO] nssm %NSSM_VERSION% is already installed at %TARGET_DIR%.
    exit /b 0
)

if exist "C:\ProgramData\chocolatey\bin\nssm.exe" (
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    copy /y "C:\ProgramData\chocolatey\bin\nssm.exe" "%TARGET_DIR%\bin\nssm.exe" >nul 2>&1
    exit /b 0
)

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends nssm
if exist "C:\ProgramData\chocolatey\bin\nssm.exe" (
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    copy /y "C:\ProgramData\chocolatey\bin\nssm.exe" "%TARGET_DIR%\bin\nssm.exe" >nul 2>&1
    exit /b 0
)
for /f "delims=" %%N in ('where nssm 2^>nul') do (
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    copy /y "%%~fN" "%TARGET_DIR%\bin\nssm.exe" >nul 2>&1
    exit /b 0
)

REM wincheck disable=CMD3006
if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
set "DL_URL=%NSSM_DOWNLOAD_URL%"
if "%DL_URL%"=="" set "DL_URL=https://github.com/dkxce/NSSM/releases/download/v2.24/nssm-2.24.zip"

if exist "%DOWNLOAD_DIR%\nssm\nssm-%NSSM_VERSION%.zip" (
    tar -xf "%DOWNLOAD_DIR%\nssm\nssm-%NSSM_VERSION%.zip" -C "%TARGET_DIR%" 2>nul
) else (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%DL_URL%" "!_LS_TMP!\nssm.zip"
    if exist "!_LS_TMP!\nssm.zip" tar -xf "!_LS_TMP!\nssm.zip" -C "%TARGET_DIR%" 2>nul
)

if exist "%TARGET_DIR%\nssm-2.24\win64\nssm.exe" (
    copy /y "%TARGET_DIR%\nssm-2.24\win64\nssm.exe" "%TARGET_DIR%\bin\nssm.exe" >nul 2>&1
) else if exist "%TARGET_DIR%\win64\nssm.exe" (
    copy /y "%TARGET_DIR%\win64\nssm.exe" "%TARGET_DIR%\bin\nssm.exe" >nul 2>&1
)

set "ALIAS_DIR=%LIBSCRIPT_HOME%\nssm\latest"
if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" rmdir "%ALIAS_DIR%" >nul 2>&1
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
exit /b 0

REM ## action_service
REM Routes service daemon control actions to the common handler.
:action_service
goto :action_install_service
REM ## action_install_service
REM Registers the component as a persistent system service.
:action_install_service
goto :action_uninstall_service
REM ## action_uninstall_service
REM Removes the registered system service for the component.
:action_uninstall_service
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "nssm" "%ACTION%" "%NSSM_VERSION%" "libscript_native" "" "" "" "%LIBSCRIPT_HOME%\nssm\%NSSM_VERSION%\bin\nssm.exe" "%LIBSCRIPT_HOME%\nssm\%NSSM_VERSION%"
exit /b !errorlevel!
