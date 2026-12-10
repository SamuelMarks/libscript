#!/bin/sh
# ## Overview
# Diagnostic utility to inspect GUI window trees and control properties across
# Wayland (swaymsg), X11 (xwininfo/xdotool), and Windows (inspect_window.cmd) without pwsh.
#
# ## Usage
# ./synthesis/msi/inspect_window.sh [--help]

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

# ## show_help
# Prints command-line usage instructions for window hierarchy inspection.
show_help() {
  printf 'Usage: %s [--help]\n' "$(basename "$THIS_FILE")"
  printf 'Inspects active GUI window hierarchy via Wayland swaymsg, X11 xwininfo, or Windows cmd.\n'
}

if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ] || [ "${1:-}" = "/?" ] || [ "${1:-}" = "-?" ]; then
  show_help
  exit 0
fi

if command -v cmd.exe >/dev/null 2>&1 && [ "${OS:-}" = "Windows_NT" ]; then
  cmd.exe /c "${SCRIPT_DIR}/inspect_window.cmd" "$@"
  exit $?
fi

if [ -n "${SWAYSOCK:-}" ] && command -v swaymsg >/dev/null 2>&1; then
  swaymsg -t get_tree
  exit 0
fi

if [ -n "${DISPLAY:-}" ] && command -v xwininfo >/dev/null 2>&1; then
  xwininfo -root -tree
  exit 0
fi

if [ -n "${DISPLAY:-}" ] && command -v xdotool >/dev/null 2>&1; then
  xdotool search --onlyvisible --name ".*" getwindowname %@ 2>/dev/null || true
  exit 0
fi

_iw_this="$THIS_FILE"
_iw_dir="$SCRIPT_DIR"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/os_info.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="$_iw_this"
SCRIPT_DIR="$_iw_dir"
unset _iw_this _iw_dir || true

if [ "${UNAME:-}" = 'Darwin' ] && command -v osascript >/dev/null 2>&1 && pgrep -x WindowServer >/dev/null 2>&1; then
  osascript -e 'tell application "System Events" to get {name, title of windows} of (every process whose visible is true)' 2>/dev/null || \
    printf '[INFO] macOS WindowServer active (Accessibility permission required for full window tree).\n'
  exit 0
fi

printf '[ERROR] No active GUI inspection backend available (requires swaymsg on Wayland, xwininfo/xdotool on X11, osascript on macOS, or Windows).\n' >&2
exit 1
