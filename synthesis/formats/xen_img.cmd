@echo off
REM # xen_img.cmd
REM
REM ## Overview
REM Synthesizes Xen and XCP-ng PV/HVM virtual machine appliances on Windows, or exits 86 under Option A when native tools are absent.
REM
REM ## Usage
REM call synthesis\formats\xen_img.cmd [--allow-stub] [input_raw] [output_xen_img] [pv|hvm]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!LIBSCRIPT_ALLOW_STUB!"=="" set "LIBSCRIPT_ALLOW_STUB="
set "POS_1="
set "POS_2="
set "POS_3="
set "SHOW_HELP=0"
call :parse_args %*
if "!SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :args_done

REM ## parse_args
REM Parses --help and --allow-stub flags and positional arguments.
:parse_args
if "%~1"=="" exit /b 0
if /I "%~1"=="--help" ( set "SHOW_HELP=1" & exit /b 0 )
if /I "%~1"=="-h" ( set "SHOW_HELP=1" & exit /b 0 )
if /I "%~1"=="--allow-stub" (
    set "LIBSCRIPT_ALLOW_STUB=1"
) else if "!POS_1!"=="" (
    set "POS_1=%~1"
) else if "!POS_2!"=="" (
    set "POS_2=%~1"
) else if "!POS_3!"=="" (
    set "POS_3=%~1"
)
shift
goto :parse_args

REM ## args_done
REM Validates Option A native tool availability or explicit stub permission and synthesizes Xen image.
:args_done
set "INPUT=!POS_1!"
if "!INPUT!"=="" set "INPUT=!LIBSCRIPT_ROOT_DIR!\build\target.img"
set "OUT_FILE=!POS_2!"
if "!OUT_FILE!"=="" set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\xen-appliance.raw"
set "MODE=!POS_3!"
if "!MODE!"=="" set "MODE=hvm"

set "HAS_QEMU_IMG=0"
where qemu-img >nul 2>&1
if not errorlevel 1 set "HAS_QEMU_IMG=1"

if "!HAS_QEMU_IMG!"=="0" (
    if not "!LIBSCRIPT_ALLOW_STUB!"=="1" (
        echo [SKIP] Option A: qemu-img is unavailable on Windows for Xen appliance synthesis ^(pass --allow-stub or LIBSCRIPT_ALLOW_STUB=1^). 1>&2
        exit /b 86
    )
)

set "OUT_DIR="
for %%I in ("!OUT_FILE!") do set "OUT_DIR=%%~dpI"
if defined OUT_DIR if "!OUT_DIR:~-1!"=="\" set "OUT_DIR=!OUT_DIR:~0,-1!"
if not "!OUT_DIR!"=="" if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"

if exist "!OUT_FILE!" (
    echo [IDEMPOTENT] Target Xen appliance already exists: !OUT_FILE!
    exit /b 0
)

echo [XEN-IMG] Synthesizing Xen !MODE! appliance: !OUT_FILE!...

if "!HAS_QEMU_IMG!"=="1" (
    if /I "!OUT_FILE:~-4!"==".vhd" (
        if exist "!INPUT!" (
            qemu-img convert -f raw -O vpc -o "subformat=fixed,force_size" "!INPUT!" "!OUT_FILE!"
        ) else (
            qemu-img create -f vpc -o "subformat=fixed,force_size" "!OUT_FILE!" 10G >nul 2>&1
        )
    ) else (
        if exist "!INPUT!" (
            copy /y "!INPUT!" "!OUT_FILE!" >nul 2>&1
        ) else (
            qemu-img create -f raw "!OUT_FILE!" 10G >nul 2>&1
        )
    )
) else (
    if exist "!INPUT!" (
        copy /y "!INPUT!" "!OUT_FILE!" >nul 2>&1
    ) else (
        echo Xen Raw Image Stub ^(!MODE!^)> "!OUT_FILE!"
    )
)

echo [OK] Xen appliance synthesized successfully: !OUT_FILE!
exit /b 0

REM ## show_help
REM Displays usage instructions for xen_img.cmd.
:show_help
echo Usage: %~nx0 [--allow-stub] [input_raw] [output_xen_img] [pv^|hvm]
exit /b 0
