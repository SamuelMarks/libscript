#!/bin/sh
# ## Overview
# Tier 3 (T3) unified synthesis CLI router dispatching OS image assembly, native installer packaging,
# offline cache hydration, Linux/BSD/illumos/ReactOS/unikernel/RTOS distro synthesis, and repo generation.
#
# ## Usage
# ./synthesis/cli.sh <synthesize|build-image|build-installer|hydrate-cache|distro|repogen|package-as> [args...]

set -feu

if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"
else
  THIS_FILE="${0}"
fi

case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR
unset SCRIPT_NAME || true

# ## source_format_driver
# Sources a T3 format driver script while preserving caller THIS_FILE and SCRIPT_DIR variables.
source_format_driver() {
  _sfd_this="${THIS_FILE:-}"
  _sfd_dir="${SCRIPT_DIR:-}"
  SCRIPT_NAME="$1"
  export SCRIPT_NAME
  shift
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  [ -n "${_sfd_this:-}" ] && THIS_FILE="$_sfd_this"
  [ -n "${_sfd_dir:-}" ] && SCRIPT_DIR="$_sfd_dir"
}

# ## show_synthesis_help
# Prints usage instructions for the T3 synthesis CLI router.
show_synthesis_help() {
  printf '%s\n' 'Usage: ./synthesis/cli.sh <subcommand> [args...]'
  printf '%s\n' 'Subcommands: synthesize, build-image, build-installer, hydrate-cache, distro, repogen, package-as <format>'
}

SUBCMD="${CMD:-${1:-}}"
if [ "${1:-}" = "$SUBCMD" ]; then
  shift || true
fi

# Pre-scan synthesis CLI arguments for global variant policy flags so both exec and sourced drivers inherit them
for _syn_arg in "$@"; do
  case "$_syn_arg" in
    --prefer-distro|--choose-official) export LIBSCRIPT_CLI_VARIANT='distro'; export LIBSCRIPT_VARIANT='distro' ;;
    --prefer-libscript) export LIBSCRIPT_CLI_VARIANT='libscript'; export LIBSCRIPT_VARIANT='libscript' ;;
    --strict-variant|--no-variant-fallback) export LIBSCRIPT_STRICT_VARIANT=1; export LIBSCRIPT_CLI_VARIANT_FALLBACK='error'; export LIBSCRIPT_VARIANT_FALLBACK='error' ;;
    --distro-components=*) export LIBSCRIPT_DISTRO_COMPONENTS="${LIBSCRIPT_DISTRO_COMPONENTS:+${LIBSCRIPT_DISTRO_COMPONENTS},}${_syn_arg#*=}" ;;
    --libscript-components=*) export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:+${LIBSCRIPT_LIBSCRIPT_COMPONENTS},}${_syn_arg#*=}" ;;
    --version-policy=*) export LIBSCRIPT_CLI_VERSION_POLICY="${_syn_arg#*=}"; export LIBSCRIPT_VERSION_POLICY="${_syn_arg#*=}" ;;
    --target-distro=*) export LIBSCRIPT_TARGET_DISTRO="${_syn_arg#*=}" ;;
    --pkg-mgr=*) export LIBSCRIPT_PKG_MGR="${_syn_arg#*=}" ;;
    --variant=*)
      _sv_val="${_syn_arg#*=}"
      case "$_sv_val" in
        online|offline) ;;
        *) export LIBSCRIPT_CLI_VARIANT="$_sv_val"; export LIBSCRIPT_VARIANT="$_sv_val" ;;
      esac
      ;;
  esac
done

