@echo off
REM # mounts.cmd
REM ## Overview
REM Host directory bind-mount manager for Open edX on Windows (Tutor `mounts` parity). Allows linking local host directories into the Docker-free Open edX environment.
REM ## Usage
REM call mounts.cmd add <mount_spec> call mounts.cmd remove <mount_spec> call mounts.cmd list call mounts.cmd clear call mounts.cmd help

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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="

if "%OPENEDX_INSTALL_DIR%"=="" (
    if defined LIBSCRIPT_HOME (
        set "OPENEDX_INSTALL_DIR=%LIBSCRIPT_HOME%\openedx"
    ) else (
        set "OPENEDX_INSTALL_DIR=%USERPROFILE%\.libscript\openedx"
    )
)

set "MOUNTS_DIR=%OPENEDX_INSTALL_DIR%\mounts"
set "CONF_DIR=%OPENEDX_INSTALL_DIR%\config"
set "MOUNTS_FILE=%CONF_DIR%\mounts.txt"

set "CMD=%~1"
if "%CMD%"=="" set "CMD=list"

if /i "!CMD!"=="add" (call :mounts_add %* & exit /b !errorlevel!)
if /i "!CMD!"=="remove" (call :mounts_remove %* & exit /b !errorlevel!)
if /i "!CMD!"=="rm" (call :mounts_remove %* & exit /b !errorlevel!)
if /i "!CMD!"=="list" (call :mounts_list & exit /b !errorlevel!)
if /i "!CMD!"=="ls" (call :mounts_list & exit /b !errorlevel!)
if /i "!CMD!"=="clear" (call :mounts_clear & exit /b !errorlevel!)
if /i "!CMD!"=="help" (call :show_help & exit /b !errorlevel!)
if /i "!CMD!"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "!CMD!"=="-h" (call :show_help & exit /b !errorlevel!)

echo [ERROR] Unknown mounts command: !CMD! >&2
call :show_help
exit /b !errorlevel!

REM ## mounts_add
REM Registers a local directory mount in mounts.txt.
:mounts_add
set "SPEC=%~2"
if "%SPEC%"=="" (
    echo [ERROR] Mount specification is required. >&2
    exit /b 1
)
if not exist "%MOUNTS_DIR%" mkdir "%MOUNTS_DIR%"
if not exist "%CONF_DIR%" mkdir "%CONF_DIR%"
if exist "%MOUNTS_FILE%" (
    findstr /x /c:"%SPEC%" "%MOUNTS_FILE%" >nul 2>&1
    if errorlevel 1 (
        echo.%SPEC%>>"%MOUNTS_FILE%"
    )
) else (
    echo.%SPEC%>"%MOUNTS_FILE%"
)
echo [PASS] Added mount: %SPEC%
exit /b 0

REM ## mounts_remove
REM Removes a mount specification from mounts.txt.
:mounts_remove
set "SPEC=%~2"
if "%SPEC%"=="" (
    echo [ERROR] Mount specification is required. >&2
    exit /b 1
)
if exist "%MOUNTS_FILE%" (
    findstr /v /x /c:"%SPEC%" "%MOUNTS_FILE%" > "%MOUNTS_FILE%.tmp" 2>nul
    move /y "%MOUNTS_FILE%.tmp" "%MOUNTS_FILE%" >nul 2>&1 || exit /b 1
)
echo [PASS] Removed mount: %SPEC%
exit /b 0

REM ## mounts_list
REM Lists all configured directory mounts.
:mounts_list
if exist "%MOUNTS_FILE%" (
    type "%MOUNTS_FILE%"
) else (
    echo [INFO] No mounts currently configured.
)
exit /b 0

REM ## mounts_clear
REM Clears all configured directory mounts.
:mounts_clear
if exist "%MOUNTS_FILE%" del /f /q "%MOUNTS_FILE%"
if exist "%MOUNTS_DIR%" rmdir /s /q "%MOUNTS_DIR%"
if not exist "%MOUNTS_DIR%" mkdir "%MOUNTS_DIR%"
echo [PASS] Cleared all mounts.
exit /b 0

REM ## show_help
REM Displays usage instructions for mounts.cmd.
:show_help
echo Open edX Host Directory Mounts Manager (Windows)
echo.
echo Usage:
echo   call mounts.cmd add ^<mount_spec^>
echo   call mounts.cmd remove ^<mount_spec^>
echo   call mounts.cmd list
echo   call mounts.cmd clear
echo   call mounts.cmd help
exit /b 0
