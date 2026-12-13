@echo off
REM # setup_windows.cmd
REM ## Overview
REM Setup script for mamba on Windows. Prepares and configures mamba on native Windows environments.
REM ## Usage
REM Automatically invoked during libscript mamba installation on Windows.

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

where mamba >nul 2>&1
if "%errorlevel%" equ "0" exit /b 0

set "ARCH=64"
if "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "ARCH=arm64"

set "DEST_DIR=%USERPROFILE%\.local\bin"
if not "%PREFIX%"=="" set "DEST_DIR=%PREFIX%"
if not exist "%DEST_DIR%" mkdir "%DEST_DIR%"

set "URL=https://github.com/mamba-org/micromamba-releases/releases/download/2.9.0-0/micromamba-win-%ARCH%.exe"

echo Downloading micromamba (%ARCH%) from %URL%...
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%URL%" "%DEST_DIR%\micromamba.exe"
if errorlevel 1 (
    echo Failed to download micromamba.
    exit /b 1
)

copy /y "%DEST_DIR%\micromamba.exe" "%DEST_DIR%\mamba.exe" >nul

if exist "%DEST_DIR%\mamba.exe" (
    echo mamba installed successfully.
    exit /b 0
)

exit /b 1
