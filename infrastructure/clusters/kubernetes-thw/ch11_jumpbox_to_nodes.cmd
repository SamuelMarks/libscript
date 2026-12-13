@echo off
REM # ch11_jumpbox_to_nodes.cmd
REM ## Overview
REM Automates Ch11 of Kubernetes the Hard Way.
REM ## Usage
REM Executes the steps for Ch11.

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
set "DIR=!SCRIPT_DIR!"

set "MACHINES_TXT=%DIR%\kubernetes-the-hard-way\machines.txt"
set "NODE_ENTRIES="
for /f "tokens=1,3,4" %%a in ('type "%MACHINES_TXT%" ^| findstr /C:"node-"') do (
  set "NODE_ENTRIES=!NODE_ENTRIES! %%b;%%a;%%c"
)
if "!NODE_ENTRIES!"=="" (
  set "NODE_ENTRIES=node-0;192.168.56.21;10.200.0.0/24 node-1;192.168.56.22;10.200.1.0/24"
)

for %%E in (!NODE_ENTRIES!) do (
  for /f "tokens=1,2,3 delims=;" %%H in ("%%E") do (
    ssh root@server "ip route add %%J via %%I || true"
    for %%F in (!NODE_ENTRIES!) do (
      for /f "tokens=1,2,3 delims=;" %%O in ("%%F") do (
        if not "%%H"=="%%O" (
          ssh root@%%H "ip route add %%Q via %%P || true"
        )
      )
    )
  )
)
