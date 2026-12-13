@echo off
REM # backup.cmd
REM ## Overview
REM Snapshot backup module for WordPress 7.1.2 on Windows. Dumps the database and packages wp-content and wp-config.php into a zip archive.
REM ## Usage
REM call backup.cmd [create] [--out <output_path>]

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%WORDPRESS_WWWROOT%"=="" (
    if defined ProgramFiles set "WORDPRESS_WWWROOT=%ProgramFiles%\WordPress\www"
    if not defined ProgramFiles set "WORDPRESS_WWWROOT=C:\WordPress\www"
)

set "BACKUP_DIR=%USERPROFILE%\.libscript\wordpress\backups"
if not exist "%BACKUP_DIR%" mkdir "%BACKUP_DIR%"

set "OUT_FILE="
call :parse_args %*
goto :run_backup

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_SHIFT=1"
if /I "%~1"=="create" (
    set "_SHIFT=1"
) else if /I "%~1"=="--out" (
    set "OUT_FILE=%~2"
    set "_SHIFT=2"
) else if /I "%~1"=="-o" (
    set "OUT_FILE=%~2"
    set "_SHIFT=2"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## run_backup
REM Creates or restores an archive backup of WordPress files and database state.
:run_backup
if "!OUT_FILE!"=="" (
    for /f "tokens=2 delims==" %%I in ('wmic os get localdatetime /value 2^>nul') do set "DT=%%I"
    if not defined DT set "DT=19700101!RANDOM!000000"
    if defined DT set "OUT_FILE=!BACKUP_DIR!\wordpress_backup_!DT:~0,8!_!DT:~8,6!.zip"
)

echo [INFO] Creating WordPress backup archive at %OUT_FILE%...
set "TMP_BACKUP=!_LS_TMP!\wp_backup_%RANDOM%"
if not exist "%TMP_BACKUP%" mkdir "%TMP_BACKUP%"

call "!SCRIPT_DIR!\dbshell.cmd" export "%TMP_BACKUP%\database.sql"
if exist "%WORDPRESS_WWWROOT%\wp-content" xcopy "%WORDPRESS_WWWROOT%\wp-content" "%TMP_BACKUP%\wp-content" /E /I /Q /Y >nul 2>&1
if exist "%WORDPRESS_WWWROOT%\wp-config.php" copy "%WORDPRESS_WWWROOT%\wp-config.php" "%TMP_BACKUP%\wp-config.php" >nul 2>&1

powershell -NoProfile -Command "Compress-Archive -Path '%TMP_BACKUP%\*' -DestinationPath '%OUT_FILE%' -Force"
rd /s /q "%TMP_BACKUP%" >nul 2>&1

echo [OK] WordPress snapshot backup created: %OUT_FILE%
exit /b 0
