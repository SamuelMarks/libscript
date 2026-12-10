@echo off
:: # cli.cmd
:: ## Overview
:: Tier 3 (T3) unified synthesis CLI router on Windows dispatching OS image assembly, native installer packaging,
:: offline cache hydration, distro synthesis, repo generation, and `package-as` format drivers.
:: ## Usage
:: call synthesis\cli.cmd <synthesize|build-image|build-installer|hydrate-cache|distro|repogen|package-as> [args...]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "SUBCMD="
if defined CMD set "SUBCMD=!CMD!"
if "!SUBCMD!"=="" set "SUBCMD=%~1"
if "!SUBCMD!"=="" goto :show_help
if /i "!SUBCMD!"=="--help" goto :show_help
if /i "!SUBCMD!"=="-h" goto :show_help
if /i "%~1"=="!SUBCMD!" shift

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
        set "PKG_TYPE=%~1"
        shift
    ) else (
        set "PKG_TYPE=!SUBCMD!"
    )
)

set "ARG_COUNT=0"
set "FWD_ARGS="
set "FWD_ARGS_2="
goto :collect_args_loop

:: ## collect_args_loop
:: Accumulates all remaining CLI arguments beyond %9 without splitting on '=' or ','.
:collect_args_loop
if "%~1"=="" if "%1"=="" goto :prescan_flags
set /a ARG_COUNT+=1
set "ARG_!ARG_COUNT!=%~1"
if defined FWD_ARGS (
    set "FWD_ARGS=!FWD_ARGS! "%~1""
) else (
    set "FWD_ARGS="%~1""
)
REM wincheck disable=CMD2003
if !ARG_COUNT! GTR 1 (
    if defined FWD_ARGS_2 (
        set "FWD_ARGS_2=!FWD_ARGS_2! "%~1""
    ) else (
        set "FWD_ARGS_2="%~1""
    )
)
shift
goto :collect_args_loop

:: ## prescan_flags
:: Pre-scans collected CLI arguments for global variant policy flags.
:prescan_flags
set "_HAS_EMIT_SCRIPT=0"
set "_PS_PREV="
for /L %%I in (1,1,!ARG_COUNT!) do (
    set "_SA=!ARG_%%I!"
    if not "!_PS_PREV!"=="" (
        call :apply_prev_flag "!_PS_PREV!" "!_SA!"
        set "_PS_PREV="
    ) else (
        call :inspect_single_flag "!_SA!"
    )
)

if /i "!SUBCMD!"=="synthesize" goto :do_synthesize
if /i "!SUBCMD!"=="synthesize-image" goto :do_synthesize
if /i "!SUBCMD!"=="build-image" goto :do_synthesize
if /i "!SUBCMD!"=="build-installer" goto :do_build_installer
if /i "!SUBCMD!"=="hydrate-cache" goto :do_hydrate_cache
if /i "!SUBCMD!"=="distro" goto :do_distro
if /i "!SUBCMD!"=="repogen" goto :do_repogen

set "pkg_type=!PKG_TYPE!"

