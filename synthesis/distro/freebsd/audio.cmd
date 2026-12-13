@echo off
REM # audio.cmd
REM ## Overview
REM Configures audio subsystems (native FreeBSD OSS, PipeWire, or none) inside FreeBSD target sysroot on Windows environments.
REM ## Usage
REM audio.cmd [sysroot_path] [subsystem]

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
    echo Usage: %~nx0 [sysroot_path] [subsystem]
    echo Configures FreeBSD audio subsystem.
    exit /b 0
)
if "%~1"=="-h" (
    echo Usage: %~nx0 [sysroot_path] [subsystem]
    echo Configures FreeBSD audio subsystem.
    exit /b 0
)

set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"

set "SYSROOT=%~1"
if "!SYSROOT!"=="" if defined LIBSCRIPT_TARGET_SYSROOT set "SYSROOT=!LIBSCRIPT_TARGET_SYSROOT!"
if "!SYSROOT!"=="" set "SYSROOT=!REPO_ROOT!\build\freebsd-sysroot"
set "SUBSYSTEM=%~2"
if "!SUBSYSTEM!"=="" set "SUBSYSTEM=oss"

set "STAMP_DIR=!SYSROOT!\.libscript_stamps"
set "STAMP_FILE=!STAMP_DIR!\audio_!SUBSYSTEM!.stamp"

if not exist "!STAMP_DIR!" mkdir "!STAMP_DIR!"
if not exist "!SYSROOT!\boot" mkdir "!SYSROOT!\boot"
if not exist "!SYSROOT!\etc" mkdir "!SYSROOT!\etc"

if exist "!STAMP_FILE!" (
    echo [SKIP]     FreeBSD audio subsystem !SUBSYSTEM! already configured in !SYSROOT!
    exit /b 0
)

echo [AUDIO]    Configuring audio subsystem: !SUBSYSTEM!...

if "!SUBSYSTEM!"=="oss" (
    findstr /C:"snd_driver_load=" "!SYSROOT!\boot\loader.conf" >nul 2>&1 || echo snd_driver_load="YES">> "!SYSROOT!\boot\loader.conf"
    findstr /C:"[localrules=10]" "!SYSROOT!\etc\devfs.rules" >nul 2>&1 || echo [localrules=10]>> "!SYSROOT!\etc\devfs.rules"
    findstr /C:"add path 'dsp*'" "!SYSROOT!\etc\devfs.rules" >nul 2>&1 || echo add path 'dsp*' mode 0666 group audio>> "!SYSROOT!\etc\devfs.rules"
    findstr /C:"add path 'audio*'" "!SYSROOT!\etc\devfs.rules" >nul 2>&1 || echo add path 'audio*' mode 0666 group audio>> "!SYSROOT!\etc\devfs.rules"
)
if "!SUBSYSTEM!"=="pipewire" (
    findstr /C:"snd_driver_load=" "!SYSROOT!\boot\loader.conf" >nul 2>&1 || echo snd_driver_load="YES">> "!SYSROOT!\boot\loader.conf"
    if not exist "!SYSROOT!\usr\local\etc\pipewire" mkdir "!SYSROOT!\usr\local\etc\pipewire"
)

echo !DATE! !TIME!> "!STAMP_FILE!"
echo [OK]       Audio subsystem !SUBSYSTEM! configured.
exit /b 0
