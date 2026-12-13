@echo off
REM # _profile_dispatch.cmd
REM
REM ## Overview
REM Internal T3 helper on Windows that inspects a declarative OS/kernel profile JSON and dispatches
REM format-first `package-as` invocations to the matching distro/kernel packager.
REM
REM ## Usage
REM synthesis\formats\_profile_dispatch.cmd <default_format> --profile <profile> [options...]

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

if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)

set "FMT=%~1"
if "!FMT!"=="" set "FMT=qcow2"
set "PROFILE="
set "OUTPUT="
set "FWD_FLAGS="
set "SHOW_HELP=0"
call :parse_pd_init %*
if "!SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :pd_done

REM ## parse_pd_init
REM Advances past the default format argument before parsing profile options.
:parse_pd_init
shift
goto :parse_pd

REM ## parse_pd
REM Parses CLI options forwarded from qcow2.cmd, raw_img.cmd, iso.cmd, or direct_kernel.cmd.
:parse_pd
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_A2=%~2"
set "_SHIFT=1"
if /I "!_A!"=="--help" ( set "SHOW_HELP=1" & exit /b 0 )
if /I "!_A!"=="-h" ( set "SHOW_HELP=1" & exit /b 0 )
if /I "!_A!"=="--profile" (
    set "PROFILE=!_A2!" & set "_SHIFT=2"
) else if /I "!_A!"=="-p" (
    set "PROFILE=!_A2!" & set "_SHIFT=2"
) else if /I "!_A:~0,10!"=="--profile=" (
    set "PROFILE=!_A:~10!"
) else if /I "!_A!"=="--format" (
    set "FMT=!_A2!" & set "_SHIFT=2"
) else if /I "!_A!"=="-f" (
    set "FMT=!_A2!" & set "_SHIFT=2"
) else if /I "!_A:~0,9!"=="--format=" (
    set "FMT=!_A:~9!"
) else if /I "!_A!"=="--output" (
    set "OUTPUT=!_A2!" & set "_SHIFT=2"
) else if /I "!_A!"=="--out" (
    set "OUTPUT=!_A2!" & set "_SHIFT=2"
) else if /I "!_A!"=="-o" (
    set "OUTPUT=!_A2!" & set "_SHIFT=2"
) else if /I "!_A:~0,9!"=="--output=" (
    set "OUTPUT=!_A:~9!"
) else if /I "!_A:~0,6!"=="--out=" (
    set "OUTPUT=!_A:~6!"
) else if /I "!_A!"=="--arch" (
    set "FWD_FLAGS=!FWD_FLAGS! --arch !_A2!" & set "_SHIFT=2"
) else if /I "!_A:~0,7!"=="--arch=" (
    set "FWD_FLAGS=!FWD_FLAGS! --arch=!_A:~7!"
) else if /I "!_A!"=="--initramfs-compress" (
    set "FWD_FLAGS=!FWD_FLAGS! --initramfs-compress !_A2!" & set "_SHIFT=2"
) else if /I "!_A:~0,21!"=="--initramfs-compress=" (
    set "FWD_FLAGS=!FWD_FLAGS! --initramfs-compress=!_A:~21!"
) else if /I "!_A!"=="--dry-run" (
    set "FWD_FLAGS=!FWD_FLAGS! --dry-run"
) else if /I "!_A!"=="--strict" (
    set "FWD_FLAGS=!FWD_FLAGS! --strict"
) else if /I "!_A!"=="--allow-stub" (
    set "FWD_FLAGS=!FWD_FLAGS! --allow-stub"
) else if /I "!_A!"=="--offline" (
    set "FWD_FLAGS=!FWD_FLAGS! --offline"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_pd

REM ## pd_done
REM Resolves the profile OS family and calls the appropriate distro format driver.
:pd_done
set "_P="
if defined PROFILE set "_P=!PROFILE:/=\!"
if not exist "!_P!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\!_P!.json" set "_P=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\!_P!.json"
if not exist "!_P!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\linux\!_P!.json" set "_P=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\linux\!_P!.json"
if not exist "!_P!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\lfs\!_P!.json" set "_P=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\lfs\!_P!.json"
if not exist "!_P!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\freebsd\!_P!.json" set "_P=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\freebsd\!_P!.json"
if not exist "!_P!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\illumos\!_P!.json" set "_P=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\illumos\!_P!.json"
if not exist "!_P!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\reactos\!_P!.json" set "_P=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\reactos\!_P!.json"
if not exist "!_P!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\dos\!_P!.json" set "_P=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\dos\!_P!.json"
if not exist "!_P!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\unikernel\!_P!.json" set "_P=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\unikernel\!_P!.json"
if not exist "!_P!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\rtos\!_P!.json" set "_P=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\rtos\!_P!.json"
set "PROFILE=!_P!"
if not exist "!PROFILE!" (
    echo [ERROR] Profile not found: !PROFILE! >&2
    exit /b 1
)

set "DRIVER=!SCRIPT_DIR!\linux_distro.cmd"
set "_OS_FAM="
where jq >nul 2>&1
if not errorlevel 1 (
    for /f "usebackq delims=" %%O in (`jq -r ".target.os_family // .target.os // empty" "!PROFILE!" 2^>nul`) do set "_OS_FAM=%%O"
)
if defined _OS_FAM (
    if /I "!_OS_FAM:~0,7!"=="freebsd" set "DRIVER=!SCRIPT_DIR!\freebsd_distro.cmd"
    if /I "!_OS_FAM:~0,7!"=="illumos" set "DRIVER=!SCRIPT_DIR!\illumos_distro.cmd"
    if /I "!_OS_FAM:~0,5!"=="sunos" set "DRIVER=!SCRIPT_DIR!\illumos_distro.cmd"
    if /I "!_OS_FAM:~0,7!"=="reactos" set "DRIVER=!SCRIPT_DIR!\reactos_distro.cmd"
    if /I "!_OS_FAM:~0,7!"=="freedos" set "DRIVER=!SCRIPT_DIR!\dos_distro.cmd"
    if /I "!_OS_FAM:~0,5!"=="msdos" set "DRIVER=!SCRIPT_DIR!\dos_distro.cmd"
    if /I "!_OS_FAM:~0,10!"=="unikernel-" set "DRIVER=!SCRIPT_DIR!\unikernel_img.cmd"
    if /I "!_OS_FAM:~0,5!"=="rtos-" set "DRIVER=!SCRIPT_DIR!\rtos_distro.cmd"
) else (
    findstr /I /C:"freebsd" /C:"freebsd_version" "!PROFILE!" >nul 2>&1 && set "DRIVER=!SCRIPT_DIR!\freebsd_distro.cmd"
    findstr /I /C:"illumos" /C:"sunos" /C:"illumos_version" "!PROFILE!" >nul 2>&1 && set "DRIVER=!SCRIPT_DIR!\illumos_distro.cmd"
    findstr /I /C:"reactos" /C:"reactos_version" "!PROFILE!" >nul 2>&1 && set "DRIVER=!SCRIPT_DIR!\reactos_distro.cmd"
    findstr /I /C:"freedos" /C:"msdos" /C:"dos_flavor" "!PROFILE!" >nul 2>&1 && set "DRIVER=!SCRIPT_DIR!\dos_distro.cmd"
    findstr /I /C:"unikernel-" "!PROFILE!" >nul 2>&1 && set "DRIVER=!SCRIPT_DIR!\unikernel_img.cmd"
    findstr /I /C:"rtos-" "!PROFILE!" >nul 2>&1 && set "DRIVER=!SCRIPT_DIR!\rtos_distro.cmd"
)

set "STACK="
if not "!OUTPUT!"=="" (
    call "!DRIVER!" --profile "!PROFILE!" --format "!FMT!" --output "!OUTPUT!" !FWD_FLAGS!
    exit /b !ERRORLEVEL!
)
call "!DRIVER!" --profile "!PROFILE!" --format "!FMT!" !FWD_FLAGS!
exit /b !ERRORLEVEL!

REM ## show_help
REM Displays usage instructions for _profile_dispatch.cmd.
:show_help
echo Usage: %~nx0 ^<default_format^> --profile ^<path^|preset^> [--output ^<path^>] [--dry-run] [--allow-stub]
exit /b 0
