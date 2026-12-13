@echo off
REM # triplets.cmd
REM ## Overview
REM Standard cross-toolchain triplet and compiler security flags definitions for Windows. Exports canonical target triplets, security hardening flags, and SOURCE_DATE_EPOCH.
REM ## Usage
REM triplets.cmd [target_arch] [target_libc] [target_os]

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
if "!LIBSCRIPT_TARGET_ARCH!"=="" set "LIBSCRIPT_TARGET_ARCH="
if "!LIBSCRIPT_TARGET_LIBC!"=="" set "LIBSCRIPT_TARGET_LIBC="
if "!LIBSCRIPT_TARGET_OS!"=="" set "LIBSCRIPT_TARGET_OS="
if "!LIBSCRIPT_RTOS_BOARD!"=="" set "LIBSCRIPT_RTOS_BOARD="
if "!CC_BACKEND!"=="" set "CC_BACKEND="
if "!LIBSCRIPT_TRIPLETS_QUIET!"=="" set "LIBSCRIPT_TRIPLETS_QUIET="

if "%~1"=="--help" (
    echo Usage: %~nx0 [target_arch] [target_libc] [target_os]
    echo Exports standard cross-toolchain triplet definitions.
    exit /b 0
)
if "%~1"=="-h" (
    echo Usage: %~nx0 [target_arch] [target_libc] [target_os]
    echo Exports standard cross-toolchain triplet definitions.
    exit /b 0
)

set "TARGET_ARCH=%~1"
if "!TARGET_ARCH!"=="" (
    if not "!LIBSCRIPT_TARGET_ARCH!"=="" (
        set "TARGET_ARCH=!LIBSCRIPT_TARGET_ARCH!"
    ) else (
        set "TARGET_ARCH=x86_64"
    )
)

set "TARGET_LIBC=%~2"
if "!TARGET_LIBC!"=="" (
    if not "!LIBSCRIPT_TARGET_LIBC!"=="" (
        set "TARGET_LIBC=!LIBSCRIPT_TARGET_LIBC!"
    ) else (
        set "TARGET_LIBC=glibc"
    )
)

set "TARGET_OS=%~3"
if "!TARGET_OS!"=="" (
    if not "!LIBSCRIPT_TARGET_OS!"=="" (
        set "TARGET_OS=!LIBSCRIPT_TARGET_OS!"
    ) else (
        set "TARGET_OS=linux"
    )
)

set "RTOS_BOARD=%LIBSCRIPT_RTOS_BOARD%"
set "_IS_FREESTANDING=0"
set "_TRIPLET_KIND=default"

if /I "!RTOS_BOARD!"=="native_sim" set "_TRIPLET_KIND=sim"
if /I "!RTOS_BOARD!"=="native_sim_64" set "_TRIPLET_KIND=sim"
if /I "!RTOS_BOARD!"=="posix_gcc" set "_TRIPLET_KIND=sim"
if /I "!RTOS_BOARD!"=="win32_sim" set "_TRIPLET_KIND=sim"
if /I "!RTOS_BOARD!"=="msvc_ming_win32" set "_TRIPLET_KIND=sim"

if "!_TRIPLET_KIND!"=="default" (
    if /I "!TARGET_OS!"=="zephyr" set "_TRIPLET_KIND=zephyr"
    if /I "!TARGET_OS!"=="rtos-zephyr" set "_TRIPLET_KIND=zephyr"
    if /I "!TARGET_OS!"=="freertos" set "_TRIPLET_KIND=freertos"
    if /I "!TARGET_OS!"=="rtos-freertos" set "_TRIPLET_KIND=freertos"
    if defined TARGET_OS (
        if /I "!TARGET_OS:~0,7!"=="freedos" set "_TRIPLET_KIND=dos"
        if /I "!TARGET_OS:~0,5!"=="msdos" set "_TRIPLET_KIND=dos"
    )
    if /I "!TARGET_OS!"=="dos32" set "_TRIPLET_KIND=dos"
    if /I "!TARGET_OS!"=="dos" set "_TRIPLET_KIND=dos"
)

