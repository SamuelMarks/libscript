@echo off
REM # dm.cmd
REM ## Overview
REM Configures modular display managers (lightdm, sddm, greetd, none) inside FreeBSD target sysroot on Windows environments.
REM ## Usage
REM dm.cmd [sysroot_path] [dm] [autologin_user]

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
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="


if "%~1"=="--help" (
    echo Usage: %~nx0 [sysroot_path] [dm] [autologin_user]
    echo Configures FreeBSD display manager.
    exit /b 0
)
if "%~1"=="-h" (
    echo Usage: %~nx0 [sysroot_path] [dm] [autologin_user]
    echo Configures FreeBSD display manager.
    exit /b 0
)

set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"

set "SYSROOT=%~1"
if "!SYSROOT!"=="" if defined LIBSCRIPT_TARGET_SYSROOT set "SYSROOT=!LIBSCRIPT_TARGET_SYSROOT!"
if "!SYSROOT!"=="" set "SYSROOT=!REPO_ROOT!\build\freebsd-sysroot"
set "DM=%~2"
if "!DM!"=="" set "DM=none"

set "STAMP_DIR=!SYSROOT!\.libscript_stamps"
set "STAMP_FILE=!STAMP_DIR!\dm_!DM!.stamp"

if not exist "!STAMP_DIR!" mkdir "!STAMP_DIR!"
if not exist "!SYSROOT!\etc" mkdir "!SYSROOT!\etc"

if exist "!STAMP_FILE!" (
    echo [SKIP]     FreeBSD display manager !DM! already configured in !SYSROOT!
    exit /b 0
)

echo [DM]       Configuring display manager: !DM!...

if "!DM!"=="lightdm" (
    findstr /C:"lightdm_enable=" "!SYSROOT!\etc\rc.conf" >nul 2>&1 || echo lightdm_enable="YES">> "!SYSROOT!\etc\rc.conf"
)
if "!DM!"=="sddm" (
    findstr /C:"sddm_enable=" "!SYSROOT!\etc\rc.conf" >nul 2>&1 || echo sddm_enable="YES">> "!SYSROOT!\etc\rc.conf"
)
if "!DM!"=="greetd" (
    findstr /C:"greetd_enable=" "!SYSROOT!\etc\rc.conf" >nul 2>&1 || echo greetd_enable="YES">> "!SYSROOT!\etc\rc.conf"
)
if "!DM!"=="gdm" (
    findstr /C:"gdm_enable=" "!SYSROOT!\etc\rc.conf" >nul 2>&1 || echo gdm_enable="YES">> "!SYSROOT!\etc\rc.conf"
)

echo !DATE! !TIME!> "!STAMP_FILE!"
echo [OK]       Display manager !DM! configured.
exit /b 0
