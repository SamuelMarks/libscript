#!/bin/sh
# ## Overview
# Ensures the vagrant/macos-14-arm64 VM is booted and SSH-reachable, mirroring synthesis/msi/spin_up_vagrant.sh.
#
# ## Usage
# ./synthesis/macos/spin_up_vagrant.sh [--vagrant-dir <dir>] [--dry-run]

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

VAGRANT_DIR="${LIBSCRIPT_ROOT_DIR}/vagrant/macos-14-arm64"
DRY_RUN=0

# ## show_help
# Displays CLI options for booting the macOS Vagrant guest.
show_help() {
  printf 'Usage: %s [--vagrant-dir <dir>] [--dry-run]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --vagrant-dir) VAGRANT_DIR="$2"; shift 2 ;;
    --vagrant-dir=*) VAGRANT_DIR="${1#*=}"; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    *) shift ;;
  esac
done

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] Would boot macOS Vagrant VM at %s\n' "$VAGRANT_DIR"
  exit 0
fi

if ! command -v vagrant >/dev/null 2>&1; then
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install vagrant latest >/dev/null 2>&1 || true
fi
if [ ! -d "$VAGRANT_DIR" ]; then
  printf '[ERROR] macOS Vagrant directory not found: %s\n' "$VAGRANT_DIR" >&2
  exit 1
fi

(
  cd "$VAGRANT_DIR"
  vagrant up
  vagrant ssh -c 'sw_vers'
)
printf '[PASS] macOS Vagrant guest is online at %s\n' "$VAGRANT_DIR"
