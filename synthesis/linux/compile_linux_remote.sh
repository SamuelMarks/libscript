#!/bin/sh
# ## Overview
# Compiles a `.deb`, `.rpm`, or `.apk` package inside the matching native Linux Vagrant guest
# (`vagrant/debian-13`, `vagrant/rockylinux-10.2`, or `vagrant/alpine-3.24`) and retrieves the binary.
#
# ## Usage
# ./synthesis/linux/compile_linux_remote.sh --format <deb|rpm|apk> --target <packaging.json> --out <path> [--variant online|offline]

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

FMT='deb'
TARGET_SPEC=''
OUT_FILE=''
VARIANT='online'

# ## show_help
# Displays CLI options for compile_linux_remote.sh.
show_help() {
  printf 'Usage: %s --format <deb|rpm|apk> --target <packaging.json> --out <path> [--variant online|offline]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --format) FMT="$2"; shift 2 ;;
    --format=*) FMT="${1#*=}"; shift ;;
    --target) TARGET_SPEC="$2"; shift 2 ;;
    --target=*) TARGET_SPEC="${1#*=}"; shift ;;
    --out) OUT_FILE="$2"; shift 2 ;;
    --out=*) OUT_FILE="${1#*=}"; shift ;;
    --variant) VARIANT="$2"; shift 2 ;;
    --variant=*) VARIANT="${1#*=}"; shift ;;
    *) shift ;;
  esac
done

case "$FMT" in
  deb) GUEST_BOX='debian-13' ;;
  rpm) GUEST_BOX='rockylinux-10.2' ;;
  apk) GUEST_BOX='alpine-3.24' ;;
  *) printf '[ERROR] Unsupported format: %s\n' "$FMT" >&2; exit 1 ;;
esac

VAGRANT_DIR="${LIBSCRIPT_ROOT_DIR}/vagrant/${GUEST_BOX}"
if ! command -v vagrant >/dev/null 2>&1 || [ ! -d "$VAGRANT_DIR" ]; then
  printf '[WARN] Vagrant or %s unavailable; falling back to local cross-OS C11 packer.\n' "$VAGRANT_DIR" >&2
  exec "${SCRIPT_DIR}/build_${FMT}.sh" "$TARGET_SPEC" --out "$OUT_FILE" --variant "$VARIANT" --force-cross
fi

(
  cd "$VAGRANT_DIR"
  vagrant up --no-provision
  vagrant rsync || true
  vagrant ssh -c "cd /opt/repos/libscript && ./synthesis/linux/build_${FMT}.sh '${TARGET_SPEC}' --out /tmp/remote_built.${FMT} --variant '${VARIANT}'"
  vagrant ssh -c "cat /tmp/remote_built.${FMT}" > "$OUT_FILE"
)
printf '[PASS] Compiled %s remotely on %s: %s\n' "$FMT" "$GUEST_BOX" "$OUT_FILE"
