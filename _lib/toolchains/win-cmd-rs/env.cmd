@echo off
REM # env.cmd
REM
REM ## Overview
REM Windows environment configuration and PATH setup for win-cmd-rs.
REM
REM ## Usage
REM call _lib\toolchains\win-cmd-rs\env.cmd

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

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)

if "%WIN_CMD_RS_VERSION%"=="" (
    set "WIN_CMD_RS_VERSION=latest"
)

set "_NORM_WCR_VER=%WIN_CMD_RS_VERSION%"
if /i "!_NORM_WCR_VER:~0,1!"=="v" (
    if /i not "!_NORM_WCR_VER!"=="latest" set "_NORM_WCR_VER=!_NORM_WCR_VER:~1!"
)

set "_CAND_P=%LIBSCRIPT_HOME%\win-cmd-rs\!_NORM_WCR_VER!\bin"
if not exist "!_CAND_P!" (
    if exist "%LIBSCRIPT_HOME%\win-cmd-rs\default\bin" (
        set "_CAND_P=%LIBSCRIPT_HOME%\win-cmd-rs\default\bin"
    )
)
if exist "!_CAND_P!" (
    echo ";%PATH%;" | findstr /I /C:";%_CAND_P%;" >nul 2>&1
    if errorlevel 1 set "PATH=!_CAND_P!;!PATH!"
)
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "win-cmd-rs" "!_NORM_WCR_VER!"

endlocal & set "WIN_CMD_RS_VERSION=%WIN_CMD_RS_VERSION%" & set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%" & set "PATH=%PATH%"
exit /b 0
