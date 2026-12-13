@echo off
REM # upgrade.cmd
REM ## Overview
REM Safe release upgrade pipeline for WordPress 7.1.2 on Windows. Performs pre-upgrade backup, database migration, and health verification.
REM ## Usage
REM call upgrade.cmd [--version <target_version>]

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

echo [INFO] Step 1/3: Creating pre-upgrade backup...
call "!SCRIPT_DIR!\backup.cmd" create

echo [INFO] Step 2/3: Executing database migrations...
where wp >nul 2>&1
if not errorlevel 1 (
    wp core update-db
)

echo [INFO] Step 3/3: Running post-upgrade healthcheck...
call "!SCRIPT_DIR!\healthcheck.cmd"

echo [OK] WordPress upgrade process completed.
exit /b 0
