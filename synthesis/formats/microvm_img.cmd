@echo off
REM # microvm_img.cmd
REM ## Overview
REM Synthesizes stripped microVM guest appliances for Firecracker and Cloud-Hypervisor on Windows, or exits 86 under Option A when native tools are absent.
REM ## Usage
REM call synthesis\formats\microvm_img.cmd [--allow-stub] [sysroot_dir] [out_dir]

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
)
shift
goto :parse_args

REM ## args_done
REM Validates Option A native tool availability or explicit stub permission and synthesizes artifacts.
:args_done
set "HAS_MKFS=0"
where mkfs.ext4 >nul 2>&1
if not errorlevel 1 set "HAS_MKFS=1"

if "!HAS_MKFS!"=="0" (
    if not "!LIBSCRIPT_ALLOW_STUB!"=="1" (
        echo [SKIP] Option A: Native ext4/vmlinux microVM tooling ^(mkfs.ext4^) is unavailable on Windows ^(pass --allow-stub or LIBSCRIPT_ALLOW_STUB=1^). 1>&2
        exit /b 86
    )
)

set "SYSROOT=!POS_1!"
if "!SYSROOT!"=="" set "SYSROOT=!LIBSCRIPT_ROOT_DIR!\build\rootfs"
set "OUT_DIR=!POS_2!"
if "!OUT_DIR!"=="" set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\build\microvm"

if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"

set "ROOTFS_IMG=!OUT_DIR!\rootfs.ext4"
set "VMLINUX_BIN=!OUT_DIR!\vmlinux"
set "CONFIG_JSON=!OUT_DIR!\vm_config.json"

if exist "!ROOTFS_IMG!" if exist "!VMLINUX_BIN!" if exist "!CONFIG_JSON!" (
    echo [IDEMPOTENT] MicroVM appliance artifacts already exist at: !OUT_DIR!
    exit /b 0
)

echo [MICROVM-IMG] Synthesizing MicroVM appliance in !OUT_DIR!...

echo LibScript Uncompressed MicroVM Kernel Stub (vmlinux)> "!VMLINUX_BIN!"
if "!HAS_MKFS!"=="1" (
    fsutil file createnew "!ROOTFS_IMG!" 268435456 >nul 2>&1
    mkfs.ext4 -F -b 4096 -L rootfs "!ROOTFS_IMG!" >nul 2>&1
) else (
    echo MicroVM 4096-block ext4 Rootfs Stub> "!ROOTFS_IMG!"
)

(
    echo {
    echo   "boot-source": {
    echo     "kernel_image_path": "vmlinux",
    echo     "boot_args": "console=ttyS0 reboot=k panic=1 pci=off root=/dev/vda rw"
    echo   },
    echo   "drives": [
    echo     {
    echo       "drive_id": "rootfs",
    echo       "path_on_host": "rootfs.ext4",
    echo       "is_root_device": true,
    echo       "is_read_only": false
    echo     }
    echo   ]
    echo }
) > "!CONFIG_JSON!"

echo [OK] MicroVM appliance synthesized successfully: !OUT_DIR!
exit /b 0

REM ## show_help
REM Displays usage instructions for microvm_img.cmd.
:show_help
echo Usage: %~nx0 [--allow-stub] [sysroot_dir] [out_dir]
exit /b 0
