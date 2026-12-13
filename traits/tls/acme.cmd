@echo off
REM # acme.cmd
REM ## Overview
REM Delegates public ACME TLS certificate acquisition and renewal to _lib\networking\netctl on Windows.
REM ## Usage
REM traits\tls\acme.cmd <domain_name> [email]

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
if "!CERT_STORE_DIR!"=="" set "CERT_STORE_DIR="
if "!DATA_DISK_MOUNT!"=="" set "DATA_DISK_MOUNT="
if "!DATA_MOUNT_DIR!"=="" set "DATA_MOUNT_DIR="
if "!LIBSCRIPT_DRY_RUN!"=="" set "LIBSCRIPT_DRY_RUN="

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)

set "DOMAIN=%~1"
if "%DOMAIN%"=="" set "DOMAIN=example.com"
set "EMAIL=%~2"
if "%CERT_STORE_DIR%"=="" (
    set "_ACME_DEF_MOUNT=%DATA_DISK_MOUNT%"
    if "!_ACME_DEF_MOUNT!"=="" set "_ACME_DEF_MOUNT=%DATA_MOUNT_DIR%"
    if "!_ACME_DEF_MOUNT!"=="" set "_ACME_DEF_MOUNT=/mnt/data"
    set "CERT_STORE_DIR=!_ACME_DEF_MOUNT!/certs"
)
if not "%LIBSCRIPT_DRY_RUN%"=="1" (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\networking\netctl\cli.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\_lib\networking\netctl\cli.cmd" ensure-cert "%DOMAIN%" "%CERT_STORE_DIR%" "" "%EMAIL%"
    )
)
echo [INFO] ACME TLS certificate configured for %DOMAIN%.
exit /b 0

REM ## help
REM Prints usage help for acme.cmd.
:help
echo Usage: acme.cmd ^<domain_name^> [email]
exit /b 0
