@echo off
REM # cli.cmd
REM ## Overview
REM Tier 3 (T3) unified synthesis CLI router on Windows dispatching OS image assembly, native installer packaging,
REM offline cache hydration, distro synthesis, repo generation, and `package-as` format drivers.
REM ## Usage
REM call synthesis\cli.cmd <synthesize|build-image|build-installer|hydrate-cache|distro|repogen|package-as> [args...]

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
if "!CMD!"=="" set "CMD="
set "SUBCMD="
if defined CMD set "SUBCMD=!CMD!"
if "!SUBCMD!"=="" set "SUBCMD=%~1"
if "!SUBCMD!"=="" ( call :show_help & exit /b 0 )
if /i "!SUBCMD!"=="--help" ( call :show_help & exit /b 0 )
if /i "!SUBCMD!"=="-h" ( call :show_help & exit /b 0 )
set "_SKIP=0"
if /i "%~1"=="!SUBCMD!" set "_SKIP=1"

set "IS_DIRECT_SUBCMD=0"
if /i "!SUBCMD!"=="synthesize" set "IS_DIRECT_SUBCMD=1"
if /i "!SUBCMD!"=="synthesize-image" set "IS_DIRECT_SUBCMD=1"
if /i "!SUBCMD!"=="build-image" set "IS_DIRECT_SUBCMD=1"
if /i "!SUBCMD!"=="build-installer" set "IS_DIRECT_SUBCMD=1"
if /i "!SUBCMD!"=="hydrate-cache" set "IS_DIRECT_SUBCMD=1"
if /i "!SUBCMD!"=="distro" set "IS_DIRECT_SUBCMD=1"
if /i "!SUBCMD!"=="repogen" set "IS_DIRECT_SUBCMD=1"

set "PKG_TYPE="
if "!IS_DIRECT_SUBCMD!"=="0" (
    if /i "!SUBCMD!"=="package-as" (
        if "!_SKIP!"=="1" (
            set "PKG_TYPE=%~2"
            set "_SKIP=2"
        ) else (
            set "PKG_TYPE=%~1"
            set "_SKIP=1"
        )
    ) else (
        set "PKG_TYPE=!SUBCMD!"
    )
)

set "ARG_COUNT=0"
set "ARG_1="
set "FWD_ARGS="
set "FWD_ARGS_2="
call :collect_args_loop %*
goto :prescan_flags

REM ## collect_args_loop
REM Accumulates all remaining CLI arguments beyond %9 without splitting on '=' or ','.
:collect_args_loop
if "%~1"=="" if "%1"=="" exit /b 0
set "_CA=%~1"
REM wincheck disable=CMD2003
if !_SKIP! GTR 0 (
    set /a _SKIP-=1
) else (
    set /a ARG_COUNT+=1
    REM wincheck disable=CMD2013
    set "ARG_!ARG_COUNT!=!_CA!"
    if defined FWD_ARGS (
        set "FWD_ARGS=!FWD_ARGS! "!_CA!""
    ) else (
        set "FWD_ARGS="!_CA!""
    )
    REM wincheck disable=CMD2003
    if !ARG_COUNT! GTR 1 (
        if defined FWD_ARGS_2 (
            set "FWD_ARGS_2=!FWD_ARGS_2! "!_CA!""
        ) else (
            set "FWD_ARGS_2="!_CA!""
        )
    )
)
shift
goto :collect_args_loop

REM ## prescan_flags
REM Pre-scans collected CLI arguments for global variant policy flags.
:prescan_flags
set "_HAS_EMIT_SCRIPT=0"
set "_PS_PREV="
for /L %%I in (1,1,!ARG_COUNT!) do (
    REM wincheck disable=CMD2012
    set "_SA=!ARG_%%I!"
    if not "!_PS_PREV!"=="" (
        call :apply_prev_flag "!_PS_PREV!" "!_SA!"
        set "_PS_PREV="
    ) else (
        call :inspect_single_flag "!_SA!"
    )
)