if "!_TRIPLET_KIND!"=="sim" (
    call :sim_triplet
) else if "!_TRIPLET_KIND!"=="zephyr" (
    call :zephyr_triplet
) else if "!_TRIPLET_KIND!"=="freertos" (
    call :freertos_triplet
) else if "!_TRIPLET_KIND!"=="dos" (
    call :dos_triplet
) else if /I "!TARGET_OS!"=="freebsd" (
    set "LIBSCRIPT_TARGET_TRIPLET=!TARGET_ARCH!-unknown-freebsd14.0"
) else if /I "!TARGET_OS!"=="reactos" (
    if /I "!TARGET_ARCH!"=="x86_64" (
        set "LIBSCRIPT_TARGET_TRIPLET=x86_64-w64-mingw32"
    ) else if /I "!TARGET_ARCH!"=="amd64" (
        set "LIBSCRIPT_TARGET_TRIPLET=x86_64-w64-mingw32"
    ) else (
        set "LIBSCRIPT_TARGET_TRIPLET=i686-w64-mingw32"
    )
) else if /I "!TARGET_OS!"=="unikraft" (
    set "LIBSCRIPT_TARGET_TRIPLET=!TARGET_ARCH!-unikraft-elf"
) else (
    if "!TARGET_LIBC!"=="musl" (
        set "LIBSCRIPT_TARGET_TRIPLET=!TARGET_ARCH!-libscript-linux-musl"
    ) else (
        set "LIBSCRIPT_TARGET_TRIPLET=!TARGET_ARCH!-libscript-linux-gnu"
    )
)

call :triplet_done
goto :_export_triplet

REM ## dos_triplet
REM Resolves canonical 16-bit real-mode or 32-bit OpenWatcom/DJGPP DOS target triplet.
:dos_triplet
set "LIBSCRIPT_TARGET_TRIPLET=i586-pc-msdosdjgpp"
if /I "!TARGET_LIBC!"=="watcom-libc" set "LIBSCRIPT_TARGET_TRIPLET=i386-pc-msdoswatcom"
if /I "!TARGET_ARCH!"=="i8086" set "LIBSCRIPT_TARGET_TRIPLET=ia16-pc-msdos" & set "_IS_FREESTANDING=1"
if /I "!TARGET_ARCH!"=="8086" set "LIBSCRIPT_TARGET_TRIPLET=ia16-pc-msdos" & set "_IS_FREESTANDING=1"
if /I "!TARGET_ARCH!"=="ia16" set "LIBSCRIPT_TARGET_TRIPLET=ia16-pc-msdos" & set "_IS_FREESTANDING=1"
if /I "!TARGET_LIBC!"=="dos16-libc" set "LIBSCRIPT_TARGET_TRIPLET=ia16-pc-msdos" & set "_IS_FREESTANDING=1"
if /I "!TARGET_LIBC!"=="dos-fcb-none" set "LIBSCRIPT_TARGET_TRIPLET=ia16-pc-msdos" & set "_IS_FREESTANDING=1"
exit /b 0

REM ## sim_triplet
REM Assigns host native Windows simulator triplet for RTOS simulator targets.
:sim_triplet
set "LIBSCRIPT_TARGET_TRIPLET=x86_64-pc-windows-msvc"
set "_IS_FREESTANDING=0"
exit /b 0

REM ## zephyr_triplet
REM Resolves canonical Zephyr SDK bare-metal target triplet.
:zephyr_triplet
set "_IS_FREESTANDING=1"
set "LIBSCRIPT_TARGET_TRIPLET=x86_64-zephyr-elf"
if /I "!TARGET_ARCH!"=="arm" set "LIBSCRIPT_TARGET_TRIPLET=arm-zephyr-eabi"
if /I "!TARGET_ARCH!"=="armv7m" set "LIBSCRIPT_TARGET_TRIPLET=arm-zephyr-eabi"
if /I "!TARGET_ARCH!"=="armv8m" set "LIBSCRIPT_TARGET_TRIPLET=arm-zephyr-eabi"
if /I "!TARGET_ARCH!"=="armv7l" set "LIBSCRIPT_TARGET_TRIPLET=arm-zephyr-eabi"
if /I "!TARGET_ARCH!"=="aarch64" set "LIBSCRIPT_TARGET_TRIPLET=aarch64-zephyr-elf"
if /I "!TARGET_ARCH!"=="arm64" set "LIBSCRIPT_TARGET_TRIPLET=aarch64-zephyr-elf"
if /I "!TARGET_ARCH!"=="riscv32" set "LIBSCRIPT_TARGET_TRIPLET=riscv32-zephyr-elf"
if /I "!TARGET_ARCH!"=="riscv64" set "LIBSCRIPT_TARGET_TRIPLET=riscv64-zephyr-elf"
if /I "!TARGET_ARCH!"=="xtensa" set "LIBSCRIPT_TARGET_TRIPLET=xtensa-zephyr-elf"
exit /b 0

