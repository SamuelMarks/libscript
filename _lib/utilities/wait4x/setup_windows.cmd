@echo off
REM # setup_windows.cmd
REM ## Overview
REM Setup script for wait4x on Windows. Prepares and configures wait4x on native Windows environments.
REM ## Usage
REM Automatically invoked during libscript wait4x installation on Windows.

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
if "!PREFIX!"=="" set "PREFIX="
if "!WAIT4X_VERSION!"=="" set "WAIT4X_VERSION="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

set "VERSION=%WAIT4X_VERSION%"
if "%VERSION%"=="" set "VERSION=v3.7.1"
if "%VERSION%"=="latest" set "VERSION=v3.7.1"

set "ARCH=amd64"
if "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "ARCH=arm64"

set "URL=https://github.com/wait4x/wait4x/releases/download/%VERSION%/wait4x-windows-%ARCH%.tar.gz"
set "DEST_DIR=%USERPROFILE%\.local\bin"
if not "%PREFIX%"=="" set "DEST_DIR=%PREFIX%"
if not exist "%DEST_DIR%" mkdir "%DEST_DIR%"

set "TEMP_TAR=!_LS_TMP!\wait4x.tar.gz"

echo Downloading wait4x %VERSION% (%ARCH%) from %URL%...
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%URL%" "%TEMP_TAR%"
if errorlevel 1 (
    echo Failed to download wait4x.
    exit /b 1
)

tar -xzf "%TEMP_TAR%" -C "%DEST_DIR%"
del "%TEMP_TAR%" >nul 2>&1

if exist "%DEST_DIR%\wait4x.exe" (
    echo wait4x installed successfully to %DEST_DIR%.
    exit /b 0
)

echo Failed to install wait4x.
exit /b 1
