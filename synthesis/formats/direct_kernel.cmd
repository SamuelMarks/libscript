@echo off
REM # direct_kernel.cmd
REM ## Overview
REM Packages a target sysroot or declarative `--profile` into a direct-boot kernel + initrd bundle on Windows.
REM ## Usage
REM direct_kernel.cmd [--profile <path|preset>] [--kernel=<os>] [--allow-stub] [target_sysroot] [output_dir]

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
if "!LIBSCRIPT_TARGET_OS!"=="" set "LIBSCRIPT_TARGET_OS="
if "!LIBSCRIPT_TARGET_ARCH!"=="" set "LIBSCRIPT_TARGET_ARCH="
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="
if "!LIBSCRIPT_ALLOW_STUB!"=="" set "LIBSCRIPT_ALLOW_STUB="

if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)

echo %* | findstr /I /C:"--profile" /C:"-p " >nul 2>&1
if not errorlevel 1 (
    set "STACK="
    call "!SCRIPT_DIR!\_profile_dispatch.cmd" "direct-kernel" %*
    exit /b !ERRORLEVEL!
)

set "KERNEL_KIND=linux"
if not "%LIBSCRIPT_TARGET_OS%"=="" set "KERNEL_KIND=%LIBSCRIPT_TARGET_OS%"
set "TARGET_ARCH=x86_64"
if not "%LIBSCRIPT_TARGET_ARCH%"=="" set "TARGET_ARCH=%LIBSCRIPT_TARGET_ARCH%"
set "_DK_POS1="
set "_DK_POS2="
set "_DK_FWD_POS="
call :parse_dk_opts %*
goto :dk_opts_done

REM ## parse_dk_opts
REM Parses optional --kernel, --arch, and --allow-stub flags and positional paths.
:parse_dk_opts
set "_ARG=%~1"
if "!_ARG!"=="" exit /b 0
set "_ARG2=%~2"
set "_SHIFT=1"
if "!_ARG:~0,9!"=="--kernel=" (
    set "KERNEL_KIND=!_ARG:~9!"
) else if /I "!_ARG!"=="--kernel" (
    set "KERNEL_KIND=!_ARG2!"
    set "_SHIFT=2"
) else if "!_ARG:~0,7!"=="--arch=" (
    set "TARGET_ARCH=!_ARG:~7!"
) else if /I "!_ARG!"=="--arch" (
    set "TARGET_ARCH=!_ARG2!"
    set "_SHIFT=2"
) else if /I "!_ARG!"=="--allow-stub" (
    set "LIBSCRIPT_ALLOW_STUB=1"
) else (
    if "!_DK_POS1!"=="" (
        set "_DK_POS1=!_ARG!"
    ) else if "!_DK_POS2!"=="" (
        set "_DK_POS2=!_ARG!"
    )
    if defined _DK_FWD_POS (
        set "_DK_FWD_POS=!_DK_FWD_POS! "!_ARG!""
    ) else (
        set "_DK_FWD_POS="!_ARG!""
    )
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_dk_opts

REM ## dk_opts_done
REM Emits direct-kernel bundle natively for RTOS or delegates to vm_builder.cmd.
:dk_opts_done
if /I "!KERNEL_KIND!"=="zephyr" ( call :rtos_direct_kernel & exit /b !ERRORLEVEL! )
if /I "!KERNEL_KIND!"=="rtos-zephyr" ( call :rtos_direct_kernel & exit /b !ERRORLEVEL! )
if /I "!KERNEL_KIND!"=="freertos" ( call :rtos_direct_kernel & exit /b !ERRORLEVEL! )
if /I "!KERNEL_KIND!"=="rtos-freertos" ( call :rtos_direct_kernel & exit /b !ERRORLEVEL! )
goto :non_rtos_dk

REM ## rtos_direct_kernel
REM Synthesizes a direct-kernel RTOS bundle natively on Windows.
:rtos_direct_kernel
set "TARGET_SYSROOT=!_DK_POS1!"
if "!TARGET_SYSROOT!"=="" set "TARGET_SYSROOT=%LIBSCRIPT_TARGET_SYSROOT%"
if "!TARGET_SYSROOT!"=="" set "TARGET_SYSROOT=!LIBSCRIPT_ROOT_DIR!\build\target-sysroot"
set "OUT_DIR=!_DK_POS2!"
if "!OUT_DIR!"=="" set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\build\images\direct-kernel"
if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
set "LIBSCRIPT_TARGET_OS=!KERNEL_KIND!"
set "LIBSCRIPT_TARGET_SYSROOT=!TARGET_SYSROOT!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\kernel_stage.cmd" install || exit /b 1
if exist "!TARGET_SYSROOT!\boot\zephyr.elf" copy /y "!TARGET_SYSROOT!\boot\zephyr.elf" "!OUT_DIR!\kernel.bin" >nul
if exist "!TARGET_SYSROOT!\boot\freertos.elf" copy /y "!TARGET_SYSROOT!\boot\freertos.elf" "!OUT_DIR!\kernel.bin" >nul
> "!OUT_DIR!\initrd.img" echo RTOS Direct-Boot Descriptor
> "!OUT_DIR!\boot-manifest.json" echo {"kernel_family":"!KERNEL_KIND!","kernel_image":"kernel.bin","initrd_image":"initrd.img","mode":"native"}
> "!OUT_DIR!\.stamp.direct_kernel" echo mode=native
exit /b 0

REM ## non_rtos_dk
REM Handles stub or VM-delegated direct-kernel synthesis for POSIX OS kernels.
:non_rtos_dk
if "%LIBSCRIPT_ALLOW_STUB%"=="1" (
    set "OUT_DIR=!_DK_POS2!"
    if "!OUT_DIR!"=="" set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\build\images\direct-kernel"
    if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
    if exist "!OUT_DIR!\.stamp.direct_kernel" (
        if exist "!OUT_DIR!\boot-manifest.json" (
            findstr /I /C:"arch=!TARGET_ARCH!" "!OUT_DIR!\.stamp.direct_kernel" >nul 2>&1
            if not errorlevel 1 (
                echo [SKIP] Direct-boot kernel bundle already synthesized: !OUT_DIR!
                exit /b 0
            )
        )
    )
    echo LibScript Direct-Boot Kernel Stub ^(!TARGET_ARCH!^)> "!OUT_DIR!\kernel.bin"
    echo LibScript Direct-Boot Initrd Stub ^(!TARGET_ARCH!^)> "!OUT_DIR!\initrd.img"
    echo {"kernel_family":"!KERNEL_KIND!","arch":"!TARGET_ARCH!","kernel_image":"kernel.bin","initrd_image":"initrd.img","mode":"stub"}> "!OUT_DIR!\boot-manifest.json"
    (
        echo mode=stub
        echo arch=!TARGET_ARCH!
    ) > "!OUT_DIR!\.stamp.direct_kernel"
    exit /b 0
)

call "!LIBSCRIPT_ROOT_DIR!\engine\common\vm_builder.cmd" "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\direct_kernel.sh" "--kernel=!KERNEL_KIND!" !_DK_FWD_POS!
exit /b !ERRORLEVEL!

REM ## show_help
REM Displays usage instructions for direct_kernel.cmd.
:show_help
echo Usage: %~nx0 [--profile ^<path^|preset^>] [--kernel=^<os^>] [--allow-stub] [target_sysroot] [output_dir]
exit /b 0
