@echo off
REM # env.cmd
REM ## Overview
REM Environment initialization for the Unified C Compiler Router (cc) on Windows.
REM ## Usage
REM call _lib\languages\cc\env.cmd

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
if "!CC_BACKEND!"=="" set "CC_BACKEND="

if "%CC_INSTALL_METHOD%"=="" set "CC_INSTALL_METHOD=system"
if "%CC_VERSION%"=="" set "CC_VERSION=latest"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if not "%CC_BACKEND%"=="" if not "%CC_BACKEND%"=="default" (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\languages\%CC_BACKEND%\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\languages\%CC_BACKEND%\env.cmd"
    )
)
if "%CC%"=="" (
    for %%B in (cl.exe gcc.exe clang.exe cc.exe) do (
        if "!CC!"=="" (
            for /f "delims=" %%F in ('where %%B 2^>nul') do if "!CC!"=="" set "CC=%%F"
        )
    )
)
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "cc" "%CC_VERSION%" "%LIBSCRIPT_HOME%\cc\%CC_VERSION%\bin"
endlocal & (
    set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%"
    set "CC_VERSION=%CC_VERSION%"
    set "CC_INSTALL_METHOD=%CC_INSTALL_METHOD%"
    set "CC=%CC%"
    set "PATH=%PATH%"
)
exit /b 0
