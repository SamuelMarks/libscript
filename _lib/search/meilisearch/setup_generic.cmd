@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup script for Meilisearch.
REM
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
if "!LIBSCRIPT_CACHE_DIR!"=="" set "LIBSCRIPT_CACHE_DIR="

if "%ACTION%"=="" set "ACTION=install"
if "%MEILISEARCH_VERSION%"=="" set "MEILISEARCH_VERSION=v1.36.0"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"

if "%ACTION%"=="install" (
    where meilisearch >nul 2>&1
    if not errorlevel 1 (
        echo [INFO] meilisearch is already installed on the system.
        exit /b 0
    )
    set "TARGET_DIR=%LIBSCRIPT_HOME%\meilisearch\%MEILISEARCH_VERSION%\bin"
    if exist "!TARGET_DIR!\meilisearch.exe" (
        echo [INFO] meilisearch is already installed in !TARGET_DIR!.
        exit /b 0
    )
    if not exist "!TARGET_DIR!" mkdir "!TARGET_DIR!" >nul 2>&1
    if defined LIBSCRIPT_CACHE_DIR (
        if exist "!LIBSCRIPT_CACHE_DIR!\databases\meilisearch-windows-amd64.exe" (
            echo [INFO] Copying Meilisearch from offline cache !LIBSCRIPT_CACHE_DIR!\databases\meilisearch-windows-amd64.exe...
            copy /y "!LIBSCRIPT_CACHE_DIR!\databases\meilisearch-windows-amd64.exe" "!TARGET_DIR!\meilisearch.exe" >nul 2>&1
            if not "%MEILISEARCH_VERSION%"=="latest" (
                if not exist "%LIBSCRIPT_HOME%\meilisearch\latest\bin" mkdir "%LIBSCRIPT_HOME%\meilisearch\latest\bin" >nul 2>&1
                copy /y "!TARGET_DIR!\meilisearch.exe" "%LIBSCRIPT_HOME%\meilisearch\latest\bin\meilisearch.exe" >nul 2>&1
            )
            exit /b 0
        )
    )
    if "%MEILISEARCH_VERSION%"=="latest" (
        set "BIN_URL=https://github.com/meilisearch/meilisearch/releases/latest/download/meilisearch-windows-amd64.exe"
    ) else (
        set "BIN_URL=https://github.com/meilisearch/meilisearch/releases/download/%MEILISEARCH_VERSION%/meilisearch-windows-amd64.exe"
    )
    echo [INFO] Downloading Meilisearch from !BIN_URL!...
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!BIN_URL!" "!TARGET_DIR!\meilisearch.exe" "SKIP"
    exit /b 0
) else if "%ACTION%"=="uninstall" (
    rmdir /s /q "%LIBSCRIPT_HOME%\meilisearch\%MEILISEARCH_VERSION%" 2>nul
    exit /b 0
) else if "%ACTION%"=="test" (
    meilisearch --version
    exit /b !ERRORLEVEL!
)

exit /b 0