if /i "!PKG_TYPE!"=="docker" goto :fmt_dockerfile
if /i "!PKG_TYPE!"=="dockerfile" goto :fmt_dockerfile
if /i "!PKG_TYPE!"=="docker_compose" goto :fmt_docker_compose
if /i "!PKG_TYPE!"=="docker-compose" goto :fmt_docker_compose
if /i "!PKG_TYPE!"=="msi" goto :fmt_msi
if /i "!PKG_TYPE!"=="innosetup" goto :fmt_inno
if /i "!PKG_TYPE!"=="inno" goto :fmt_inno
if /i "!PKG_TYPE!"=="nsis" goto :fmt_nsis
if /i "!PKG_TYPE!"=="deb" goto :fmt_deb
if /i "!PKG_TYPE!"=="rpm" goto :fmt_rpm
if /i "!PKG_TYPE!"=="apk" goto :fmt_apk
if /i "!PKG_TYPE!"=="txz" goto :fmt_txz
if /i "!PKG_TYPE!"=="p5p" goto :fmt_p5p
if /i "!PKG_TYPE!"=="ips" goto :fmt_p5p
if /i "!PKG_TYPE!"=="pkg" goto :fmt_pkg
if /i "!PKG_TYPE!"=="dmg" goto :fmt_dmg
if /i "!PKG_TYPE!"=="tui" goto :fmt_tui
if /i "!PKG_TYPE!"=="raw-img" goto :fmt_raw_img
if /i "!PKG_TYPE!"=="raw_img" goto :fmt_raw_img
if /i "!PKG_TYPE!"=="img" goto :fmt_raw_img
if /i "!PKG_TYPE!"=="qcow2" goto :fmt_qcow2
if /i "!PKG_TYPE!"=="vmdk" goto :fmt_qcow2
if /i "!PKG_TYPE!"=="vdi" goto :fmt_qcow2
if /i "!PKG_TYPE!"=="iso" goto :fmt_iso
if /i "!PKG_TYPE!"=="rootfs-tar" goto :fmt_rootfs_tar
if /i "!PKG_TYPE!"=="rootfs_tar" goto :fmt_rootfs_tar
if /i "!PKG_TYPE!"=="bsd-img" goto :fmt_bsd_img
if /i "!PKG_TYPE!"=="bsd_img" goto :fmt_bsd_img
if /i "!PKG_TYPE!"=="linux-distro" goto :fmt_linux_distro
if /i "!PKG_TYPE!"=="linux_distro" goto :fmt_linux_distro
if /i "!PKG_TYPE!"=="linux-kernel" goto :fmt_linux_kernel
if /i "!PKG_TYPE!"=="linux_kernel" goto :fmt_linux_kernel
if /i "!PKG_TYPE!"=="illumos-distro" goto :fmt_illumos_distro
if /i "!PKG_TYPE!"=="illumos_distro" goto :fmt_illumos_distro
if /i "!PKG_TYPE!"=="freebsd-distro" goto :fmt_freebsd_distro
if /i "!PKG_TYPE!"=="freebsd_distro" goto :fmt_freebsd_distro
if /i "!PKG_TYPE!"=="reactos-distro" goto :fmt_reactos_distro
if /i "!PKG_TYPE!"=="reactos_distro" goto :fmt_reactos_distro
if /i "!PKG_TYPE!"=="dos-distro" goto :fmt_dos_distro
if /i "!PKG_TYPE!"=="dos_distro" goto :fmt_dos_distro
if /i "!PKG_TYPE!"=="freedos-distro" goto :fmt_dos_distro
if /i "!PKG_TYPE!"=="freedos_distro" goto :fmt_dos_distro
if /i "!PKG_TYPE!"=="msdos-distro" goto :fmt_msdos_distro
if /i "!PKG_TYPE!"=="msdos_distro" goto :fmt_msdos_distro
if /i "!PKG_TYPE!"=="floppy-img" goto :fmt_dos_floppy
if /i "!PKG_TYPE!"=="floppy_img" goto :fmt_dos_floppy
if /i "!PKG_TYPE!"=="dos-floppy" goto :fmt_dos_floppy
if /i "!PKG_TYPE!"=="rtos-distro" goto :fmt_rtos_distro
if /i "!PKG_TYPE!"=="rtos_distro" goto :fmt_rtos_distro
if /i "!PKG_TYPE!"=="zephyr-distro" goto :fmt_rtos_distro
if /i "!PKG_TYPE!"=="zephyr_distro" goto :fmt_rtos_distro
if /i "!PKG_TYPE!"=="freertos-distro" goto :fmt_rtos_distro
if /i "!PKG_TYPE!"=="freertos_distro" goto :fmt_rtos_distro
if /i "!PKG_TYPE!"=="unikernel" goto :fmt_unikernel
if /i "!PKG_TYPE!"=="unikernel-img" goto :fmt_unikernel
if /i "!PKG_TYPE!"=="unikernel_img" goto :fmt_unikernel
if /i "!PKG_TYPE!"=="unikernel-distro" goto :fmt_unikernel
if /i "!PKG_TYPE!"=="unikernel_distro" goto :fmt_unikernel
if /i "!PKG_TYPE!"=="docker-image" goto :fmt_container_base
if /i "!PKG_TYPE!"=="docker_image" goto :fmt_container_base
if /i "!PKG_TYPE!"=="oci-image" goto :fmt_container_base
if /i "!PKG_TYPE!"=="oci_image" goto :fmt_container_base
if /i "!PKG_TYPE!"=="qemu-qcow2" goto :fmt_qemu_img
if /i "!PKG_TYPE!"=="vmware-vmdk" goto :fmt_vmware_img
if /i "!PKG_TYPE!"=="hyperv-vhd" goto :fmt_hyperv_img
if /i "!PKG_TYPE!"=="hyperv-vhdx" goto :fmt_hyperv_img
if /i "!PKG_TYPE!"=="proxmox-template" goto :fmt_proxmox_img
if /i "!PKG_TYPE!"=="virtualbox-vdi" goto :fmt_virtualbox_img
if /i "!PKG_TYPE!"=="virtualbox-ova" goto :fmt_virtualbox_img
if /i "!PKG_TYPE!"=="ova" goto :fmt_virtualbox_img
if /i "!PKG_TYPE!"=="xen-img" goto :fmt_xen_img
if /i "!PKG_TYPE!"=="microvm-disk" goto :fmt_microvm_img
if /i "!PKG_TYPE!"=="aws-ami" goto :fmt_aws_ami
if /i "!PKG_TYPE!"=="azure-vhd" goto :fmt_azure_vhd
if /i "!PKG_TYPE!"=="gcp-image" goto :fmt_gcp_image
if /i "!PKG_TYPE!"=="cloud-img" goto :fmt_cloud_img
if /i "!PKG_TYPE!"=="vagrant-box" goto :fmt_vagrantfile
if /i "!PKG_TYPE!"=="vagrant_box" goto :fmt_vagrantfile
if /i "!PKG_TYPE!"=="vagrant" goto :fmt_vagrantfile
if /i "!PKG_TYPE!"=="vagrantfile" goto :fmt_vagrantfile
if /i "!PKG_TYPE!"=="disk-builder" goto :fmt_disk_builder
if /i "!PKG_TYPE!"=="disk_builder" goto :fmt_disk_builder
if /i "!PKG_TYPE!"=="zfs-stream" goto :fmt_zfs_stream
if /i "!PKG_TYPE!"=="zfs_stream" goto :fmt_zfs_stream
if /i "!PKG_TYPE!"=="direct-kernel" goto :fmt_direct_kernel
if /i "!PKG_TYPE!"=="direct_kernel" goto :fmt_direct_kernel
if /i "!PKG_TYPE!"=="uki" goto :fmt_uki
if /i "!PKG_TYPE!"=="firmware-elf" goto :fmt_firmware
if /i "!PKG_TYPE!"=="firmware-bin" goto :fmt_firmware
if /i "!PKG_TYPE!"=="firmware_bin" goto :fmt_firmware
if /i "!PKG_TYPE!"=="firmware-hex" goto :fmt_firmware
if /i "!PKG_TYPE!"=="firmware-uf2" goto :fmt_firmware
if /i "!PKG_TYPE!"=="mcuboot-signed" goto :fmt_firmware
if /i "!PKG_TYPE!"=="renode-resc" goto :fmt_firmware

