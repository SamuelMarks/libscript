@echo off
REM # display.cmd
REM ## Overview
REM Configures display server subsystems (Wayland, X11, none) and DRM kernel drivers inside FreeBSD target sysroot on Windows.
REM ## Usage
REM display.cmd [sysroot_path] [protocol] [driver]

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
    echo Usage: %~nx0 [sysroot_path] [protocol] [driver]
    echo Configures FreeBSD display subsystem.
    exit /b 0
)
if "%~1"=="-h" (
    echo Usage: %~nx0 [sysroot_path] [protocol] [driver]
    echo Configures FreeBSD display subsystem.
    exit /b 0
)

set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"

set "SYSROOT=%~1"
if "!SYSROOT!"=="" if defined LIBSCRIPT_TARGET_SYSROOT set "SYSROOT=!LIBSCRIPT_TARGET_SYSROOT!"
if "!SYSROOT!"=="" set "SYSROOT=!REPO_ROOT!\build\freebsd-sysroot"
set "PROTOCOL=%~2"
if "!PROTOCOL!"=="" set "PROTOCOL=none"
set "DRIVER=%~3"
if "!DRIVER!"=="" set "DRIVER=drm-kmod"

set "STAMP_DIR=!SYSROOT!\.libscript_stamps"
set "STAMP_FILE=!STAMP_DIR!\display_!PROTOCOL!.stamp"

if not exist "!STAMP_DIR!" mkdir "!STAMP_DIR!"
if not exist "!SYSROOT!\etc" mkdir "!SYSROOT!\etc"

if exist "!STAMP_FILE!" (
    echo [SKIP]     FreeBSD display protocol !PROTOCOL! already configured in !SYSROOT!
    exit /b 0
)

echo [DISPLAY]  Configuring display protocol: !PROTOCOL! ^(driver: !DRIVER!^)...

if "!PROTOCOL!"=="none" (
    echo [DISPLAY]  Headless mode active, zero display packages staged.
    echo !DATE! !TIME!> "!STAMP_FILE!"
    exit /b 0
)

if "!DRIVER!"=="drm-kmod" (
    findstr /C:"virtio_gpu.ko" "!SYSROOT!\etc\rc.conf" >nul 2>&1 || echo kld_list="${kld_list:-} /boot/modules/virtio_gpu.ko">> "!SYSROOT!\etc\rc.conf"
)

findstr /C:"[system=10]" "!SYSROOT!\etc\devfs.rules" >nul 2>&1 || echo [system=10]>> "!SYSROOT!\etc\devfs.rules"
findstr /C:"add path 'dri/*'" "!SYSROOT!\etc\devfs.rules" >nul 2>&1 || echo add path 'dri/*' mode 0666 group video>> "!SYSROOT!\etc\devfs.rules"
findstr /C:"add path 'drm/*'" "!SYSROOT!\etc\devfs.rules" >nul 2>&1 || echo add path 'drm/*' mode 0666 group video>> "!SYSROOT!\etc\devfs.rules"
findstr /C:"add path 'input/*'" "!SYSROOT!\etc\devfs.rules" >nul 2>&1 || echo add path 'input/*' mode 0660 group video>> "!SYSROOT!\etc\devfs.rules"
findstr /C:"devfs_system_ruleset=" "!SYSROOT!\etc\rc.conf" >nul 2>&1 || echo devfs_system_ruleset="system">> "!SYSROOT!\etc\rc.conf"

if "!PROTOCOL!"=="wayland" (
    findstr /C:"seatd_enable=" "!SYSROOT!\etc\rc.conf" >nul 2>&1 || echo seatd_enable="YES">> "!SYSROOT!\etc\rc.conf"
)
if "!PROTOCOL!"=="x11" (
    if not exist "!SYSROOT!\usr\local\etc\X11\xorg.conf.d" mkdir "!SYSROOT!\usr\local\etc\X11\xorg.conf.d"
)

echo !DATE! !TIME!> "!STAMP_FILE!"
echo [OK]       Display protocol !PROTOCOL! configured.
exit /b 0
