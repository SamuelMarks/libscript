@echo off
REM # setup_windows.cmd
REM ## Overview
REM Setup script for gradle on Windows. Prepares and configures gradle on native Windows environments.
REM ## Usage
REM Automatically invoked during libscript gradle installation on Windows.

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

where gradle >nul 2>&1
if "%errorlevel%" equ "0" exit /b 0

set "DEST_DIR=%USERPROFILE%\.local\gradle"
if not exist "%DEST_DIR%" mkdir "%DEST_DIR%"

set "URL=https://services.gradle.org/distributions/gradle-8.10.2-bin.zip"
set "TEMP_ZIP=!_LS_TMP!\gradle.zip"

echo Downloading Gradle from %URL%...
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%URL%" "%TEMP_ZIP%"
if errorlevel 1 (
    echo Failed to download Gradle.
    exit /b 1
)

tar -xf "%TEMP_ZIP%" -C "%DEST_DIR%"
del "%TEMP_ZIP%" >nul 2>&1

for /d %%G in ("%DEST_DIR%\gradle-*") do (
    if exist "%%G\bin\gradle.bat" (
        (
            echo @echo off
            echo "%%G\bin\gradle.bat" %%*
        ) > "%USERPROFILE%\.local\bin\gradle.cmd"
        echo Gradle installed successfully.
        exit /b 0
    )
)

exit /b 1
