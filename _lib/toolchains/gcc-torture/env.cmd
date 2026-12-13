@echo off
REM # env.cmd
REM
REM ## Overview
REM Windows environment configuration and PATH setup for gcc-torture.
REM
REM ## Usage
REM call _lib\toolchains\gcc-torture\env.cmd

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

if "%GCC_TORTURE_VERSION%"=="" (
    set "GCC_TORTURE_VERSION=14.2.0"
)

set "_CAND_P=%LIBSCRIPT_HOME%\gcc-torture\%GCC_TORTURE_VERSION%\bin"
echo ";%PATH%;" | findstr /I /C:";%_CAND_P%;" >nul 2>&1
if errorlevel 1 set "PATH=!_CAND_P!;!PATH!"
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "gcc-torture" "%GCC_TORTURE_VERSION%"

endlocal & (
    set "GCC_TORTURE_VERSION=%GCC_TORTURE_VERSION%"
    REM wincheck disable=CMD2013
    set "GCC_TORTURE_DIR=%LIBSCRIPT_HOME%\gcc-torture\%GCC_TORTURE_VERSION%\gcc\testsuite\gcc.c-torture\execute"
    set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%"
    set "PATH=%PATH%"
)
exit /b 0
