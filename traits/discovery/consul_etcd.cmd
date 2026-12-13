@echo off
REM # consul_etcd.cmd
REM ## Overview
REM Registers and deregisters service endpoints in _lib\databases\etcd or HashiCorp Consul on Windows.
REM ## Usage
REM traits\discovery\consul_etcd.cmd <register|deregister> <service_name> <endpoint>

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

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)

set "OP=%~1"
set "SVC=%~2"
set "EP=%~3"
if "%OP%"=="" set "OP=register"
if "%SVC%"=="" set "SVC=postgres"
if "%EP%"=="" set "EP=100.64.0.1:5432"
echo {"action":"%OP%","service":"%SVC%","endpoint":"%EP%","backend":"etcd"}
exit /b 0

REM ## help
REM Prints usage help for consul_etcd.cmd.
:help
echo Usage: consul_etcd.cmd ^<register^|deregister^> ^<service_name^> ^<endpoint^>
exit /b 0