if /i "!SUBCMD!"=="synthesize" ( call :do_synthesize & exit /b !errorlevel! )
if /i "!SUBCMD!"=="synthesize-image" ( call :do_synthesize & exit /b !errorlevel! )
if /i "!SUBCMD!"=="build-image" ( call :do_synthesize & exit /b !errorlevel! )
if /i "!SUBCMD!"=="build-installer" ( call :do_build_installer & exit /b !errorlevel! )
if /i "!SUBCMD!"=="hydrate-cache" ( call :do_hydrate_cache & exit /b !errorlevel! )
if /i "!SUBCMD!"=="distro" ( call :do_distro & exit /b !errorlevel! )
if /i "!SUBCMD!"=="repogen" ( call :do_repogen & exit /b !errorlevel! )

if /i "!PKG_TYPE!"=="docker" ( call :fmt_dockerfile & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="dockerfile" ( call :fmt_dockerfile & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="docker_compose" ( call :fmt_docker_compose & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="docker-compose" ( call :fmt_docker_compose & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="msi" ( call :fmt_msi & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="innosetup" ( call :fmt_inno & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="inno" ( call :fmt_inno & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="nsis" ( call :fmt_nsis & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="deb" ( call :fmt_deb & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="rpm" ( call :fmt_rpm & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="apk" ( call :fmt_apk & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="txz" ( call :fmt_txz & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="p5p" ( call :fmt_p5p & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="ips" ( call :fmt_p5p & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="pkg" ( call :fmt_pkg & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="dmg" ( call :fmt_dmg & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="tui" ( call :fmt_tui & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="raw-img" ( call :fmt_raw_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="raw_img" ( call :fmt_raw_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="img" ( call :fmt_raw_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="qcow2" ( call :fmt_qcow2 & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="vmdk" ( call :fmt_qcow2 & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="vdi" ( call :fmt_qcow2 & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="iso" ( call :fmt_iso & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="rootfs-tar" ( call :fmt_rootfs_tar & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="rootfs_tar" ( call :fmt_rootfs_tar & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="bsd-img" ( call :fmt_bsd_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="bsd_img" ( call :fmt_bsd_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="linux-distro" ( call :fmt_linux_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="linux_distro" ( call :fmt_linux_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="linux-kernel" ( call :fmt_linux_kernel & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="linux_kernel" ( call :fmt_linux_kernel & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="illumos-distro" ( call :fmt_illumos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="illumos_distro" ( call :fmt_illumos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="freebsd-distro" ( call :fmt_freebsd_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="freebsd_distro" ( call :fmt_freebsd_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="reactos-distro" ( call :fmt_reactos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="reactos_distro" ( call :fmt_reactos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="dos-distro" ( call :fmt_dos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="dos_distro" ( call :fmt_dos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="freedos-distro" ( call :fmt_dos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="freedos_distro" ( call :fmt_dos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="msdos-distro" ( call :fmt_msdos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="msdos_distro" ( call :fmt_msdos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="floppy-img" ( call :fmt_dos_floppy & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="floppy_img" ( call :fmt_dos_floppy & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="dos-floppy" ( call :fmt_dos_floppy & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="rtos-distro" ( call :fmt_rtos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="rtos_distro" ( call :fmt_rtos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="zephyr-distro" ( call :fmt_rtos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="zephyr_distro" ( call :fmt_rtos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="freertos-distro" ( call :fmt_rtos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="freertos_distro" ( call :fmt_rtos_distro & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="unikernel" ( call :fmt_unikernel & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="unikernel-img" ( call :fmt_unikernel & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="unikernel_img" ( call :fmt_unikernel & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="unikernel-distro" ( call :fmt_unikernel & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="unikernel_distro" ( call :fmt_unikernel & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="docker-image" ( call :fmt_container_base & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="docker_image" ( call :fmt_container_base & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="oci-image" ( call :fmt_container_base & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="oci_image" ( call :fmt_container_base & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="qemu-qcow2" ( call :fmt_qemu_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="vmware-vmdk" ( call :fmt_vmware_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="hyperv-vhd" ( call :fmt_hyperv_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="hyperv-vhdx" ( call :fmt_hyperv_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="proxmox-template" ( call :fmt_proxmox_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="virtualbox-vdi" ( call :fmt_virtualbox_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="virtualbox-ova" ( call :fmt_virtualbox_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="ova" ( call :fmt_virtualbox_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="xen-img" ( call :fmt_xen_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="microvm-disk" ( call :fmt_microvm_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="aws-ami" ( call :fmt_aws_ami & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="azure-vhd" ( call :fmt_azure_vhd & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="gcp-image" ( call :fmt_gcp_image & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="cloud-img" ( call :fmt_cloud_img & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="vagrant-box" ( call :fmt_vagrantfile & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="vagrant_box" ( call :fmt_vagrantfile & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="vagrant" ( call :fmt_vagrantfile & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="vagrantfile" ( call :fmt_vagrantfile & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="disk-builder" ( call :fmt_disk_builder & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="disk_builder" ( call :fmt_disk_builder & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="zfs-stream" ( call :fmt_zfs_stream & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="zfs_stream" ( call :fmt_zfs_stream & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="direct-kernel" ( call :fmt_direct_kernel & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="direct_kernel" ( call :fmt_direct_kernel & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="uki" ( call :fmt_uki & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="firmware-elf" ( call :fmt_firmware & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="firmware-bin" ( call :fmt_firmware & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="firmware_bin" ( call :fmt_firmware & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="firmware-hex" ( call :fmt_firmware & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="firmware-uf2" ( call :fmt_firmware & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="mcuboot-signed" ( call :fmt_firmware & exit /b !errorlevel! )
if /i "!PKG_TYPE!"=="renode-resc" ( call :fmt_firmware & exit /b !errorlevel! )

echo Error: Unsupported synthesis package format '!PKG_TYPE!'. >&2
exit /b 1

REM ## inspect_single_flag
REM Inspects one pre-scanned CLI token for global variant policy flags.
:inspect_single_flag
set "_ISF=%~1"
if "!_ISF!"=="" exit /b 0
if /i "!_ISF!"=="--emit-script" ( set "_HAS_EMIT_SCRIPT=1" & exit /b 0 )
if /i "!_ISF!"=="--prefer-distro" ( set "LIBSCRIPT_CLI_VARIANT=distro" & set "LIBSCRIPT_VARIANT=distro" & exit /b 0 )
if /i "!_ISF!"=="--choose-official" ( set "LIBSCRIPT_CLI_VARIANT=distro" & set "LIBSCRIPT_VARIANT=distro" & exit /b 0 )
if /i "!_ISF!"=="--prefer-libscript" ( set "LIBSCRIPT_CLI_VARIANT=libscript" & set "LIBSCRIPT_VARIANT=libscript" & exit /b 0 )
REM wincheck disable=CMD2013
if /i "!_ISF!"=="--strict-variant" ( set "LIBSCRIPT_STRICT_VARIANT=1" & set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error" & set "LIBSCRIPT_VARIANT_FALLBACK=error" & exit /b 0 )
REM wincheck disable=CMD2013
if /i "!_ISF!"=="--no-variant-fallback" ( set "LIBSCRIPT_STRICT_VARIANT=1" & set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error" & set "LIBSCRIPT_VARIANT_FALLBACK=error" & exit /b 0 )
if /i "!_ISF!"=="--distro-components" ( set "_PS_PREV=--distro-components" & exit /b 0 )
if /i "!_ISF:~0,20!"=="--distro-components=" ( call :append_distro_comp "!_ISF:~20!" & exit /b 0 )
if /i "!_ISF!"=="--libscript-components" ( set "_PS_PREV=--libscript-components" & exit /b 0 )
if /i "!_ISF:~0,23!"=="--libscript-components=" ( call :append_libscript_comp "!_ISF:~23!" & exit /b 0 )
if /i "!_ISF!"=="--version-policy" ( set "_PS_PREV=--version-policy" & exit /b 0 )
REM wincheck disable=CMD2013
if /i "!_ISF:~0,17!"=="--version-policy=" ( set "LIBSCRIPT_CLI_VERSION_POLICY=!_ISF:~17!" & set "LIBSCRIPT_VERSION_POLICY=!_ISF:~17!" & exit /b 0 )
if /i "!_ISF!"=="--target-distro" ( set "_PS_PREV=--target-distro" & exit /b 0 )
REM wincheck disable=CMD2013
if /i "!_ISF:~0,16!"=="--target-distro=" ( set "LIBSCRIPT_TARGET_DISTRO=!_ISF:~16!" & exit /b 0 )
if /i "!_ISF!"=="--pkg-mgr" ( set "_PS_PREV=--pkg-mgr" & exit /b 0 )
REM wincheck disable=CMD2013
if /i "!_ISF:~0,10!"=="--pkg-mgr=" ( set "LIBSCRIPT_PKG_MGR=!_ISF:~10!" & exit /b 0 )
if /i "!_ISF!"=="--variant" ( set "_PS_PREV=--variant" & exit /b 0 )
if /i "!_ISF:~0,10!"=="--variant=" (
    set "_SV_VAL=!_ISF:~10!"
    if /i not "!_SV_VAL!"=="online" if /i not "!_SV_VAL!"=="offline" (
        set "LIBSCRIPT_CLI_VARIANT=!_SV_VAL!"
        set "LIBSCRIPT_VARIANT=!_SV_VAL!"
    )
    exit /b 0
)
exit /b 0

REM ## apply_prev_flag
REM Applies the value token (%2) belonging to a two-token variant flag (%1).
:apply_prev_flag
set "_APF_K=%~1"
set "_APF_V=%~2"
if /i "!_APF_K!"=="--distro-components" ( call :append_distro_comp "!_APF_V!" & exit /b 0 )
if /i "!_APF_K!"=="--libscript-components" ( call :append_libscript_comp "!_APF_V!" & exit /b 0 )
REM wincheck disable=CMD2013
if /i "!_APF_K!"=="--version-policy" ( set "LIBSCRIPT_CLI_VERSION_POLICY=!_APF_V!" & set "LIBSCRIPT_VERSION_POLICY=!_APF_V!" & exit /b 0 )
REM wincheck disable=CMD2013
if /i "!_APF_K!"=="--target-distro" ( set "LIBSCRIPT_TARGET_DISTRO=!_APF_V!" & exit /b 0 )
REM wincheck disable=CMD2013
if /i "!_APF_K!"=="--pkg-mgr" ( set "LIBSCRIPT_PKG_MGR=!_APF_V!" & exit /b 0 )
if /i "!_APF_K!"=="--variant" (
    if /i not "!_APF_V!"=="online" if /i not "!_APF_V!"=="offline" (
        set "LIBSCRIPT_CLI_VARIANT=!_APF_V!"
        set "LIBSCRIPT_VARIANT=!_APF_V!"
    )
    exit /b 0
)
exit /b 0

REM ## append_distro_comp
REM Appends a CSV value to LIBSCRIPT_DISTRO_COMPONENTS.
:append_distro_comp
if defined LIBSCRIPT_DISTRO_COMPONENTS (
    set "LIBSCRIPT_DISTRO_COMPONENTS=!LIBSCRIPT_DISTRO_COMPONENTS!,%~1"
) else (
    set "LIBSCRIPT_DISTRO_COMPONENTS=%~1"
)
exit /b 0

REM ## append_libscript_comp
REM Appends a CSV value to LIBSCRIPT_LIBSCRIPT_COMPONENTS.
:append_libscript_comp
if defined LIBSCRIPT_LIBSCRIPT_COMPONENTS (
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!LIBSCRIPT_LIBSCRIPT_COMPONENTS!,%~1"
) else (
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%~1"
)
exit /b 0

REM ## check_stack_target
REM Sets _IS_STACK_TARGET=1 when ARG_1 matches workloads/apps/*, openedx, or *.json and --emit-script is absent.
:check_stack_target
set "_IS_STACK_TARGET=0"
if "!_HAS_EMIT_SCRIPT!"=="1" exit /b 0
if "!ARG_COUNT!"=="0" exit /b 0
if not defined ARG_1 exit /b 0
set "_CST=!ARG_1:\=/!"
if "!_CST!"=="" exit /b 0
if /i "!_CST!"=="openedx" ( set "_IS_STACK_TARGET=1" & exit /b 0 )
if /i "!_CST:~0,15!"=="workloads/apps/" ( set "_IS_STACK_TARGET=1" & exit /b 0 )
if /i "!_CST:~-5!"==".json" ( set "_IS_STACK_TARGET=1" & exit /b 0 )
exit /b 0

REM ## show_help
REM Displays usage instructions for the T3 synthesis router.
:show_help
echo Usage: synthesis\cli.cmd ^<synthesize^|build-image^|build-installer^|hydrate-cache^|distro^|repogen^|package-as^> [args...]
exit /b 0

REM ## do_synthesize
REM Dispatches OS/appliance image synthesis to synthesis\distro\synthesize-image.cmd.
:do_synthesize
call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\synthesize-image.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## do_build_installer
REM Dispatches full-stack installer synthesis (--format=msi|pkg|dmg|deb|rpm|apk, defaulting to msi).
:do_build_installer
set "_BI_FMT=msi"
set "_BI_PREV="
for /L %%I in (1,1,!ARG_COUNT!) do (
    REM wincheck disable=CMD2012
    set "_T=!ARG_%%I!"
    if /i "!_BI_PREV!"=="--format" (
        set "_BI_FMT=!_T!"
        set "_BI_PREV="
    ) else if /i "!_T!"=="--format" (
        set "_BI_PREV=--format"
    ) else if /i "!_T:~0,9!"=="--format=" (
        set "_BI_FMT=!_T:~9!"
    )
)
if /i "!_BI_FMT!"=="pkg" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="dmg" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="deb" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_deb.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="rpm" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_rpm.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="apk" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_apk.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="docker" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="dockerfile" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="docker_compose" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker_compose.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="docker-compose" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker_compose.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\build_msi.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## do_hydrate_cache
REM Dispatches offline installer cache hydration to synthesis\common\hydrate_distro_cache.cmd, synthesis\macos, synthesis\linux, or synthesis\msi.
:do_hydrate_cache
set "_HC_DISTRO=0"
set "_HC_MACOS=0"
set "_HC_LINUX=0"
set "_HC_VAR="
if defined LIBSCRIPT_VARIANT set "_HC_VAR=!LIBSCRIPT_VARIANT!"
if defined LIBSCRIPT_CLI_VARIANT set "_HC_VAR=!LIBSCRIPT_CLI_VARIANT!"
if defined _HC_VAR (
    if /i "!_HC_VAR:~0,6!"=="distro" set "_HC_DISTRO=1"
)
set "_HC_PREV="
for /L %%I in (1,1,!ARG_COUNT!) do (
    REM wincheck disable=CMD2012
    set "_HT=!ARG_%%I!"
    if /i "!_HC_PREV!"=="--variant" (
        if /i "!_HT:~0,6!"=="distro" set "_HC_DISTRO=1"
        set "_HC_PREV="
    ) else if /i "!_HC_PREV!"=="--format" (
        call :classify_hc_format "!_HT!"
        set "_HC_PREV="
    ) else (
        if /i "!_HT!"=="--variant" set "_HC_PREV=--variant"
        if /i "!_HT!"=="--format" set "_HC_PREV=--format"
        if /i "!_HT:~0,16!"=="--variant=distro" set "_HC_DISTRO=1"
        if /i "!_HT!"=="--prefer-distro" set "_HC_DISTRO=1"
        if /i "!_HT!"=="--include-oci" set "_HC_DISTRO=1"
        if /i "!_HT!"=="--oci" set "_HC_DISTRO=1"
        if /i "!_HT!"=="--distro-components" set "_HC_DISTRO=1"
        if /i "!_HT:~0,20!"=="--distro-components=" set "_HC_DISTRO=1"
        if /i "!_HT:~0,9!"=="--format=" call :classify_hc_format "!_HT:~9!"
        if /i "!_HT:~-11!"==".macos.json" set "_HC_MACOS=1"
        if /i "!_HT:~-11!"==".linux.json" set "_HC_LINUX=1"
    )
)
if "!_HC_DISTRO!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\common\hydrate_distro_cache.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if "!_HC_MACOS!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\hydrate_offline_cache.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
if "!_HC_LINUX!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\hydrate_offline_cache.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\hydrate_offline_cache.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## classify_hc_format
REM Classifies --format=<fmt> values for hydrate-cache routing.
:classify_hc_format
set "_CHF=%~1"
if /i "!_CHF!"=="docker" set "_HC_DISTRO=1"
if /i "!_CHF!"=="oci" set "_HC_DISTRO=1"
if /i "!_CHF!"=="omnios" set "_HC_DISTRO=1"
if /i "!_CHF!"=="p5p" set "_HC_DISTRO=1"
if /i "!_CHF!"=="ips" set "_HC_DISTRO=1"
if /i "!_CHF!"=="freebsd" set "_HC_DISTRO=1"
if /i "!_CHF!"=="txz" set "_HC_DISTRO=1"
if /i "!_CHF!"=="brew" set "_HC_DISTRO=1"
if /i "!_CHF!"=="winget" set "_HC_DISTRO=1"
if /i "!_CHF!"=="apt" set "_HC_DISTRO=1"
if /i "!_CHF!"=="dnf" set "_HC_DISTRO=1"
if /i "!_CHF!"=="pkg" set "_HC_MACOS=1"
if /i "!_CHF!"=="dmg" set "_HC_MACOS=1"
if /i "!_CHF!"=="macos" set "_HC_MACOS=1"
if /i "!_CHF!"=="deb" set "_HC_LINUX=1"
if /i "!_CHF!"=="rpm" set "_HC_LINUX=1"
if /i "!_CHF!"=="apk" set "_HC_LINUX=1"
if /i "!_CHF!"=="linux" set "_HC_LINUX=1"
exit /b 0

REM ## do_distro
REM Dispatches Linux or DOS distribution rootfs assembly.
:do_distro
if defined ARG_1 (
    if /i "!ARG_1!"=="freedos" ( call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\dos\cli.cmd" !FWD_ARGS_2! & exit /b !errorlevel! )
    if /i "!ARG_1!"=="msdos" ( call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\dos\cli.cmd" !FWD_ARGS_2! & exit /b !errorlevel! )
    if /i "!ARG_1!"=="dos" ( call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\dos\cli.cmd" !FWD_ARGS_2! & exit /b !errorlevel! )
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\linux\cli.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## do_repogen
REM Dispatches package repository index generation to synthesis\repogen\cli.cmd.
:do_repogen
call "!LIBSCRIPT_ROOT_DIR!\synthesis\repogen\cli.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_dockerfile
REM Dispatches Dockerfile export forwarding all remaining positional arguments.
:fmt_dockerfile
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_docker_compose
REM Dispatches Docker Compose export forwarding all remaining positional arguments.
:fmt_docker_compose
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker_compose.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_msi
REM Dispatches Windows MSI installer generation.
:fmt_msi
if "!_HAS_EMIT_SCRIPT!"=="0" if defined ARG_1 (
    set "_MSI_T=!ARG_1:\=/!"
    if /i "!_MSI_T!"=="openedx" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\build_msi.cmd" !FWD_ARGS!
        exit /b !errorlevel!
    )
    if /i "!_MSI_T:~0,15!"=="workloads/apps/" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\build_msi.cmd" !FWD_ARGS!
        exit /b !errorlevel!
    )
    if /i "!_MSI_T:~-14!"=="packaging.json" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\build_msi.cmd" !FWD_ARGS!
        exit /b !errorlevel!
    )
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\msi.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_inno
REM Dispatches Inno Setup installer generation.
:fmt_inno
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\inno.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_nsis
REM Dispatches NSIS installer generation.
:fmt_nsis
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\nsis.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_deb
REM Dispatches Debian .deb package generation.
:fmt_deb
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_deb.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\deb.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_rpm
REM Dispatches RPM package generation.
:fmt_rpm
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_rpm.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\rpm.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_apk
REM Dispatches Alpine .apk package generation.
:fmt_apk
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_apk.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\apk.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_txz
REM Dispatches FreeBSD .txz package generation.
:fmt_txz
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\txz.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_p5p
REM Dispatches OmniOS illumos IPS .p5p package archive generation.
:fmt_p5p
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\ips_p5p.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_pkg
REM Dispatches macOS .pkg installer generation.
:fmt_pkg
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\pkg.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_dmg
REM Dispatches macOS .dmg image generation.
:fmt_dmg
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dmg.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_tui
REM Dispatches TUI installer bundle generation.
:fmt_tui
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\tui.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_raw_img
REM Dispatches raw disk image export.
:fmt_raw_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\raw_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_qcow2
REM Dispatches qcow2/vmdk/vdi disk image export.
:fmt_qcow2
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\qcow2.cmd" !FWD_ARGS! "!PKG_TYPE!"
exit /b !errorlevel!

REM ## fmt_iso
REM Dispatches bootable ISO export.
:fmt_iso
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\iso.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_rootfs_tar
REM Dispatches rootfs tarball export.
:fmt_rootfs_tar
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\rootfs_tar.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_bsd_img
REM Dispatches BSD disk image export.
:fmt_bsd_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\bsd_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_linux_distro
REM Dispatches Linux distro synthesis.
:fmt_linux_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\linux_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_linux_kernel
REM Dispatches standalone Linux kernel direct-boot synthesis.
:fmt_linux_kernel
REM wincheck disable=CMD2013
set "LIBSCRIPT_LINUX_DEFAULT_FORMAT=direct-kernel"
REM wincheck disable=CMD2013
set "LIBSCRIPT_LINUX_DEFAULT_PROFILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\linux\linux-kernel-gcc-tiny.json"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\linux_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_illumos_distro
REM Dispatches illumos distro synthesis.
:fmt_illumos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\illumos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_freebsd_distro
REM Dispatches FreeBSD distro synthesis.
:fmt_freebsd_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\freebsd_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_reactos_distro
REM Dispatches ReactOS distro synthesis.
:fmt_reactos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\reactos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_dos_distro
REM Dispatches FreeDOS and DOS distro synthesis.
:fmt_dos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_msdos_distro
REM Dispatches MIT MS-DOS distro synthesis.
:fmt_msdos_distro
REM wincheck disable=CMD2013
set "LIBSCRIPT_DOS_DEFAULT_PROFILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\dos\msdos-4.0-djgpp-i586.json"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_dos_floppy
REM Dispatches FAT12 floppy image export.
:fmt_dos_floppy
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dos_floppy.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_rtos_distro
REM Dispatches Zephyr and FreeRTOS firmware synthesis.
:fmt_rtos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\rtos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_unikernel
REM Dispatches unikernel image synthesis.
:fmt_unikernel
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\unikernel_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_container_base
REM Dispatches OCI/Docker container image export.
:fmt_container_base
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\container_base.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_qemu_img
REM Dispatches QEMU qcow2 image export.
:fmt_qemu_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\qemu_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_vmware_img
REM Dispatches VMware VMDK image export.
:fmt_vmware_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\vmware_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_hyperv_img
REM Dispatches Hyper-V VHD/VHDX image export.
:fmt_hyperv_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\hyperv_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_proxmox_img
REM Dispatches Proxmox template image export.
:fmt_proxmox_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\proxmox_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_virtualbox_img
REM Dispatches VirtualBox VDI/OVA image export.
:fmt_virtualbox_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\virtualbox_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_xen_img
REM Dispatches Xen image export.
:fmt_xen_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\xen_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_microvm_img
REM Dispatches microVM disk image export.
:fmt_microvm_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\microvm_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_aws_ami
REM Dispatches AWS AMI export.
:fmt_aws_ami
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\aws_ami.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_azure_vhd
REM Dispatches Azure VHD export.
:fmt_azure_vhd
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\azure_vhd.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_gcp_image
REM Dispatches GCP compute image export.
:fmt_gcp_image
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\gcp_image.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_cloud_img
REM Dispatches generic cloud-init image export.
:fmt_cloud_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\cloud_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_vagrantfile
REM Dispatches Vagrant box/Vagrantfile export.
:fmt_vagrantfile
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\vagrantfile.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_disk_builder
REM Dispatches raw partitioned disk builder.
:fmt_disk_builder
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\disk_builder.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_zfs_stream
REM Dispatches ZFS replication stream export.
:fmt_zfs_stream
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\zfs_stream.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_direct_kernel
REM Dispatches direct-kernel boot bundle export.
:fmt_direct_kernel
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\direct_kernel.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_uki
REM Dispatches Secure Boot Unified Kernel Image (.efi) export.
:fmt_uki
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\uki.cmd" !FWD_ARGS!
exit /b !errorlevel!

REM ## fmt_firmware
REM Dispatches RTOS/MCU firmware binary export.
:fmt_firmware
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\firmware_bin.cmd" "--format=!PKG_TYPE!" !FWD_ARGS!
exit /b !errorlevel!
