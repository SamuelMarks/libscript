@echo off
REM # paths.cmd
REM ## Overview
REM Filesystem path resolution and canonicalization utilities for LibScript.
REM ## Usage
REM Call this script to resolve DOWNLOAD_DIR, DATA_DIR, BIN_DIR, and LOGS_DIR for a component.

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
        exit /b 0
    )
)
set "STACK=%STACK%:!THIS_FILE!:"

set "SCRIPT_DIR=%~dp0"
if "!SCRIPT_DIR:~-1!"=="\" set "SCRIPT_DIR=!SCRIPT_DIR:~0,-1!"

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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!_SCRIPT_DIR_NAME!"=="" set "_SCRIPT_DIR_NAME="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
goto :resolve_component_paths

REM ## resolve_component_paths
REM Computes standard installation, binary, configuration, and data paths for a component.
:resolve_component_paths
if "%PACKAGE_NAME%"=="" (
    if not "%_SCRIPT_DIR_NAME%"=="" (
        for %%I in ("%_SCRIPT_DIR_NAME%") do set "PACKAGE_NAME=%%~nxI"
    ) else (
        for %%I in ("%CD%") do set "PACKAGE_NAME=%%~nxI"
    )
)

set "DOS83_COMP=!PACKAGE_NAME!"
if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" (
    set "_PTH_D83_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" :libscript_dos83_comp "!PACKAGE_NAME!" >nul 2>&1
    set "STACK=!_PTH_D83_ST!"
)
set "_PKG_DIR_SEG=!DOS83_COMP!"

if "!LIBSCRIPT_ROOT_DIR!"=="" (
    set "SCRIPT_DIR=%~dp0"
    if "!SCRIPT_DIR:~-1!"=="\" set "SCRIPT_DIR=!SCRIPT_DIR:~0,-1!"
)

if "%LIBSCRIPT_CACHE_DIR%"=="" set "LIBSCRIPT_CACHE_DIR=!LIBSCRIPT_ROOT_DIR!\cache"
if "%LIBSCRIPT_DOWNLOAD_DIR%"=="" if not "%DOWNLOAD_DIR%"=="" set "LIBSCRIPT_DOWNLOAD_DIR=%DOWNLOAD_DIR%"
if "%LIBSCRIPT_DOWNLOAD_DIR%"=="" set "LIBSCRIPT_DOWNLOAD_DIR=%LIBSCRIPT_CACHE_DIR%\downloads"
if "%DOWNLOAD_DIR%"=="" set "DOWNLOAD_DIR=%LIBSCRIPT_DOWNLOAD_DIR%\%PACKAGE_NAME%"

if "%LIBSCRIPT_DATA_DIR%"=="" set "LIBSCRIPT_DATA_DIR=!_LS_TMP!\libscript_data"
if "%DATA_DIR%"=="" set "DATA_DIR=%LIBSCRIPT_DATA_DIR%\!_PKG_DIR_SEG!"
if "%BIN_DIR%"=="" set "BIN_DIR=%DATA_DIR%\bin"

if "%LIBSCRIPT_LOG_DIR%"=="" if not "%LIBSCRIPT_LOGS_DIR%"=="" set "LIBSCRIPT_LOG_DIR=%LIBSCRIPT_LOGS_DIR%"
if "%LIBSCRIPT_LOG_DIR%"=="" set "LIBSCRIPT_LOG_DIR=!_LS_TMP!\libscript_logs"
set "LIBSCRIPT_LOGS_DIR=%LIBSCRIPT_LOG_DIR%"
if "%LOGS_DIR%"=="" set "LOGS_DIR=%LIBSCRIPT_LOG_DIR%\!_PKG_DIR_SEG!"

if not exist "%DOWNLOAD_DIR%" mkdir "%DOWNLOAD_DIR%" >nul 2>&1
if not exist "%DATA_DIR%" mkdir "%DATA_DIR%" >nul 2>&1
if not exist "%BIN_DIR%" mkdir "%BIN_DIR%" >nul 2>&1
if not exist "%LOGS_DIR%" mkdir "%LOGS_DIR%" >nul 2>&1

endlocal & set "LIBSCRIPT_CACHE_DIR=%LIBSCRIPT_CACHE_DIR%" & set "LIBSCRIPT_DOWNLOAD_DIR=%LIBSCRIPT_DOWNLOAD_DIR%" & set "DOWNLOAD_DIR=%DOWNLOAD_DIR%" & set "LIBSCRIPT_DATA_DIR=%LIBSCRIPT_DATA_DIR%" & set "DATA_DIR=%DATA_DIR%" & set "BIN_DIR=%BIN_DIR%" & set "LIBSCRIPT_LOG_DIR=%LIBSCRIPT_LOG_DIR%" & set "LIBSCRIPT_LOGS_DIR=%LIBSCRIPT_LOGS_DIR%" & set "LOGS_DIR=%LOGS_DIR%"
exit /b 0
