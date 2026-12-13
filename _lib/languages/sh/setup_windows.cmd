@echo off
REM # setup_windows.cmd
REM ## Overview
REM Setup script for sh on Windows. Prepares and configures sh on native Windows environments.
REM ## Usage
REM Automatically invoked during libscript sh installation on Windows.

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

where sh >nul 2>&1
if "%errorlevel%" equ "0" exit /b 0

if exist "%ProgramFiles%\Git\bin\sh.exe" exit /b 0
if exist "%ProgramFiles%\Git\usr\bin\sh.exe" exit /b 0

where busybox >nul 2>&1
if errorlevel 1 (
    if defined LIBSCRIPT_ROOT_DIR (
        echo Installing busybox to provide POSIX sh...
        call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install busybox
    )
)

where busybox >nul 2>&1
if not errorlevel 1 (
    set "DEST_DIR=%USERPROFILE%\.local\bin"
    if not exist "!DEST_DIR!" mkdir "!DEST_DIR!"
    (
        echo @echo off
        echo busybox sh %%*
    ) > "!DEST_DIR!\sh.cmd"
    exit /b 0
)

echo Failed to provision sh on Windows.
exit /b 1