case "$SUBCMD" in
  --help|-h|'')
    show_synthesis_help
    exit 0
    ;;
  synthesize|synthesize-image|build-image)
    exec "${LIBSCRIPT_ROOT_DIR}/synthesis/distro/synthesize-image.sh" "$@"
    ;;
  build-installer)
    _bi_fmt='msi'
    _bi_prev=''
    for _bi_arg in "$@"; do
      if [ "$_bi_prev" = '--format' ]; then
        _bi_fmt="$_bi_arg"
        _bi_prev=''
        continue
      fi
      case "$_bi_arg" in
        --format=*) _bi_fmt="${_bi_arg#*=}" ;;
        --format) _bi_prev='--format' ;;
      esac
    done
    case "$_bi_fmt" in
      pkg) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "$@" ;;
      dmg) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_dmg.sh" "$@" ;;
      deb) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_deb.sh" "$@" ;;
      rpm) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_rpm.sh" "$@" ;;
      apk) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_apk.sh" "$@" ;;
      docker|dockerfile) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/docker.sh" "$@" ;;
      docker_compose|docker-compose) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/docker_compose.sh" "$@" ;;
      *) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/build_msi.sh" "$@" ;;
    esac
    ;;
  hydrate-cache)
    _hc_linux=0
    _hc_macos=0
    _hc_distro=0
    _hc_prev=''
    case "${LIBSCRIPT_CLI_VARIANT:-${LIBSCRIPT_VARIANT:-}}" in
      distro|distro-backing|distro-runtimes) _hc_distro=1 ;;
    esac
    for _hc_arg in "$@"; do
      if [ "$_hc_prev" = '--variant' ]; then
        case "$_hc_arg" in distro*) _hc_distro=1 ;; esac
        _hc_prev=''
        continue
      fi
      case "$_hc_arg" in
        --variant) _hc_prev='--variant' ;;
        --variant=distro*|--prefer-distro|--include-oci|--oci|--distro-components|--distro-components=*|--format=docker|--format=oci|--format=p5p|--format=ips|--format=omnios|--format=txz|--format=freebsd|--format=brew|--format=winget|--format=apt|--format=dnf)
          _hc_distro=1 ;;
        *.macos.json|--format=pkg|--format=dmg|--format=macos)
          _hc_macos=1 ;;
        *.linux.json|--format=deb|--format=rpm|--format=apk|--format=linux)
          _hc_linux=1 ;;
      esac
    done
    if [ "$_hc_distro" -eq 1 ]; then
      exec "${LIBSCRIPT_ROOT_DIR}/synthesis/common/hydrate_distro_cache.sh" "$@"
    fi
    if [ "$_hc_macos" -eq 1 ]; then
      exec "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/hydrate_offline_cache.sh" "$@"
    fi
    if [ "$_hc_linux" -eq 1 ]; then
      exec "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/hydrate_offline_cache.sh" "$@"
    fi
    exec "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/hydrate_offline_cache.sh" "$@"
    ;;
  distro)
    case "${1:-}" in
      freedos|msdos|dos)
        shift || true
        exec "${LIBSCRIPT_ROOT_DIR}/synthesis/distro/dos/cli.sh" "$@"
        ;;
      *)
        exec "${LIBSCRIPT_ROOT_DIR}/synthesis/distro/linux/cli.sh" "$@"
        ;;
    esac
    ;;
  repogen)
    exec "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/cli.sh" "$@"
    ;;
  package-as)
    export pkg_type="${1:-}"
    shift || true
    ;;
  *)
    export pkg_type="$SUBCMD"
    ;;
esac

