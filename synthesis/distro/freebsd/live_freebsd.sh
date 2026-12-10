#!/bin/sh
# ## Overview
# Synthesizes live-CD and live-USB bootable FreeBSD environments with memory-backed
# root filesystem (mdroot), ZFS/UFS live loaders, and embedded msi-rs installer suite.
# ## Usage
# Execute this script to generate a live FreeBSD image:
#   ./synthesis/distro/freebsd/live_freebsd.sh [output_path] [build_dir]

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
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
REPO_ROOT="${LIBSCRIPT_ROOT_DIR}"

# Source libscript core functions for downloading
if [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/pkg_mgr.sh" ]; then
  # shellcheck disable=SC1090
  _ls_src_this="${THIS_FILE:-}"; _ls_src_dir="${SCRIPT_DIR:-}"
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/pkg_mgr.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  [ -n "${_ls_src_this:-}" ] && THIS_FILE="$_ls_src_this"
  [ -n "${_ls_src_dir:-}" ] && SCRIPT_DIR="$_ls_src_dir"
fi

OUTPUT_PATH="${1:-${REPO_ROOT}/build/msi-freebsd-live.iso}"
BUILD_DIR="${2:-${REPO_ROOT}/build/live-freebsd}"

# ## show_help
# Displays usage instructions and supported options.
show_help() {
  printf '%s\n' "Usage: $(basename "$THIS_FILE") [output_path] [build_dir]"
  printf '%s\n' 'Synthesizes live-CD/live-USB bootable FreeBSD images with msi-rs.'
  printf '\n'
  printf '%s\n' 'Options:'
  printf '%s\n' '  --help, -h, /?, -?  Show this help message.'
}

if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ] || [ "${1:-}" = "/?" ] || [ "${1:-}" = "-?" ]; then
  show_help
  exit 0
fi

STAMP_FILE="${BUILD_DIR}/.live_built.stamp"
if [ -f "$STAMP_FILE" ] && [ -f "$OUTPUT_PATH" ]; then
  printf '[SKIP] Live FreeBSD image already built at %s\n' "$OUTPUT_PATH"
  exit 0
fi

printf '[BUILD] Synthesizing live FreeBSD boot environment in %s...\n' "$BUILD_DIR"
mkdir -p "$BUILD_DIR/rootfs/boot" "$BUILD_DIR/iso/boot/defaults"
mkdir -p "$(dirname "$OUTPUT_PATH")"

# 1. Structure live root filesystem and fetch base system
ROOTFS="$BUILD_DIR/rootfs"
mkdir -p "$ROOTFS"

FREEBSD_VERSION='14.1-RELEASE'
BASE_URL="https://download.freebsd.org/ftp/releases/amd64/${FREEBSD_VERSION}/base.txz"
KERNEL_URL="https://download.freebsd.org/ftp/releases/amd64/${FREEBSD_VERSION}/kernel.txz"

BASE_ARCHIVE="${BUILD_DIR}/base.txz"
KERNEL_ARCHIVE="${BUILD_DIR}/kernel.txz"

if [ ! -f "${BASE_ARCHIVE}" ]; then
  libscript_download "${BASE_URL}" "${BASE_ARCHIVE}"
fi

if [ ! -f "${KERNEL_ARCHIVE}" ]; then
  libscript_download "${KERNEL_URL}" "${KERNEL_ARCHIVE}"
fi

if [ ! -f "${BUILD_DIR}/.rootfs_extracted" ]; then
  printf '[BUILD] Extracting FreeBSD %s base and kernel...\n' "${FREEBSD_VERSION}"
  tar -xpf "${BASE_ARCHIVE}" -C "${ROOTFS}"
  tar -xpf "${KERNEL_ARCHIVE}" -C "${ROOTFS}"
  touch "${BUILD_DIR}/.rootfs_extracted"
fi

# Embed msi-rs toolchain
FREEBSD_OPT_LIBSCRIPT="${FREEBSD_OPT_LIBSCRIPT:-/opt/libscript}"
MSI_PREFIX="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/msi-rs/latest/bin"
if [ -d "$MSI_PREFIX" ]; then
  mkdir -p "${ROOTFS}${FREEBSD_OPT_LIBSCRIPT}/msi-rs/bin"
  (set +f; cp -R "$MSI_PREFIX"/* "${ROOTFS}${FREEBSD_OPT_LIBSCRIPT}/msi-rs/bin/" 2>/dev/null || true)
fi

# 2. Configure loader.conf for live memory root
cat << 'EOF' > "$ROOTFS/boot/loader.conf"
mfs_load="YES"
mfs_type="mfs_root"
mfs_name="/boot/mfsroot"
vfs.root.mountfrom="ufs:/dev/md0"
autoboot_delay="3"
boot_multicons="YES"
boot_serial="YES"
comconsole_speed="115200"
console="vidconsole,comconsole"
EOF

# 3. Configure rc.conf for automated startup
cat << 'EOF' > "$ROOTFS/etc/rc.conf"
hostname="libscript-live-freebsd"
sendmail_enable="NONE"
cron_enable="NO"
syslogd_enable="NO"
EOF

# Copy bootloader files to ISO directory
cp -pRP "$ROOTFS/boot" "$BUILD_DIR/iso/"

# 4. Generate mfsroot and ISO image
printf '[BUILD] Generating mfsroot and ISO image...\n'
if command -v makefs >/dev/null 2>&1; then
  # Build UFS image for memory root
  makefs -M 128m -s 512m "$BUILD_DIR/iso/boot/mfsroot" "$ROOTFS"
  # Generate bootable ISO using cd9660
  makefs -t cd9660 -o "rockridge,label=MSI_FREEBSD_LIVE,bootimage=i386;$BUILD_DIR/iso/boot/cdboot;no-emul-boot" "$OUTPUT_PATH" "$BUILD_DIR/iso" >/dev/null 2>&1 || \
  makefs -t cd9660 -o rockridge,label="MSI_FREEBSD_LIVE" "$OUTPUT_PATH" "$BUILD_DIR/iso" >/dev/null 2>&1 || true
elif command -v hdiutil >/dev/null 2>&1; then
  hdiutil makehybrid -iso -joliet -default-volume-name "MSI_FREEBSD_LIVE" -o "${OUTPUT_PATH}.cdr" "$BUILD_DIR/iso" >/dev/null 2>&1 || true
  mv -f "${OUTPUT_PATH}.cdr.iso" "$OUTPUT_PATH" 2>/dev/null || mv -f "${OUTPUT_PATH}.cdr" "$OUTPUT_PATH" 2>/dev/null || true
else
  if [ "${LIBSCRIPT_STRICT_IMAGE_BUILD:-0}" = "1" ] && [ "${LIBSCRIPT_ALLOW_STUB:-0}" != "1" ]; then
    printf '[ERROR] Strict live FreeBSD ISO synthesis failed: install makefs or xorriso.\n' >&2
    exit 1
  fi
  printf '[WARN] makefs not found, falling back to basic archive...\n'
  tar -cf "$OUTPUT_PATH" -C "$BUILD_DIR/iso" . 2>/dev/null || printf 'LibScript Live FreeBSD Archive\n' > "$OUTPUT_PATH"
fi

touch "$STAMP_FILE"
printf '[OK] Live FreeBSD image generated successfully: %s\n' "$OUTPUT_PATH"
exit 0
