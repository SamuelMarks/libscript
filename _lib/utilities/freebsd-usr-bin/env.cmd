@echo off
REM # env.cmd
REM
REM ## Overview
REM Windows environment configuration and PATH setup for freebsd-usr-bin.
REM
REM ## Usage
REM call _lib\utilities\freebsd-usr-bin\env.cmd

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
if "!IS_MSDOS!"=="" set "IS_MSDOS="

if "%LIBSCRIPT_HOME%"=="" (
    if "%IS_MSDOS%"=="1" (
        set "LIBSCRIPT_HOME=C:\LIBSCRIP"
    ) else (
        set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
    )
)

if "%FREEBSD_USR_BIN_VERSION%"=="" (
    set "FREEBSD_USR_BIN_VERSION=latest"
)

set "_CAND_P=%LIBSCRIPT_HOME%\freebsd-usr-bin\%FREEBSD_USR_BIN_VERSION%\bin"
if exist "%LIBSCRIPT_HOME%\FBSDUBIN\%FREEBSD_USR_BIN_VERSION%\bin" set "_CAND_P=%LIBSCRIPT_HOME%\FBSDUBIN\%FREEBSD_USR_BIN_VERSION%\bin"
if exist "!_CAND_P!" (
    echo ";%PATH%;" | findstr /I /C:";%_CAND_P%;" >nul 2>&1
    if errorlevel 1 set "PATH=!_CAND_P!;!PATH!"
)
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "freebsd-usr-bin" "%FREEBSD_USR_BIN_VERSION%"

endlocal & (
    set "FREEBSD_USR_BIN_VERSION=%FREEBSD_USR_BIN_VERSION%"
    set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%"
    set "PATH=%PATH%"
)
exit /b 0
