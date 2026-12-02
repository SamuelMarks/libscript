#!/bin/sh
# ## Overview
# Boots one or all Linux packaging Vagrant guests (`vagrant/debian-13`, `vagrant/rockylinux-10.2`,
# `vagrant/alpine-3.24`) without provisioning for clean-room `.deb`/`.rpm`/`.apk` testing.
#
# ## Usage
# ./synthesis/linux/spin_up_vagrant.sh [--os debian-13|rockylinux-10.2|alpine-3.24|all] [--dry-run]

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

OS_SEL='debian-13'
DRY_RUN=0

# ## show_help
# Displays CLI options for spin_up_vagrant.sh.
show_help() {
  printf 'Usage: %s [--os debian-13|rockylinux-10.2|alpine-3.24|all] [--dry-run]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --os) OS_SEL="$2"; shift 2 ;;
    --os=*) OS_SEL="${1#*=}"; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    *) OS_SEL="$1"; shift ;;
  esac
done

LIST="$OS_SEL"
[ "$OS_SEL" = 'all' ] && LIST='debian-13 rockylinux-10.2 alpine-3.24'

for _box in $LIST; do
  _vdir="${LIBSCRIPT_ROOT_DIR}/vagrant/${_box}"
  if [ ! -d "$_vdir" ]; then
    printf '[ERROR] Vagrant box directory missing: %s\n' "$_vdir" >&2
    exit 1
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[DRY-RUN] Verified Vagrant guest directory: %s\n' "$_vdir"
  else
    (cd "$_vdir" && vagrant up --no-provision)
  fi
done