REM ## freertos_triplet
REM Resolves canonical FreeRTOS bare-metal ELF target triplet.
:freertos_triplet
set "_IS_FREESTANDING=1"
set "LIBSCRIPT_TARGET_TRIPLET=x86_64-unknown-elf"
if /I "!TARGET_ARCH!"=="arm" set "LIBSCRIPT_TARGET_TRIPLET=arm-none-eabi"
if /I "!TARGET_ARCH!"=="armv7m" set "LIBSCRIPT_TARGET_TRIPLET=arm-none-eabi"
if /I "!TARGET_ARCH!"=="armv8m" set "LIBSCRIPT_TARGET_TRIPLET=arm-none-eabi"
if /I "!TARGET_ARCH!"=="armv7l" set "LIBSCRIPT_TARGET_TRIPLET=arm-none-eabi"
if /I "!TARGET_ARCH!"=="aarch64" set "LIBSCRIPT_TARGET_TRIPLET=aarch64-none-elf"
if /I "!TARGET_ARCH!"=="arm64" set "LIBSCRIPT_TARGET_TRIPLET=aarch64-none-elf"
if /I "!TARGET_ARCH!"=="riscv32" set "LIBSCRIPT_TARGET_TRIPLET=riscv32-unknown-elf"
if /I "!TARGET_ARCH!"=="riscv64" set "LIBSCRIPT_TARGET_TRIPLET=riscv64-unknown-elf"
exit /b 0

REM ## triplet_done
REM Applies freestanding or hosted compiler security flags once target triplet is resolved.
:triplet_done
if /I "!TARGET_LIBC!"=="newlib" set "_IS_FREESTANDING=1"
if /I "!TARGET_LIBC!"=="picolibc" set "_IS_FREESTANDING=1"
if /I "!TARGET_LIBC!"=="nolibc" set "_IS_FREESTANDING=1"
if /I "!TARGET_LIBC!"=="zephyr-minimal" set "_IS_FREESTANDING=1"
if /I "!TARGET_LIBC!"=="freertos-none" set "_IS_FREESTANDING=1"
if /I "!TARGET_LIBC!"=="dos16-libc" set "_IS_FREESTANDING=1"
if /I "!TARGET_LIBC!"=="dos-fcb-none" set "_IS_FREESTANDING=1"

set "_IS_DOS_TARGET=0"
if defined TARGET_OS (
    if /I "!TARGET_OS:~0,7!"=="freedos" set "_IS_DOS_TARGET=1"
    if /I "!TARGET_OS:~0,5!"=="msdos" set "_IS_DOS_TARGET=1"
)
if /I "!TARGET_OS!"=="dos32" set "_IS_DOS_TARGET=1"
if /I "!TARGET_OS!"=="dos" set "_IS_DOS_TARGET=1"