echo Error: Unsupported synthesis package format '!PKG_TYPE!'. >&2
exit /b 1

:: ## inspect_single_flag
:: Inspects one pre-scanned CLI token for global variant policy flags.
:inspect_single_flag
set "_ISF=%~1"
if "!_ISF!"=="" exit /b 0
if /i "!_ISF!"=="--emit-script" ( set "_HAS_EMIT_SCRIPT=1" & exit /b 0 )
if /i "!_ISF!"=="--prefer-distro" ( set "LIBSCRIPT_CLI_VARIANT=distro" & set "LIBSCRIPT_VARIANT=distro" & exit /b 0 )
if /i "!_ISF!"=="--choose-official" ( set "LIBSCRIPT_CLI_VARIANT=distro" & set "LIBSCRIPT_VARIANT=distro" & exit /b 0 )
if /i "!_ISF!"=="--prefer-libscript" ( set "LIBSCRIPT_CLI_VARIANT=libscript" & set "LIBSCRIPT_VARIANT=libscript" & exit /b 0 )
if /i "!_ISF!"=="--strict-variant" ( set "LIBSCRIPT_STRICT_VARIANT=1" & set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error" & set "LIBSCRIPT_VARIANT_FALLBACK=error" & exit /b 0 )
if /i "!_ISF!"=="--no-variant-fallback" ( set "LIBSCRIPT_STRICT_VARIANT=1" & set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error" & set "LIBSCRIPT_VARIANT_FALLBACK=error" & exit /b 0 )
if /i "!_ISF!"=="--distro-components" ( set "_PS_PREV=--distro-components" & exit /b 0 )
if /i "!_ISF:~0,20!"=="--distro-components=" ( call :append_distro_comp "!_ISF:~20!" & exit /b 0 )
if /i "!_ISF!"=="--libscript-components" ( set "_PS_PREV=--libscript-components" & exit /b 0 )
if /i "!_ISF:~0,23!"=="--libscript-components=" ( call :append_libscript_comp "!_ISF:~23!" & exit /b 0 )
if /i "!_ISF!"=="--version-policy" ( set "_PS_PREV=--version-policy" & exit /b 0 )
if /i "!_ISF:~0,17!"=="--version-policy=" ( set "LIBSCRIPT_CLI_VERSION_POLICY=!_ISF:~17!" & set "LIBSCRIPT_VERSION_POLICY=!_ISF:~17!" & exit /b 0 )
if /i "!_ISF!"=="--target-distro" ( set "_PS_PREV=--target-distro" & exit /b 0 )
if /i "!_ISF:~0,16!"=="--target-distro=" ( set "LIBSCRIPT_TARGET_DISTRO=!_ISF:~16!" & exit /b 0 )
if /i "!_ISF!"=="--pkg-mgr" ( set "_PS_PREV=--pkg-mgr" & exit /b 0 )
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

:: ## apply_prev_flag
:: Applies the value token (%2) belonging to a two-token variant flag (%1).
:apply_prev_flag
set "_APF_K=%~1"
set "_APF_V=%~2"
if /i "!_APF_K!"=="--distro-components" ( call :append_distro_comp "!_APF_V!" & exit /b 0 )
if /i "!_APF_K!"=="--libscript-components" ( call :append_libscript_comp "!_APF_V!" & exit /b 0 )
if /i "!_APF_K!"=="--version-policy" ( set "LIBSCRIPT_CLI_VERSION_POLICY=!_APF_V!" & set "LIBSCRIPT_VERSION_POLICY=!_APF_V!" & exit /b 0 )
if /i "!_APF_K!"=="--target-distro" ( set "LIBSCRIPT_TARGET_DISTRO=!_APF_V!" & exit /b 0 )
if /i "!_APF_K!"=="--pkg-mgr" ( set "LIBSCRIPT_PKG_MGR=!_APF_V!" & exit /b 0 )
if /i "!_APF_K!"=="--variant" (
    if /i not "!_APF_V!"=="online" if /i not "!_APF_V!"=="offline" (
        set "LIBSCRIPT_CLI_VARIANT=!_APF_V!"
        set "LIBSCRIPT_VARIANT=!_APF_V!"
    )
    exit /b 0
)
exit /b 0

:: ## append_distro_comp
:: Appends a CSV value to LIBSCRIPT_DISTRO_COMPONENTS.
:append_distro_comp
if defined LIBSCRIPT_DISTRO_COMPONENTS (
    set "LIBSCRIPT_DISTRO_COMPONENTS=!LIBSCRIPT_DISTRO_COMPONENTS!,%~1"
) else (
    set "LIBSCRIPT_DISTRO_COMPONENTS=%~1"
)
exit /b 0

:: ## append_libscript_comp
:: Appends a CSV value to LIBSCRIPT_LIBSCRIPT_COMPONENTS.
:append_libscript_comp
if defined LIBSCRIPT_LIBSCRIPT_COMPONENTS (
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!LIBSCRIPT_LIBSCRIPT_COMPONENTS!,%~1"
) else (
    set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%~1"
)
exit /b 0

:: ## check_stack_target
:: Sets _IS_STACK_TARGET=1 when ARG_1 matches workloads/apps/*, openedx, or *.json and --emit-script is absent.
:check_stack_target
set "_IS_STACK_TARGET=0"
if "!_HAS_EMIT_SCRIPT!"=="1" exit /b 0
if "!ARG_COUNT!"=="0" exit /b 0
set "_CST=!ARG_1:\=/!"
if "!_CST!"=="" exit /b 0
if /i "!_CST!"=="openedx" ( set "_IS_STACK_TARGET=1" & exit /b 0 )
if /i "!_CST:~0,15!"=="workloads/apps/" ( set "_IS_STACK_TARGET=1" & exit /b 0 )
if /i "!_CST:~-5!"==".json" ( set "_IS_STACK_TARGET=1" & exit /b 0 )
exit /b 0

:: ## show_help
:: Displays usage instructions for the T3 synthesis router.
:show_help
echo Usage: synthesis\cli.cmd ^<synthesize^|build-image^|build-installer^|hydrate-cache^|distro^|repogen^|package-as^> [args...]
exit /b 0

:: ## do_synthesize
:: Dispatches OS/appliance image synthesis to synthesis\distro\synthesize-image.cmd.
:do_synthesize
call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\synthesize-image.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## do_build_installer
:: Dispatches full-stack installer synthesis (--format=msi|pkg|dmg|deb|rpm|apk, defaulting to msi).
:do_build_installer
set "_BI_FMT=msi"
set "_BI_PREV="
for /L %%I in (1,1,!ARG_COUNT!) do (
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

:: ## do_hydrate_cache
:: Dispatches offline installer cache hydration to synthesis\common\hydrate_distro_cache.cmd, synthesis\macos, synthesis\linux, or synthesis\msi.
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

:: ## classify_hc_format
:: Classifies --format=<fmt> values for hydrate-cache routing.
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

:: ## do_distro
:: Dispatches Linux or DOS distribution rootfs assembly.
:do_distro
if defined ARG_1 (
    if /i "!ARG_1!"=="freedos" ( call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\dos\cli.cmd" !FWD_ARGS_2! & exit /b !errorlevel! )
    if /i "!ARG_1!"=="msdos" ( call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\dos\cli.cmd" !FWD_ARGS_2! & exit /b !errorlevel! )
    if /i "!ARG_1!"=="dos" ( call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\dos\cli.cmd" !FWD_ARGS_2! & exit /b !errorlevel! )
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\linux\cli.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## do_repogen
:: Dispatches package repository index generation to synthesis\repogen\cli.cmd.
:do_repogen
call "!LIBSCRIPT_ROOT_DIR!\synthesis\repogen\cli.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_dockerfile
:: Dispatches Dockerfile export forwarding all remaining positional arguments.
:fmt_dockerfile
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_docker_compose
:: Dispatches Docker Compose export forwarding all remaining positional arguments.
:fmt_docker_compose
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker_compose.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_msi
:: Dispatches Windows MSI installer generation.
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

:: ## fmt_inno
:: Dispatches Inno Setup installer generation.
:fmt_inno
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\inno.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_nsis
:: Dispatches NSIS installer generation.
:fmt_nsis
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\nsis.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_deb
:: Dispatches Debian .deb package generation.
:fmt_deb
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_deb.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\deb.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_rpm
:: Dispatches RPM package generation.
:fmt_rpm
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_rpm.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\rpm.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_apk
:: Dispatches Alpine .apk package generation.
:fmt_apk
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_apk.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\apk.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_txz
:: Dispatches FreeBSD .txz package generation.
:fmt_txz
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\txz.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_p5p
:: Dispatches OmniOS illumos IPS .p5p package archive generation.
:fmt_p5p
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\ips_p5p.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_pkg
:: Dispatches macOS .pkg installer generation.
:fmt_pkg
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\pkg.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_dmg
:: Dispatches macOS .dmg image generation.
:fmt_dmg
call :check_stack_target
if "!_IS_STACK_TARGET!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" !FWD_ARGS!
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dmg.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_tui
:: Dispatches TUI installer bundle generation.
:fmt_tui
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\tui.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_raw_img
:: Dispatches raw disk image export.
:fmt_raw_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\raw_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_qcow2
:: Dispatches qcow2/vmdk/vdi disk image export.
:fmt_qcow2
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\qcow2.cmd" !FWD_ARGS! "!PKG_TYPE!"
exit /b !errorlevel!

:: ## fmt_iso
:: Dispatches bootable ISO export.
:fmt_iso
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\iso.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_rootfs_tar
:: Dispatches rootfs tarball export.
:fmt_rootfs_tar
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\rootfs_tar.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_bsd_img
:: Dispatches BSD disk image export.
:fmt_bsd_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\bsd_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_linux_distro
:: Dispatches Linux distro synthesis.
:fmt_linux_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\linux_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_linux_kernel
:: Dispatches standalone Linux kernel direct-boot synthesis.
:fmt_linux_kernel
set "LIBSCRIPT_LINUX_DEFAULT_FORMAT=direct-kernel"
set "LIBSCRIPT_LINUX_DEFAULT_PROFILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\linux\linux-kernel-gcc-tiny.json"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\linux_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_illumos_distro
:: Dispatches illumos distro synthesis.
:fmt_illumos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\illumos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_freebsd_distro
:: Dispatches FreeBSD distro synthesis.
:fmt_freebsd_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\freebsd_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_reactos_distro
:: Dispatches ReactOS distro synthesis.
:fmt_reactos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\reactos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_dos_distro
:: Dispatches FreeDOS and DOS distro synthesis.
:fmt_dos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_msdos_distro
:: Dispatches MIT MS-DOS distro synthesis.
:fmt_msdos_distro
set "LIBSCRIPT_DOS_DEFAULT_PROFILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\dos\msdos-4.0-djgpp-i586.json"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_dos_floppy
:: Dispatches FAT12 floppy image export.
:fmt_dos_floppy
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dos_floppy.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_rtos_distro
:: Dispatches Zephyr and FreeRTOS firmware synthesis.
:fmt_rtos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\rtos_distro.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_unikernel
:: Dispatches unikernel image synthesis.
:fmt_unikernel
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\unikernel_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_container_base
:: Dispatches OCI/Docker container image export.
:fmt_container_base
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\container_base.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_qemu_img
:: Dispatches QEMU qcow2 image export.
:fmt_qemu_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\qemu_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_vmware_img
:: Dispatches VMware VMDK image export.
:fmt_vmware_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\vmware_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_hyperv_img
:: Dispatches Hyper-V VHD/VHDX image export.
:fmt_hyperv_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\hyperv_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_proxmox_img
:: Dispatches Proxmox template image export.
:fmt_proxmox_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\proxmox_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_virtualbox_img
:: Dispatches VirtualBox VDI/OVA image export.
:fmt_virtualbox_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\virtualbox_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_xen_img
:: Dispatches Xen image export.
:fmt_xen_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\xen_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_microvm_img
:: Dispatches microVM disk image export.
:fmt_microvm_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\microvm_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_aws_ami
:: Dispatches AWS AMI export.
:fmt_aws_ami
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\aws_ami.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_azure_vhd
:: Dispatches Azure VHD export.
:fmt_azure_vhd
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\azure_vhd.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_gcp_image
:: Dispatches GCP compute image export.
:fmt_gcp_image
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\gcp_image.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_cloud_img
:: Dispatches generic cloud-init image export.
:fmt_cloud_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\cloud_img.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_vagrantfile
:: Dispatches Vagrant box/Vagrantfile export.
:fmt_vagrantfile
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\vagrantfile.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_disk_builder
:: Dispatches raw partitioned disk builder.
:fmt_disk_builder
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\disk_builder.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_zfs_stream
:: Dispatches ZFS replication stream export.
:fmt_zfs_stream
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\zfs_stream.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_direct_kernel
:: Dispatches direct-kernel boot bundle export.
:fmt_direct_kernel
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\direct_kernel.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_uki
:: Dispatches Secure Boot Unified Kernel Image (.efi) export.
:fmt_uki
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\uki.cmd" !FWD_ARGS!
exit /b !errorlevel!

:: ## fmt_firmware
:: Dispatches RTOS/MCU firmware binary export.
:fmt_firmware
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\firmware_bin.cmd" "--format=!PKG_TYPE!" !FWD_ARGS!
exit /b !errorlevel!
