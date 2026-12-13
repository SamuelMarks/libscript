@echo off
REM # ch6_jumpbox_to_server.cmd
REM ## Overview
REM Automates Ch6 of Kubernetes the Hard Way.
REM ## Usage
REM Executes the steps for Ch6.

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
if defined TEMP (set "_LS_TMP=!TEMP!") else if defined TMP (set "_LS_TMP=!TMP!") else (set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp")
if "!LIBSCRIPT_DATA_DIR!"=="" set "LIBSCRIPT_DATA_DIR=!_LS_TMP!\libscript_data"

if exist "%LIBSCRIPT_DATA_DIR%\.k8s_encryption_key" (
  set /p ENCRYPTION_KEY=<"%LIBSCRIPT_DATA_DIR%\.k8s_encryption_key"
) else (
  rem Generating 32 random bytes and base64 encoding natively in batch is complex.
  rem Relying on pseudo-random generation for batch or a dummy string for pure batch.
  set ENCRYPTION_KEY=a1b2c3d4e5f6g7h8i9j0k1l2m3n4o5p6
  if not exist "%LIBSCRIPT_DATA_DIR%" mkdir "%LIBSCRIPT_DATA_DIR%"
  echo.!ENCRYPTION_KEY! > "%LIBSCRIPT_DATA_DIR%\.k8s_encryption_key"
)

rem Use canonical envsubst_safe.cmd and remote_sync.cmd abstractions
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\envsubst_safe.cmd" "%DIR%\kubernetes-the-hard-way\configs\encryption-config.yaml" "%LIBSCRIPT_DATA_DIR%\encryption-config.yaml"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%LIBSCRIPT_DATA_DIR%\encryption-config.yaml" "root@server" "~/"