if "!_IS_DOS_TARGET!"=="1" (
    set "LIBSCRIPT_SECURITY_CFLAGS=-O2 -fno-common"
    set "LIBSCRIPT_SECURITY_LDFLAGS="
) else if "!_IS_FREESTANDING!"=="1" (
    set "LIBSCRIPT_SECURITY_CFLAGS=-fno-common -ffreestanding -fdata-sections -ffunction-sections"
    set "LIBSCRIPT_SECURITY_LDFLAGS=-Wl,--gc-sections"
) else if /I "!TARGET_OS!"=="reactos" (
    set "LIBSCRIPT_SECURITY_CFLAGS=-O2 -pipe -fno-common -D_FORTIFY_SOURCE=2"
    if /I "!LIBSCRIPT_TARGET_TRIPLET!"=="x86_64-w64-mingw32" (
        set "LIBSCRIPT_SECURITY_LDFLAGS=-Wl,--nxcompat -Wl,--dynamicbase -Wl,--high-entropy-va"
    ) else (
        set "LIBSCRIPT_SECURITY_LDFLAGS=-Wl,--nxcompat -Wl,--dynamicbase"
    )
) else (
    set "LIBSCRIPT_SECURITY_CFLAGS=-fno-common -fPIC -fstack-protector-strong -D_FORTIFY_SOURCE=2"
    set "LIBSCRIPT_SECURITY_LDFLAGS=-Wl,-z,relro -Wl,-z,now"
)
if not defined SOURCE_DATE_EPOCH set "SOURCE_DATE_EPOCH=1700000000"

call :resolve_compiler_flags "%CC_BACKEND%"

if not "%LIBSCRIPT_TRIPLETS_QUIET%"=="1" (
    echo [INFO] Triplet: !LIBSCRIPT_TARGET_TRIPLET!
    echo [INFO] CFLAGS:  !LIBSCRIPT_SECURITY_CFLAGS!
)
exit /b 0

REM ## resolve_compiler_flags
REM Resolves compiler-specific security and optimization flags, omitting GNU-only hardening flags for minimal compilers such as tcc and custom-cc.
:resolve_compiler_flags
set "_cc_id=%~1"
if "!_cc_id!"=="" set "_cc_id=default"
if /i "!_cc_id!"=="tcc" (
    set "LIBSCRIPT_COMPILER_CFLAGS=-O2"
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="custom-cc" (
    set "LIBSCRIPT_COMPILER_CFLAGS=-O2"
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="edgcpp" (
    set "LIBSCRIPT_COMPILER_CFLAGS=-O2"
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="openwatcom" (
    set "LIBSCRIPT_COMPILER_CFLAGS=-O2"
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="wcl386" (
    set "LIBSCRIPT_COMPILER_CFLAGS=-O2"
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="wcc" (
    set "LIBSCRIPT_COMPILER_CFLAGS=-O2"
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="djgpp" (
    set "LIBSCRIPT_COMPILER_CFLAGS=-O2 -fno-common"
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="nasm" (
    set "LIBSCRIPT_COMPILER_CFLAGS="
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="jwasm" (
    set "LIBSCRIPT_COMPILER_CFLAGS="
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="fasm" (
    set "LIBSCRIPT_COMPILER_CFLAGS="
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
if /i "!_cc_id!"=="msvc" (
    set "LIBSCRIPT_COMPILER_CFLAGS=/O2"
    set "LIBSCRIPT_COMPILER_LDFLAGS="
    exit /b 0
)
set "LIBSCRIPT_COMPILER_CFLAGS=!LIBSCRIPT_SECURITY_CFLAGS! -O2"
set "LIBSCRIPT_COMPILER_LDFLAGS=!LIBSCRIPT_SECURITY_LDFLAGS!"
exit /b 0

REM ## _export_triplet
REM Exports resolved triplet and compiler security flag environment variables to the caller scope.
:_export_triplet
endlocal & (
    set "LIBSCRIPT_TARGET_TRIPLET=%LIBSCRIPT_TARGET_TRIPLET%"
    set "LIBSCRIPT_SECURITY_CFLAGS=%LIBSCRIPT_SECURITY_CFLAGS%"
    set "LIBSCRIPT_SECURITY_LDFLAGS=%LIBSCRIPT_SECURITY_LDFLAGS%"
    set "LIBSCRIPT_COMPILER_CFLAGS=%LIBSCRIPT_COMPILER_CFLAGS%"
    set "LIBSCRIPT_COMPILER_LDFLAGS=%LIBSCRIPT_COMPILER_LDFLAGS%"
    set "SOURCE_DATE_EPOCH=%SOURCE_DATE_EPOCH%"
)
exit /b 0
