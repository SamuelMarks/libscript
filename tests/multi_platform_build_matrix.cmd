@echo off
REM # multi_platform_build_matrix.cmd
REM ## Overview
REM Validates multi-platform host synthesis capabilities on Windows, verifying profiles and script integrity across the target matrix.
REM ## Usage
REM call tests\multi_platform_build_matrix.cmd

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


echo [MATRIX] Starting Multi-Platform Host Build Matrix Verification on Windows...

echo [MATRIX] Checking Glibc Linux target validation...
call "%LIBSCRIPT_ROOT_DIR%\libscript.cmd" config os --validate="%LIBSCRIPT_ROOT_DIR%\synthesis\profiles\linux\linux-standard-server-glibc.json"
if errorlevel 1 exit /b 1

echo [MATRIX] Checking Musl Linux target validation...
call "%LIBSCRIPT_ROOT_DIR%\libscript.cmd" config os --validate="%LIBSCRIPT_ROOT_DIR%\synthesis\profiles\linux\linux-minimal-headless-musl.json"
if errorlevel 1 exit /b 1

echo [MATRIX] Checking FreeBSD target validation...
call "%LIBSCRIPT_ROOT_DIR%\libscript.cmd" config os --validate="%LIBSCRIPT_ROOT_DIR%\synthesis\profiles\freebsd\freebsd-server-standard.json"
if errorlevel 1 exit /b 1

echo [MATRIX] Checking Unikernel target validation...
call "%LIBSCRIPT_ROOT_DIR%\libscript.cmd" config os --validate="%LIBSCRIPT_ROOT_DIR%\synthesis\profiles\unikernel\unikraft-nginx-redis.json"
if errorlevel 1 exit /b 1

echo [MATRIX] Checking Windows batch parity across synthesis and packaging tools...
set "MISSING_CMD=0"
for %%D in ("%LIBSCRIPT_ROOT_DIR%\synthesis\distro\linux" "%LIBSCRIPT_ROOT_DIR%\synthesis\formats" "%LIBSCRIPT_ROOT_DIR%\synthesis\repogen") do (
    for %%S in ("%%~D\*.sh") do (
        if exist "%%~fS" (
            if not exist "%%~dpnS.cmd" (
                echo [FAIL] Missing Windows batch parity for: %%~fS >&2
                set "MISSING_CMD=1"
            )
        )
    )
)
if exist "%LIBSCRIPT_ROOT_DIR%\synthesis\cli.sh" (
    if not exist "%LIBSCRIPT_ROOT_DIR%\synthesis\cli.cmd" (
        echo [FAIL] Missing Windows batch parity for: %LIBSCRIPT_ROOT_DIR%\synthesis\cli.sh >&2
        set "MISSING_CMD=1"
    )
)
if not "!MISSING_CMD!"=="0" (
    echo [ERROR] Windows batch parity verification failed. >&2
    exit /b 1
)

echo [OK] Multi-platform host build matrix verification passed successfully on Windows.
exit /b 0
