@echo off
REM # distro.cmd
REM ## Overview
REM Unified distribution synthesis entrypoint on Windows, dispatching to Debian, Alpine, and Red Hat style OS synthesis pipelines.
REM ## Usage
REM call synthesis\distro\linux\distro.cmd <build-debian | build-alpine | build-redhat>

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


set "ACTION=%~1"
if "%ACTION%"=="" ( call :show_help & exit /b !errorlevel! )
shift

if /i "%ACTION%"=="build-debian" ( call :do_debian %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel! )
if /i "%ACTION%"=="debian" ( call :do_debian %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel! )
if /i "%ACTION%"=="build-alpine" ( call :do_alpine %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel! )
if /i "%ACTION%"=="alpine" ( call :do_alpine %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel! )
if /i "%ACTION%"=="build-redhat" ( call :do_redhat %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel! )
if /i "%ACTION%"=="redhat" ( call :do_redhat %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel! )
goto :show_help

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo Usage: distro.cmd ^<build-debian ^| build-alpine ^| build-redhat^> [options...]
echo Commands:
echo   build-debian   Synthesizes Debian-style distribution (.deb, apt, dpkg)
echo   build-alpine   Synthesizes Alpine-style distribution (.apk, apk-tools, openrc)
echo   build-redhat   Synthesizes Red Hat-style distribution (.rpm, dnf, rpmbuild)
exit /b 1

REM ## do_debian
REM Bootstraps a Debian or Ubuntu root filesystem using debootstrap.
:do_debian
call "!SCRIPT_DIR!\build_debian.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_alpine
REM Bootstraps an Alpine Linux root filesystem using apk.
:do_alpine
call "!SCRIPT_DIR!\build_alpine.cmd" %*
exit /b %ERRORLEVEL%

REM ## do_redhat
REM Bootstraps a RedHat/Rocky/Fedora root filesystem using dnf.
:do_redhat
call "!SCRIPT_DIR!\build_redhat.cmd" %*
exit /b %ERRORLEVEL%
