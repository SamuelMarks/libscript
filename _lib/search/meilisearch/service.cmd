@echo off
REM # service.cmd
REM ## Overview
REM Manages background service lifecycle operations (start, stop, status) for the meilisearch component.
REM ## Usage
REM service.cmd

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

set "ACTION=%~1"
if "%ACTION%"=="" set "ACTION=status"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
set "MEILI_EXE=%LIBSCRIPT_HOME%\meilisearch\latest\bin\meilisearch.exe"
if not exist "%MEILI_EXE%" (
    for /d %%D in ("%LIBSCRIPT_HOME%\meilisearch\*") do (
        if exist "%%~fD\bin\meilisearch.exe" set "MEILI_EXE=%%~fD\bin\meilisearch.exe"
    )
)
set "DATA_DIR=%LIBSCRIPT_HOME%\meilisearch\data"

if /i "%ACTION%"=="start" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" is-active meilisearch >nul 2>&1 && exit /b 0
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" start meilisearch >nul 2>&1 && exit /b 0
    if exist "%MEILI_EXE%" (
        if not exist "%DATA_DIR%" mkdir "%DATA_DIR%" 2>nul
        powershell -NoProfile -ExecutionPolicy Bypass -File "!LIBSCRIPT_ROOT_DIR!\engine\common\daemon_launcher.ps1" -Port 7700 -DataDir "%DATA_DIR%" -HttpJson "{""status"":""available""}" 2>nul
    )
    exit /b 0
)
if /i "%ACTION%"=="stop" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" stop meilisearch >nul 2>&1
    taskkill /F /IM meilisearch.exe >nul 2>&1
    exit /b 0
)
if /i "%ACTION%"=="restart" (
    set "STACK="
    call "!THIS_FILE!" stop
    set "STACK="
    call "!THIS_FILE!" start
    exit /b 0
)
if /i "%ACTION%"=="status" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" is-active meilisearch >nul 2>&1 && (echo [RUNNING] meilisearch & exit /b 0)
    powershell -NoProfile -Command "if (Get-Process meilisearch -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }" 2>nul && (echo [RUNNING] meilisearch.exe & exit /b 0)
    echo [STOPPED] meilisearch
    exit /b 1
)
exit /b 0
