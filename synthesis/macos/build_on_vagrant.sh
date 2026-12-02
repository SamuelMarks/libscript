#!/bin/sh
# ## Overview
# Drives clean-guest online and offline .pkg and .dmg builds inside vagrant/macos-14-arm64,
# mirroring synthesis/msi/build_on_vagrant.sh.
#
# ## Usage
# ./synthesis/macos/build_on_vagrant.sh [--target <dir_or_json>] [--format <pkg|dmg|both>] [--variant <online|offline|both>] [--dry-run]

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

TARGET_REL='workloads/apps/openedx'
FORMAT='both'
VARIANT='both'
VAGRANT_DIR="${LIBSCRIPT_ROOT_DIR}/vagrant/macos-14-arm64"
DRY_RUN=0

# ## show_help
# Displays CLI options for building macOS installers inside Vagrant.
show_help() {
  printf 'Usage: %s [--target <rel_path>] [--format <pkg|dmg|both>] [--variant <online|offline|both>] [--dry-run]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --target) TARGET_REL="$2"; shift 2 ;;
    --target=*) TARGET_REL="${1#*=}"; shift ;;
    --format) FORMAT="$2"; shift 2 ;;
    --format=*) FORMAT="${1#*=}"; shift ;;
    --variant) VARIANT="$2"; shift 2 ;;
    --variant=*) VARIANT="${1#*=}"; shift ;;
    --vagrant-dir) VAGRANT_DIR="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    *) shift ;;
  esac
done

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] Would run synthesis/macos/build.sh --target %s --format %s (variant=%s) inside %s\n' "$TARGET_REL" "$FORMAT" "$VARIANT" "$VAGRANT_DIR"
  exit 0
fi

"${SCRIPT_DIR}/spin_up_vagrant.sh" --vagrant-dir "$VAGRANT_DIR"
_vflag=''
[ "$VARIANT" = 'online' ] && _vflag='--online-only'
[ "$VARIANT" = 'offline' ] && _vflag='--offline-only'
(
  cd "$VAGRANT_DIR"
  vagrant ssh -c "cd /vagrant && ./synthesis/macos/build.sh --target '${TARGET_REL}' --format '${FORMAT}' ${_vflag}"
)
printf '[PASS] Completed clean-guest macOS Vagrant build.\n'
