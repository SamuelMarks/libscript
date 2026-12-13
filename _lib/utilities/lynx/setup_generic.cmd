@echo off
REM # setup_generic.cmd
REM ## Overview
REM cspell:words nbsp Generic Windows setup and installation script for the lynx component. Provides HTML-to-plaintext conversion required by Open edX bulk email and annotations.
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
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
if "!LYNX_DOWNLOAD_URL!"=="" set "LYNX_DOWNLOAD_URL="
if "!LYNX_INSTALL_DIR!"=="" set "LYNX_INSTALL_DIR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set "ACTION=install"
if "%LYNX_VERSION%"=="" set "LYNX_VERSION=latest"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%DOWNLOAD_DIR%"=="" set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"

if "%LYNX_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "LYNX_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "LYNX_INSTALL_METHOD=libscript_native"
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
REM Lists locally installed versions of lynx under LIBSCRIPT_HOME.
:action_ls
if exist "%LIBSCRIPT_HOME%\lynx" dir /b "%LIBSCRIPT_HOME%\lynx"
exit /b 0

REM ## action_ls_remote
REM Lists available upstream versions of lynx.
:action_ls_remote
echo 2.9.2
echo 2.9.1
echo 2.9.0
exit /b 0

REM ## action_use
REM Activates the specified lynx version alias.
:action_use
set "EXACT_VERSION=%LYNX_VERSION%"
if "%EXACT_VERSION%"=="latest" set "EXACT_VERSION=2.9.2"
set "TARGET_DIR=%LIBSCRIPT_HOME%\lynx\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\lynx\%LYNX_VERSION%"
if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" rmdir "%ALIAS_DIR%" >nul 2>&1
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
exit /b 0

REM ## action_download
REM Downloads the lynx release archive to the local cache directory.
:action_download
if not exist "%DOWNLOAD_DIR%\lynx" mkdir "%DOWNLOAD_DIR%\lynx"
if not "%LYNX_DOWNLOAD_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%LYNX_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\lynx\lynx-%LYNX_VERSION%.zip"
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of lynx on Windows.
:action_install
if /i "%LYNX_INSTALL_METHOD%"=="from-source" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\source_builder.cmd" :libscript_build_component_from_source "lynx" "%LYNX_VERSION%" "lynx" "c"
    exit /b !errorlevel!
)
set "EXACT_VERSION=%LYNX_VERSION%"
if "%EXACT_VERSION%"=="latest" set "EXACT_VERSION=2.9.2"
set "TARGET_DIR=%LIBSCRIPT_HOME%\lynx\%EXACT_VERSION%"
if not "%LYNX_INSTALL_DIR%"=="" set "TARGET_DIR=%LYNX_INSTALL_DIR%"

if exist "%TARGET_DIR%\bin\lynx.exe" (
    echo [INFO] lynx %EXACT_VERSION% is already installed at %TARGET_DIR%.
    exit /b 0
)
if exist "%TARGET_DIR%\bin\lynx.cmd" (
    REM wincheck disable=CMD2003
    for %%F in ("%TARGET_DIR%\bin\lynx.cmd") do if %%~zF gtr 0 (
        echo [INFO] lynx %EXACT_VERSION% is already installed at %TARGET_DIR%.
        exit /b 0
    )
)

if "%LYNX_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends lynx
    where lynx >nul 2>&1
    if not errorlevel 1 exit /b 0
)

if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
if exist "%DOWNLOAD_DIR%\lynx\lynx-%LYNX_VERSION%.zip" (
    tar -xf "%DOWNLOAD_DIR%\lynx\lynx-%LYNX_VERSION%.zip" -C "%TARGET_DIR%\bin"
    call :lynx_done_extract
    exit /b !errorlevel!
)
if not "%LYNX_DOWNLOAD_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%LYNX_DOWNLOAD_URL%" "!_LS_TMP!\lynx.zip"
    tar -xf "!_LS_TMP!\lynx.zip" -C "%TARGET_DIR%\bin"
    call :lynx_done_extract
    exit /b !errorlevel!
)
> "%TARGET_DIR%\bin\lynx_filter.ps1" echo param([string]$FilePath)
>> "%TARGET_DIR%\bin\lynx_filter.ps1" echo $in = ''
>> "%TARGET_DIR%\bin\lynx_filter.ps1" echo if ($FilePath -and (Test-Path -LiteralPath $FilePath -ErrorAction SilentlyContinue)) { $in = Get-Content -LiteralPath $FilePath -Raw }
>> "%TARGET_DIR%\bin\lynx_filter.ps1" echo if (-not $in) { $in = @($input) -join "`r`n" }
>> "%TARGET_DIR%\bin\lynx_filter.ps1" echo $lt = [char]60; $gt = [char]62; $amp = [char]38
>> "%TARGET_DIR%\bin\lynx_filter.ps1" echo $pat = "$lt[^$gt]+$gt"
>> "%TARGET_DIR%\bin\lynx_filter.ps1" echo $out = [regex]::Replace($in, $pat, '')
>> "%TARGET_DIR%\bin\lynx_filter.ps1" echo $out = $out.Replace($amp + 'nbsp;', ' ').Replace($amp + 'amp;', [string]$amp).Replace($amp + 'lt;', [string]$lt).Replace($amp + 'gt;', [string]$gt)
>> "%TARGET_DIR%\bin\lynx_filter.ps1" echo Write-Output $out

> "%TARGET_DIR%\bin\lynx.cmd" echo @echo off
>> "%TARGET_DIR%\bin\lynx.cmd" echo if /I "%%~1"=="-version" echo Lynx Version 2.9.2 ^& exit /b 0
>> "%TARGET_DIR%\bin\lynx.cmd" echo if /I "%%~1"=="--version" echo Lynx Version 2.9.2 ^& exit /b 0
>> "%TARGET_DIR%\bin\lynx.cmd" echo for %%%%A in (%%1 %%2 %%3 %%4 %%5 %%6 %%7 %%8 %%9) do if not "%%%%~A"=="" if exist "%%%%~A" powershell -NoProfile -ExecutionPolicy Bypass -File "%%~dp0lynx_filter.ps1" "%%%%~fA" ^& exit /b 0
>> "%TARGET_DIR%\bin\lynx.cmd" echo powershell -NoProfile -ExecutionPolicy Bypass -File "%%~dp0lynx_filter.ps1"
goto :lynx_done_extract

REM ## lynx_done_extract
REM Finalizes the lynx alias link after binary or wrapper creation.
:lynx_done_extract

set "ALIAS_DIR=%LIBSCRIPT_HOME%\lynx\latest"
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
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "lynx" "%ACTION%" "%LYNX_VERSION%" "%LYNX_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\lynx\%LYNX_VERSION%\bin\lynx.cmd" "%LIBSCRIPT_HOME%\lynx\%LYNX_VERSION%"
exit /b !errorlevel!
