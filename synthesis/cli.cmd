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

set "SUBCMD=%~1"
if "!SUBCMD!"=="" goto :show_help
if /i "!SUBCMD!"=="--help" goto :show_help
if /i "!SUBCMD!"=="-h" goto :show_help

if /i "!SUBCMD!"=="synthesize" goto :do_synthesize
if /i "!SUBCMD!"=="synthesize-image" goto :do_synthesize
if /i "!SUBCMD!"=="build-image" goto :do_synthesize
if /i "!SUBCMD!"=="build-installer" goto :do_build_installer
if /i "!SUBCMD!"=="hydrate-cache" goto :do_hydrate_cache
if /i "!SUBCMD!"=="distro" goto :do_distro
if /i "!SUBCMD!"=="repogen" goto :do_repogen

set "PKG_TYPE=!SUBCMD!"
if /i not "!SUBCMD!"=="package-as" goto :pkg_type_resolved
shift
set "PKG_TYPE=%~1"
goto :pkg_type_resolved

:: ## pkg_type_resolved
:: Shifts past the resolved package format token and dispatches to the format handler.
:pkg_type_resolved
shift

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
if /i "!PKG_TYPE!"=="oci-image" goto :fmt_container_base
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

:: ## show_help
:: Displays usage instructions for the T3 synthesis router.
:show_help
echo Usage: synthesis\cli.cmd ^<synthesize^|build-image^|build-installer^|hydrate-cache^|distro^|repogen^|package-as^> [args...]
exit /b 0

