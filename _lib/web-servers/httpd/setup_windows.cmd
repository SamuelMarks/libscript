@echo off
REM # setup_windows.cmd
REM ## Overview
REM Setup script for Apache HTTP Server (httpd) on Windows. Installs Apache HTTP Server via Chocolatey and provisions executable shims.
REM ## Usage
REM Automatically invoked during libscript httpd installation on Windows.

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

where httpd >nul 2>&1
if "%errorlevel%" equ "0" exit /b 0

if exist "%APPDATA%\Apache24\bin\httpd.exe" (call :create_shims & exit /b !errorlevel!)
if exist "C:\Apache24\bin\httpd.exe" (call :create_shims & exit /b !errorlevel!)
if exist "%ProgramFiles%\Apache24\bin\httpd.exe" (call :create_shims & exit /b !errorlevel!)

echo Installing Apache HTTP Server via pkg_mgr...
where choco >nul 2>&1
if not errorlevel 1 (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends_via choco apache-httpd
)
call :create_shims
exit /b !errorlevel!

REM ## create_shims
REM Creates executable command shims in the local binary directory.
:create_shims
set "HTTPD_BIN="
if exist "%APPDATA%\Apache24\bin\httpd.exe" set "HTTPD_BIN=%APPDATA%\Apache24\bin"
if exist "C:\Apache24\bin\httpd.exe" set "HTTPD_BIN=C:\Apache24\bin"
if exist "%ProgramFiles%\Apache24\bin\httpd.exe" set "HTTPD_BIN=%ProgramFiles%\Apache24\bin"

if defined HTTPD_BIN (
    set "DEST_DIR=%USERPROFILE%\.libscript\httpd\latest\bin"
    if not exist "!DEST_DIR!" mkdir "!DEST_DIR!"
    (
        echo @echo off
        echo "!HTTPD_BIN!\httpd.exe" %%*
    ) > "!DEST_DIR!\httpd.cmd"

    (
        echo @echo off
        echo "!HTTPD_BIN!\httpd.exe" %%*
    ) > "!DEST_DIR!\apachectl.cmd"

    if not exist "%USERPROFILE%\.local\bin" mkdir "%USERPROFILE%\.local\bin"
    copy /y "!DEST_DIR!\httpd.cmd" "%USERPROFILE%\.local\bin\httpd.cmd" >nul 2>&1
    copy /y "!DEST_DIR!\apachectl.cmd" "%USERPROFILE%\.local\bin\apachectl.cmd" >nul 2>&1

    echo Apache HTTP Server installed successfully.
    exit /b 0
)

echo Failed to locate Apache HTTP Server.
exit /b 1
