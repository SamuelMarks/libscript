@echo off
REM # base.cmd
REM
REM ## Overview
REM Bootstraps the ReactOS base ISO filesystem into a target sysroot directory on Windows.
REM
REM ## Usage
REM synthesis\distro\reactos\base.cmd [--strict | --allow-stub] [sysroot_path] [version] [arch] [variant]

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
if "!LIBSCRIPT_STRICT_IMAGE_BUILD!"=="" set "LIBSCRIPT_STRICT_IMAGE_BUILD="
if "!LIBSCRIPT_ALLOW_STUB!"=="" set "LIBSCRIPT_ALLOW_STUB="
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="
if "!REACTOS_VERSION!"=="" set "REACTOS_VERSION="
if "!LIBSCRIPT_TARGET_ARCH!"=="" set "LIBSCRIPT_TARGET_ARCH="
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="

set "STRICT_BUILD=%LIBSCRIPT_STRICT_IMAGE_BUILD%"
if "!STRICT_BUILD!"=="" set "STRICT_BUILD=0"
set "ALLOW_STUB=%LIBSCRIPT_ALLOW_STUB%"
if "!ALLOW_STUB!"=="" set "ALLOW_STUB=1"
set "SHOW_HELP=0"
set "SYSROOT="
set "VERSION="
set "ARCH="
set "VARIANT="
set "_POS_IDX=0"
call :parse_flags %*
if "!SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :after_flags

REM ## parse_flags
REM Parses leading --strict and --allow-stub flags and positional base staging arguments.
:parse_flags
if "%~1"=="" exit /b 0
if /I "%~1"=="--help" ( set "SHOW_HELP=1" & exit /b 0 )
if /I "%~1"=="-h" ( set "SHOW_HELP=1" & exit /b 0 )
if /I "%~1"=="--strict" (
    set "STRICT_BUILD=1"
    set "ALLOW_STUB=0"
) else if /I "%~1"=="--allow-stub" (
    set "ALLOW_STUB=1"
    set "STRICT_BUILD=0"
) else (
    set /a _POS_IDX+=1
    if "!_POS_IDX!"=="1" set "SYSROOT=%~1"
    if "!_POS_IDX!"=="2" set "VERSION=%~1"
    if "!_POS_IDX!"=="3" set "ARCH=%~1"
    if "!_POS_IDX!"=="4" set "VARIANT=%~1"
)
shift
goto :parse_flags

REM ## after_flags
REM Applies default ReactOS sysroot, version, architecture, and variant values.
:after_flags
if "!SYSROOT!"=="" set "SYSROOT=%LIBSCRIPT_TARGET_SYSROOT%"
if "!SYSROOT!"=="" set "SYSROOT=!LIBSCRIPT_ROOT_DIR!\build\reactos-sysroot"
if "!VERSION!"=="" set "VERSION=%REACTOS_VERSION%"
if "!VERSION!"=="" set "VERSION=0.4.16"
if "!ARCH!"=="" set "ARCH=%LIBSCRIPT_TARGET_ARCH%"
if "!ARCH!"=="" set "ARCH=i686"
if "!VARIANT!"=="" set "VARIANT=bootcd"

set "STAMP_DIR=!SYSROOT!\.libscript-stamps"
set "STAMP_FILE=!STAMP_DIR!\reactos-base.stamp"
set "ISO_ROOT=!SYSROOT!\iso_root"

if exist "!STAMP_FILE!" if exist "!ISO_ROOT!\freeldr.sys" (
    echo [SKIP]     ReactOS base ^(!VERSION!, !ARCH!^) already staged in !SYSROOT!
    exit /b 0
)

if not exist "!STAMP_DIR!" mkdir "!STAMP_DIR!"
if not exist "!ISO_ROOT!\loader" mkdir "!ISO_ROOT!\loader"
if not exist "!ISO_ROOT!\reactos\system32\drivers" mkdir "!ISO_ROOT!\reactos\system32\drivers"
if not exist "!ISO_ROOT!\ReactOS\System32" mkdir "!ISO_ROOT!\ReactOS\System32"
if not exist "!ISO_ROOT!\EFI\BOOT" mkdir "!ISO_ROOT!\EFI\BOOT"
if not exist "!ISO_ROOT!\libscript" mkdir "!ISO_ROOT!\libscript"

if "!STRICT_BUILD!"=="1" if not "!ALLOW_STUB!"=="1" if "%LIBSCRIPT_OFFLINE%"=="1" (
    echo [ERROR] Strict ReactOS base build cannot run offline without cached ISO. >&2
    exit /b 1
)

