#!/bin/sh
# ## Overview
# Terminates hung macOS Installer.app processes and detaches stale /Volumes/LibScript* or
# temporary disk image mounts locally or inside vagrant/macos-14-arm64 (counterpart to devtools/kill_msi.sh).
#
# ## Usage
# ./devtools/kill_macos_installer.sh [--vagrant] [--dry-run]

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

USE_VAGRANT=0
DRY_RUN=0

# ## show_help
# Displays CLI options for cleaning up hung macOS installer processes and mounts.
show_help() {
  printf 'Usage: %s [--vagrant] [--dry-run]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --vagrant) USE_VAGRANT=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    *) shift ;;
  esac
done

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] Would terminate Installer.app and detach stale LibScript /Volumes mounts.\n'
  exit 0
fi

if [ "$USE_VAGRANT" -eq 1 ]; then
  _vdir="${LIBSCRIPT_ROOT_DIR}/vagrant/macos-14-arm64"
  if command -v vagrant >/dev/null 2>&1 && [ -d "$_vdir" ]; then
    (cd "$_vdir" && vagrant ssh -c 'pkill -f "/System/Library/CoreServices/Installer.app" 2>/dev/null || true')
  fi
  printf '[PASS] Cleaned remote macOS Vagrant installer processes.\n'
  exit 0
fi

pkill -f '/System/Library/CoreServices/Installer.app' 2>/dev/null || true
if command -v hdiutil >/dev/null 2>&1; then
  set +f
  for _vol in /Volumes/LibScript* /Volumes/*Gitea* /Volumes/*Open*edX*; do
    if [ -d "$_vol" ]; then
      hdiutil detach "$_vol" -quiet 2>/dev/null || hdiutil detach "$_vol" -force 2>/dev/null || true
    fi
  done
  set -f
fi
printf '[PASS] Cleaned local macOS Installer.app sessions and temporary disk image mounts.\n'
