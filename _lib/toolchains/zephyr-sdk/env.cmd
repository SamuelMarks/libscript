@echo off
REM # env.cmd
REM
REM ## Overview
REM Windows environment configuration and PATH setup for zephyr-sdk.
REM
REM ## Usage
REM call _lib\toolchains\zephyr-sdk\env.cmd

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

if "%ZEPHYR_SDK_VERSION%"=="" (
    set "ZEPHYR_SDK_VERSION=0.17.0"
)
if "%ZEPHYR_SDK_INSTALL_DIR%"=="" (
    set "ZEPHYR_SDK_INSTALL_DIR=%LIBSCRIPT_HOME%\zephyr-sdk\%ZEPHYR_SDK_VERSION%"
)
if "%ZEPHYR_TOOLCHAIN_VARIANT%"=="" (
    set "ZEPHYR_TOOLCHAIN_VARIANT=zephyr"
)

for %%D in ("%ZEPHYR_SDK_INSTALL_DIR%\bin" "%ZEPHYR_SDK_INSTALL_DIR%\arm-zephyr-eabi\bin" "%ZEPHYR_SDK_INSTALL_DIR%\aarch64-zephyr-elf\bin" "%ZEPHYR_SDK_INSTALL_DIR%\x86_64-zephyr-elf\bin" "%ZEPHYR_SDK_INSTALL_DIR%\riscv64-zephyr-elf\bin") do (
    if exist "%%~D" call :prepend_path "%%~D"
)
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "zephyr-sdk" "%ZEPHYR_SDK_VERSION%"
goto :export_env

REM ## prepend_path
REM Idempotently prepends a directory to PATH if not already present.
:prepend_path
if "%~1"=="" exit /b 0
echo ";%PATH%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 set "PATH=%~1;!PATH!"
exit /b 0

REM ## export_env
REM Exports environment modifications to the caller scope.
:export_env
endlocal & set "ZEPHYR_SDK_VERSION=%ZEPHYR_SDK_VERSION%" & set "ZEPHYR_SDK_INSTALL_DIR=%ZEPHYR_SDK_INSTALL_DIR%" & set "ZEPHYR_TOOLCHAIN_VARIANT=%ZEPHYR_TOOLCHAIN_VARIANT%" & set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%" & set "PATH=%PATH%"
exit /b 0
