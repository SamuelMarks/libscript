#!/bin/sh
# ## Overview
# Provisions and builds `.deb`, `.rpm`, and `.apk` packages across Vagrant Linux boxes
# (`debian-13`, `rockylinux-10.2`, `alpine-3.24`).
#
# ## Usage
# ./synthesis/linux/build_on_vagrant.sh [TARGET_SPEC] [--os debian-13|rockylinux-10.2|alpine-3.24|all] [--dry-run]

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

TARGET_SPEC="${LIBSCRIPT_ROOT_DIR}/synthesis/linux/specs/gitea.packaging.json"
OS_SEL='all'
DRY_RUN=0

# ## show_help
# Displays CLI options for build_on_vagrant.sh.
show_help() {
  printf 'Usage: %s [TARGET_SPEC] [--os debian-13|rockylinux-10.2|alpine-3.24|all] [--dry-run]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --os) OS_SEL="$2"; shift 2 ;;
    --os=*) OS_SEL="${1#*=}"; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    *) TARGET_SPEC="$1"; shift ;;
  esac
done

BOXES="$OS_SEL"
[ "$OS_SEL" = 'all' ] && BOXES='debian-13 rockylinux-10.2 alpine-3.24'

for _b in $BOXES; do
  case "$_b" in
    debian-*) _fmt='deb' ;;
    rockylinux-*|fedora-*|almalinux-*) _fmt='rpm' ;;
    alpine-*) _fmt='apk' ;;
    *) printf '[ERROR] Unknown Linux Vagrant box: %s\n' "$_b" >&2; exit 1 ;;
  esac
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[DRY-RUN] Verified Vagrant Linux build mapping: %s -> %s (%s)\n' "$_b" "$_fmt" "$TARGET_SPEC"
  else
    "${SCRIPT_DIR}/compile_linux_remote.sh" --format "$_fmt" --target "$TARGET_SPEC" --out "${LIBSCRIPT_ROOT_DIR}/dist/${_fmt}/vagrant_${_b}.${_fmt}"
  fi
done
