@echo off
REM # env.cmd
REM ## Overview
REM Environment initialization for CPP on Windows.
REM ## Usage
REM Sets up default environment variables for CPP.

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
if "!CXX_BACKEND!"=="" set "CXX_BACKEND="

if "%CPP_INSTALL_METHOD%"=="" set "CPP_INSTALL_METHOD=system"
if "%CPP_VERSION%"=="" set "CPP_VERSION=latest"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if not "%CXX_BACKEND%"=="" if not "%CXX_BACKEND%"=="default" (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\languages\%CXX_BACKEND%\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\languages\%CXX_BACKEND%\env.cmd"
    )
)
if "%CXX%"=="" (
    for %%B in (cl.exe g++.exe clang++.exe c++.exe) do (
        if "!CXX!"=="" (
            for /f "delims=" %%F in ('where %%B 2^>nul') do if "!CXX!"=="" set "CXX=%%F"
        )
    )
)
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "cpp" "%CPP_VERSION%" "%LIBSCRIPT_HOME%\cpp\%CPP_VERSION%\bin"
endlocal & (
    set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%"
    set "CPP_VERSION=%CPP_VERSION%"
    set "CPP_INSTALL_METHOD=%CPP_INSTALL_METHOD%"
    set "CXX=%CXX%"
    set "PATH=%PATH%"
)
exit /b 0