:: ## do_synthesize
:: Dispatches OS/appliance image synthesis to synthesis\distro\synthesize-image.cmd.
:do_synthesize
call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\synthesize-image.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## do_build_installer
:: Dispatches full-stack installer synthesis (--format=msi|pkg|dmg|deb|rpm|apk, defaulting to msi).
:do_build_installer
set "_BI_FMT=msi"
for %%A in (%2 %3 %4 %5 %6 %7 %8 %9) do (
    set "_T=%%~A"
    if /i "!_T:~0,9!"=="--format=" set "_BI_FMT=!_T:~9!"
)
if /i "!_BI_FMT!"=="pkg" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="dmg" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="deb" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_deb.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="rpm" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_rpm.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="apk" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_apk.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="docker" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="dockerfile" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="docker_compose" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker_compose.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
if /i "!_BI_FMT!"=="docker-compose" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker_compose.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\build_msi.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## do_hydrate_cache
:: Dispatches offline installer cache hydration to synthesis\common\hydrate_distro_cache.cmd, synthesis\macos, synthesis\linux, or synthesis\msi.
:do_hydrate_cache
set "_HC_DISTRO=0"
if /i "%LIBSCRIPT_CLI_VARIANT:~0,6%"=="distro" set "_HC_DISTRO=1"
if /i "%LIBSCRIPT_VARIANT:~0,6%"=="distro" set "_HC_DISTRO=1"
for %%A in (%2 %3 %4 %5 %6 %7 %8 %9) do (
    set "_HT=%%~A"
    if /i "!_HT:~0,16!"=="--variant=distro" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--prefer-distro" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--include-oci" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--oci" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--format=docker" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--format=oci" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--format=omnios" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--format=p5p" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--format=freebsd" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--format=txz" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--format=brew" set "_HC_DISTRO=1"
    if /i "!_HT!"=="--format=winget" set "_HC_DISTRO=1"
)
if "!_HC_DISTRO!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\common\hydrate_distro_cache.cmd" %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
for %%A in (%2 %3 %4 %5 %6 %7 %8 %9) do (
    set "_HT=%%~A"
    if /i "!_HT:~-11!"==".macos.json" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\hydrate_offline_cache.cmd" %2 %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
    if /i "!_HT:~-11!"==".linux.json" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\hydrate_offline_cache.cmd" %2 %3 %4 %5 %6 %7 %8 %9
        exit /b !errorlevel!
    )
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\hydrate_offline_cache.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## do_distro
:: Dispatches Linux or DOS distribution rootfs assembly.
:do_distro
if /i "%~2"=="freedos" ( call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\dos\cli.cmd" %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel! )
if /i "%~2"=="msdos" ( call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\dos\cli.cmd" %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel! )
if /i "%~2"=="dos" ( call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\dos\cli.cmd" %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel! )
call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\linux\cli.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## do_repogen
:: Dispatches package repository index generation to synthesis\repogen\cli.cmd.
:do_repogen
call "!LIBSCRIPT_ROOT_DIR!\synthesis\repogen\cli.cmd" %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_dockerfile
:: Dispatches Dockerfile export forwarding all remaining positional arguments.
:fmt_dockerfile
set "_DOCKER_FWD="
goto :collect_dockerfile_args

:: ## collect_dockerfile_args
:: Accumulates shifted CLI arguments beyond %9 for docker.cmd.
:collect_dockerfile_args
if "%~1"=="" goto :exec_dockerfile_fmt
set "_DOCKER_FWD=!_DOCKER_FWD! "%~1""
shift
goto :collect_dockerfile_args

:: ## exec_dockerfile_fmt
:: Executes synthesis\formats\docker.cmd with all accumulated arguments.
:exec_dockerfile_fmt
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker.cmd" !_DOCKER_FWD!
exit /b !errorlevel!

:: ## fmt_docker_compose
:: Dispatches Docker Compose export forwarding all remaining positional arguments.
:fmt_docker_compose
set "_COMPOSE_FWD="
goto :collect_compose_args

:: ## collect_compose_args
:: Accumulates shifted CLI arguments beyond %9 for docker_compose.cmd.
:collect_compose_args
if "%~1"=="" goto :exec_compose_fmt
set "_COMPOSE_FWD=!_COMPOSE_FWD! "%~1""
shift
goto :collect_compose_args

:: ## exec_compose_fmt
:: Executes synthesis\formats\docker_compose.cmd with all accumulated arguments.
:exec_compose_fmt
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\docker_compose.cmd" !_COMPOSE_FWD!
exit /b !errorlevel!

:: ## fmt_msi
:: Dispatches Windows MSI installer generation.
:fmt_msi
if /i "%~1"=="openedx" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\build_msi.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\msi.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_inno
:: Dispatches Inno Setup installer generation.
:fmt_inno
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\inno.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_nsis
:: Dispatches NSIS installer generation.
:fmt_nsis
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\nsis.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_deb
:: Dispatches Debian .deb package generation.
:fmt_deb
if /i "%~1"=="openedx" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_deb.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\deb.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_rpm
:: Dispatches RPM package generation.
:fmt_rpm
if /i "%~1"=="openedx" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_rpm.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\rpm.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_apk
:: Dispatches Alpine .apk package generation.
:fmt_apk
if /i "%~1"=="openedx" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_apk.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\apk.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_txz
:: Dispatches FreeBSD .txz package generation.
:fmt_txz
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\txz.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_p5p
:: Dispatches OmniOS illumos IPS .p5p package archive generation.
:fmt_p5p
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\ips_p5p.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_pkg
:: Dispatches macOS .pkg installer generation.
:fmt_pkg
if /i "%~1"=="openedx" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\pkg.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_dmg
:: Dispatches macOS .dmg image generation.
:fmt_dmg
if /i "%~1"=="openedx" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dmg.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_tui
:: Dispatches TUI installer bundle generation.
:fmt_tui
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\tui.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_raw_img
:: Dispatches raw disk image export.
:fmt_raw_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\raw_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_qcow2
:: Dispatches qcow2/vmdk/vdi disk image export.
:fmt_qcow2
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\qcow2.cmd" %1 %2 %3 %4 %5 %6 %7 %8 "!PKG_TYPE!"
exit /b !errorlevel!

:: ## fmt_iso
:: Dispatches bootable ISO export.
:fmt_iso
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\iso.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_rootfs_tar
:: Dispatches rootfs tarball export.
:fmt_rootfs_tar
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\rootfs_tar.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_bsd_img
:: Dispatches BSD disk image export.
:fmt_bsd_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\bsd_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_linux_distro
:: Dispatches Linux distro synthesis.
:fmt_linux_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\linux_distro.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_linux_kernel
:: Dispatches standalone Linux kernel direct-boot synthesis.
:fmt_linux_kernel
set "LIBSCRIPT_LINUX_DEFAULT_FORMAT=direct-kernel"
set "LIBSCRIPT_LINUX_DEFAULT_PROFILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\linux\linux-kernel-gcc-tiny.json"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\linux_distro.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_illumos_distro
:: Dispatches illumos distro synthesis.
:fmt_illumos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\illumos_distro.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_freebsd_distro
:: Dispatches FreeBSD distro synthesis.
:fmt_freebsd_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\freebsd_distro.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_reactos_distro
:: Dispatches ReactOS distro synthesis.
:fmt_reactos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\reactos_distro.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_dos_distro
:: Dispatches FreeDOS and DOS distro synthesis.
:fmt_dos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dos_distro.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_msdos_distro
:: Dispatches MIT MS-DOS distro synthesis.
:fmt_msdos_distro
set "LIBSCRIPT_DOS_DEFAULT_PROFILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\dos\msdos-4.0-djgpp-i586.json"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dos_distro.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_dos_floppy
:: Dispatches FAT12 floppy image export.
:fmt_dos_floppy
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\dos_floppy.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_rtos_distro
:: Dispatches Zephyr and FreeRTOS firmware synthesis.
:fmt_rtos_distro
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\rtos_distro.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_unikernel
:: Dispatches unikernel image synthesis.
:fmt_unikernel
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\unikernel_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_container_base
:: Dispatches OCI/Docker container image export.
:fmt_container_base
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\container_base.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_qemu_img
:: Dispatches QEMU qcow2 image export.
:fmt_qemu_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\qemu_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_vmware_img
:: Dispatches VMware VMDK image export.
:fmt_vmware_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\vmware_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_hyperv_img
:: Dispatches Hyper-V VHD/VHDX image export.
:fmt_hyperv_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\hyperv_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_proxmox_img
:: Dispatches Proxmox template image export.
:fmt_proxmox_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\proxmox_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_virtualbox_img
:: Dispatches VirtualBox VDI/OVA image export.
:fmt_virtualbox_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\virtualbox_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_xen_img
:: Dispatches Xen image export.
:fmt_xen_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\xen_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_microvm_img
:: Dispatches microVM disk image export.
:fmt_microvm_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\microvm_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_aws_ami
:: Dispatches AWS AMI export.
:fmt_aws_ami
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\aws_ami.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_azure_vhd
:: Dispatches Azure VHD export.
:fmt_azure_vhd
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\azure_vhd.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_gcp_image
:: Dispatches GCP compute image export.
:fmt_gcp_image
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\gcp_image.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_cloud_img
:: Dispatches generic cloud-init image export.
:fmt_cloud_img
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\cloud_img.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_vagrantfile
:: Dispatches Vagrant box/Vagrantfile export.
:fmt_vagrantfile
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\vagrantfile.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_disk_builder
:: Dispatches raw partitioned disk builder.
:fmt_disk_builder
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\disk_builder.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_zfs_stream
:: Dispatches ZFS replication stream export.
:fmt_zfs_stream
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\zfs_stream.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_direct_kernel
:: Dispatches direct-kernel boot bundle export.
:fmt_direct_kernel
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\direct_kernel.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_uki
:: Dispatches Secure Boot Unified Kernel Image (.efi) export.
:fmt_uki
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\uki.cmd" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!

:: ## fmt_firmware
:: Dispatches RTOS/MCU firmware binary export.
:fmt_firmware
call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\firmware_bin.cmd" "--format=!PKG_TYPE!" %1 %2 %3 %4 %5 %6 %7 %8 %9
exit /b !errorlevel!
