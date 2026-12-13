@echo off
REM # env.cmd
REM
REM ## Overview
REM Windows environment configuration for OpenWatcom v2 (`WATCOM`, `INCLUDE`, and `binnt64`/`binnt` PATH).
REM
REM ## Usage
REM call _lib\toolchains\openwatcom\env.cmd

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
if "!OPENWATCOM_ROOT!"=="" set "OPENWATCOM_ROOT="
if "!INCLUDE!"=="" set "INCLUDE="

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%OPENWATCOM_VERSION%"=="" set "OPENWATCOM_VERSION=2.0"
set "WATCOM=%OPENWATCOM_ROOT%"
if "!WATCOM!"=="" set "WATCOM=%LIBSCRIPT_HOME%\openwatcom\%OPENWATCOM_VERSION%"
for %%I in ("!WATCOM!\h\nt" "!WATCOM!\h") do (
    call :prepend_include "%%~I"
)
for %%D in ("!WATCOM!\bin" "!WATCOM!\binw" "!WATCOM!\binnt" "!WATCOM!\binnt64") do (
    if exist "%%~fD" call :prepend_path "%%~fD"
)
goto :export_env

REM ## prepend_include
REM Idempotently prepends a directory to INCLUDE if not already present.
:prepend_include
if "%~1"=="" exit /b 0
echo ";%INCLUDE%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 (
    if "!INCLUDE!"=="" (
        set "INCLUDE=%~1"
    ) else (
        set "INCLUDE=%~1;!INCLUDE!"
    )
)
exit /b 0

REM ## prepend_path
REM Idempotently prepends a directory to PATH if not already present.
:prepend_path
if "%~1"=="" exit /b 0
echo ";%PATH%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 set "PATH=%~1;!PATH!"
exit /b 0

REM ## export_env
REM Exports environment modifications to the caller scope.
:export_env
endlocal & (
    set "WATCOM=%WATCOM%"
    set "INCLUDE=%INCLUDE%"
    set "PATH=%PATH%"
)
exit /b 0