case "${pkg_type:-}" in
  docker|dockerfile) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/docker.sh" "$@" ;;
  docker_compose|docker-compose) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/docker_compose.sh" "$@" ;;
  msi)
    case "${1:-}" in
      workloads/apps/openedx*|openedx) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/build_msi.sh" "$@" ;;
      *) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/msi.sh" "$@" ;;
    esac
    ;;
  innosetup|inno) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/inno.sh" "$@" ;;
  nsis) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/nsis.sh" "$@" ;;
  pkg)
    case "${1:-}" in
      workloads/apps/*|openedx|*.json) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "$@" ;;
      *) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/pkg.sh" "$@" ;;
    esac
    ;;
  dmg)
    case "${1:-}" in
      workloads/apps/*|openedx|*.json) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_dmg.sh" "$@" ;;
      *) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/dmg.sh" "$@" ;;
    esac
    ;;
  deb|rpm|apk)
    _linux_emit_script=0
    for _la in "$@"; do
      if [ "$_la" = '--emit-script' ]; then _linux_emit_script=1; fi
    done
    if [ "$_linux_emit_script" -eq 0 ]; then
      case "${1:-}" in
        workloads/apps/*|openedx|*.json) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_${pkg_type}.sh" "$@" ;;
      esac
    fi
    source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/${pkg_type}.sh" "$@"
    ;;
  txz) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/txz.sh" "$@" ;;
  p5p|ips) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/ips_p5p.sh" "$@" ;;
  tui) source_format_driver "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/tui.sh" "$@" ;;
  linux-distro|linux_distro) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/linux_distro.sh" "$@" ;;
  linux-kernel|linux_kernel)
    LIBSCRIPT_LINUX_DEFAULT_FORMAT='direct-kernel' \
    LIBSCRIPT_LINUX_DEFAULT_PROFILE="${LIBSCRIPT_ROOT_DIR}/synthesis/profiles/linux/linux-kernel-gcc-tiny.json" \
      exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/linux_distro.sh" "$@"
    ;;
  illumos-distro|illumos_distro) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/illumos_distro.sh" "$@" ;;
  freebsd-distro|freebsd_distro) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/freebsd_distro.sh" "$@" ;;
  reactos-distro|reactos_distro) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/reactos_distro.sh" "$@" ;;
  dos-distro|dos_distro|freedos-distro|freedos_distro)
    exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/dos_distro.sh" "$@"
    ;;
  msdos-distro|msdos_distro)
    LIBSCRIPT_DOS_DEFAULT_PROFILE="${LIBSCRIPT_ROOT_DIR}/synthesis/profiles/dos/msdos-4.0-djgpp-i586.json" \
      exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/dos_distro.sh" "$@"
    ;;
  floppy-img|floppy_img|dos-floppy)
    exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/dos_floppy.sh" "$@"
    ;;
  rtos-distro|rtos_distro|zephyr-distro|zephyr_distro|freertos-distro|freertos_distro)
    exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/rtos_distro.sh" "$@"
    ;;
  raw-img|raw_img|img) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/raw_img.sh" "$@" ;;
  qcow2|vmdk|vdi) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/qcow2.sh" "$@" "$pkg_type" ;;
  iso) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/iso.sh" "$@" ;;
  rootfs-tar|rootfs_tar) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/rootfs_tar.sh" "$@" ;;
  bsd-img|bsd_img) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/bsd_img.sh" "$@" ;;
  unikernel|unikernel-img|unikernel_img|unikernel-distro|unikernel_distro)
    exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/unikernel_img.sh" "$@"
    ;;
  docker-image|oci-image|docker_image) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/container_base.sh" "$@" ;;
  qemu-qcow2) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/qemu_img.sh" "$@" ;;
  vmware-vmdk) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/vmware_img.sh" "$@" ;;
  hyperv-vhd|hyperv-vhdx) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/hyperv_img.sh" "$@" ;;
  proxmox-template) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/proxmox_img.sh" "$@" ;;
  virtualbox-vdi|virtualbox-ova|ova) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/virtualbox_img.sh" "$@" ;;
  xen-img) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/xen_img.sh" "$@" ;;
  microvm-disk) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/microvm_img.sh" "$@" ;;
  aws-ami) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/aws_ami.sh" "$@" ;;
  azure-vhd) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/azure_vhd.sh" "$@" ;;
  gcp-image) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/gcp_image.sh" "$@" ;;
  vagrant-box|vagrant_box|vagrant|vagrantfile) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/vagrantfile.sh" "$@" ;;
  disk-builder|disk_builder) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/disk_builder.sh" "$@" ;;
  zfs-stream|zfs_stream) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/zfs_stream.sh" "$@" ;;
  direct-kernel|direct_kernel) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/direct_kernel.sh" "$@" ;;
  uki) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/uki.sh" "$@" ;;
  firmware-elf|firmware-bin|firmware_bin|firmware-hex|firmware-uf2|mcuboot-signed|renode-resc)
    exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/firmware_bin.sh" "$@"
    ;;
  cloud-img) exec "${LIBSCRIPT_ROOT_DIR}/synthesis/formats/cloud_img.sh" "$@" ;;
  *)
    printf "Error: Unsupported synthesis package format '%s'.\n" "${pkg_type:-}" >&2
    exit 1
    ;;
esac
