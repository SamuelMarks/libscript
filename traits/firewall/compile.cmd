@echo off
REM # compile.cmd
REM ## Overview
REM Compiles Windows Firewall rules via netsh advfirewall with Anti-Lockout Safeguards for SSH, WinRM, and RDP.
REM ## Usage
REM traits\firewall\compile.cmd [component...]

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

echo [INFO] Applying Anti-Lockout rules for SSH (22), WinRM (5985, 5986), RDP (3389), REST API (8080)...
netsh advfirewall firewall show rule name="LibScript-Anti-Lockout" >nul 2>&1
if errorlevel 1 (
    netsh advfirewall firewall add rule name="LibScript-Anti-Lockout" "dir=in" "action=allow" "protocol=TCP" "localport=22,5985,5986,3389,8080" >nul 2>&1
)

set "_FW_COMPS=%*"
if "!_FW_COMPS!"=="" set "_FW_COMPS=postgres nginx"

where jq >nul 2>&1
if errorlevel 1 if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
)

for %%C in (!_FW_COMPS!) do (
    call :apply_component_firewall "%%~C"
)
exit /b 0

REM ## apply_component_firewall
REM Queries announce hook metadata for a component and idempotently registers Windows Firewall rules.
:apply_component_firewall
set "_COMP=%~1"
if "!_COMP!"=="" exit /b 0
set "_ANN_JSON="
if exist "!LIBSCRIPT_ROOT_DIR!\engine\hooks\run_hooks.cmd" (
    set "STACK="
    for /f "delims=" %%J in ('call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\run_hooks.cmd" "!_COMP!" "announce" 2^>nul') do (
        set "_ANN_JSON=%%J"
    )
)
if "!_ANN_JSON!"=="" exit /b 0
where jq >nul 2>&1
if errorlevel 1 exit /b 0
set "_PORT="
set "_VIS="
for /f "delims=" %%P in ('echo !_ANN_JSON!^| jq -r ".port // empty" 2^>nul') do set "_PORT=%%P"
for /f "delims=" %%V in ('echo !_ANN_JSON!^| jq -r ".visibility // empty" 2^>nul') do set "_VIS=%%V"
if "!_VIS!"=="" set "_VIS=private"
if "!_PORT!"=="" exit /b 0
if "!_PORT!"=="null" exit /b 0
set "_RULE=LibScript-!_COMP!-!_PORT!"
netsh advfirewall firewall show rule name="!_RULE!" >nul 2>&1
if not errorlevel 1 exit /b 0
if /I "!_VIS!"=="public" (
    netsh advfirewall firewall add rule name="!_RULE!" "dir=in" "action=allow" "protocol=TCP" "localport=!_PORT!" >nul 2>&1
) else (
    netsh advfirewall firewall add rule name="!_RULE!" "dir=in" "action=allow" "protocol=TCP" "localport=!_PORT!" "remoteip=LocalSubnet,10.0.0.0/8,172.16.0.0/12,192.168.0.0/16" >nul 2>&1
)
exit /b 0

REM ## help
REM Prints usage help for compile.cmd.
:help
echo Usage: compile.cmd [component...]
exit /b 0
