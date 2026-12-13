@echo off
REM # nfs.cmd
REM ## Overview
REM Idempotently mounts NFSv4 or GCP Filestore exports on Windows.
REM ## Usage
REM traits\storage\nfs.cmd <nfs_server_export> <drive_or_mount>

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

set "NFS_EXPORT=%~1"
set "MOUNT_POINT=%~2"

if "%NFS_EXPORT%"=="" (call :help_err & exit /b !errorlevel!)
if "%MOUNT_POINT%"=="" (call :help_err & exit /b !errorlevel!)

if exist "%MOUNT_POINT%" (
    echo [INFO] NFS mount point %MOUNT_POINT% is already accessible.
    exit /b 0
)

echo [INFO] Mounting NFS export %NFS_EXPORT% at %MOUNT_POINT%...
mount -o anon "%NFS_EXPORT%" "%MOUNT_POINT%" >nul 2>&1
exit /b 0

REM ## help
REM Prints usage help for nfs.cmd.
:help
echo Usage: nfs.cmd ^<nfs_server_export^> ^<drive_or_mount^>
exit /b 0

REM ## help_err
REM Prints usage help and exits with code 1.
:help_err
echo Usage: nfs.cmd ^<nfs_server_export^> ^<drive_or_mount^> 1>&2
exit /b 1