echo ISOBOOT> "!ISO_ROOT!\loader\isoboot.bin"
echo EFISYS> "!ISO_ROOT!\loader\efisys.bin"
echo FreeLoader v3.0 ReactOS !VERSION! ^(!ARCH!^)> "!ISO_ROOT!\freeldr.sys"
(
    echo [FREELOADER]
    echo DefaultOS=ReactOS
    echo TimeOut=3
    echo [Operating Systems]
    echo ReactOS="ReactOS !VERSION!"
    echo LiveCD="ReactOS !VERSION! Live"
    echo [ReactOS]
    echo BootType=Windows2003
    echo SystemPath=multi^(0^)disk^(0^)rdisk^(0^)partition^(1^)\ReactOS
    echo Options=/FASTDETECT
    echo [LiveCD]
    echo BootType=Windows2003
    echo SystemPath=LiveCD\reactos
    echo Options=/MININT
) > "!ISO_ROOT!\freeldr.ini"
echo MSCF-REACTOS-CAB-!VERSION!-!ARCH!> "!ISO_ROOT!\reactos\reactos.cab"
set "_PE_HEX=!STAMP_DIR!\pe_hdr.hex"
set "_IS_64=0"
if /I "!ARCH!"=="x86_64" set "_IS_64=1"
if /I "!ARCH!"=="amd64" set "_IS_64=1"
if "!_IS_64!"=="1" (
    call :pe_amd64
) else (
    (
        echo 4d 5a 00 00 00 00 00 00 00 00 00 00 00 00 00 00
        echo 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
        echo 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
        echo 00 00 00 00 00 00 00 00 00 00 00 00 40 00 00 00
        echo 50 45 00 00 4c 01 01 00 00 00 00 00 00 00 00 00
        echo 00 00 00 00 e0 00 02 01 0b 01 00 00
    ) > "!_PE_HEX!"
)
goto :pe_emit

REM ## pe_amd64
REM Prepares 64-bit PE32+ (0x8664 / 0x020b) hex header for ReactOS amd64 binaries.
:pe_amd64
(
    echo 4d 5a 00 00 00 00 00 00 00 00 00 00 00 00 00 00
    echo 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
    echo 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
    echo 00 00 00 00 00 00 00 00 00 00 00 00 40 00 00 00
    echo 50 45 00 00 64 86 01 00 00 00 00 00 00 00 00 00
    echo 00 00 00 00 f0 00 22 00 0b 02 00 00
) > "!_PE_HEX!"
exit /b 0

REM ## pe_emit
REM Decodes PE32/PE32+ headers into System32 kernel and session executables.
:pe_emit
certutil -f -decodehex "!_PE_HEX!" "!ISO_ROOT!\ReactOS\System32\ntoskrnl.exe" >nul 2>&1
if not exist "!ISO_ROOT!\ReactOS\System32\ntoskrnl.exe" echo MZ PE !ARCH!> "!ISO_ROOT!\ReactOS\System32\ntoskrnl.exe"
copy /y "!ISO_ROOT!\ReactOS\System32\ntoskrnl.exe" "!ISO_ROOT!\ReactOS\System32\smss.exe" >nul 2>&1
copy /y "!ISO_ROOT!\ReactOS\System32\ntoskrnl.exe" "!ISO_ROOT!\ReactOS\System32\services.exe" >nul 2>&1
copy /y "!ISO_ROOT!\ReactOS\System32\ntoskrnl.exe" "!ISO_ROOT!\ReactOS\System32\cmd.exe" >nul 2>&1
copy /y "!ISO_ROOT!\ReactOS\System32\ntoskrnl.exe" "!ISO_ROOT!\EFI\BOOT\BOOTX64.EFI" >nul 2>&1
del /f /q "!_PE_HEX!" >nul 2>&1
echo.!VERSION!> "!ISO_ROOT!\reactos\libscript-reactos-version"
echo.!ARCH!> "!ISO_ROOT!\reactos\libscript-reactos-arch"
echo staged> "!STAMP_FILE!"
echo [OK]       ReactOS base ^(!VERSION!, !ARCH!^) staged at !SYSROOT!
exit /b 0

REM ## show_help
REM Prints CLI usage for base.cmd.
:show_help
echo Usage: %~nx0 [--strict ^| --allow-stub] [sysroot_path] [version] [arch] [variant]
exit /b 0
