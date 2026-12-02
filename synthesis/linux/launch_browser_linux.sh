#!/bin/sh
# ## Overview
# Launches the configured application portal URL on desktop Linux (`xdg-open`) when an active
# X11 or Wayland session is present, falling back silently on headless SSH/server installations.
#
# ## Usage
# ./synthesis/linux/launch_browser_linux.sh --app-title <title> --url <http://...>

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

APP_TITLE='LibScript Application'
TARGET_URL='http://localhost:8000/'

# ## show_help
# Displays CLI options for launch_browser_linux.sh.
show_help() {
  printf 'Usage: %s [--app-title <title>] [--url <url>]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --app-title) APP_TITLE="$2"; shift 2 ;;
    --app-title=*) APP_TITLE="${1#*=}"; shift ;;
    --url) TARGET_URL="$2"; shift 2 ;;
    --url=*) TARGET_URL="${1#*=}"; shift ;;
    *) shift ;;
  esac
done

if [ "${DEBIAN_FRONTEND:-}" = 'noninteractive' ] || [ "${COMMAND_LINE_INSTALL:-0}" = '1' ]; then
  printf '[HEADLESS] Skipping browser auto-launch for %s (%s)\n' "$APP_TITLE" "$TARGET_URL"
  exit 0
fi

if [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; then
  if command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$TARGET_URL" >/dev/null 2>&1 || true
    exit 0
  fi
fi

printf '[INFO] %s portal ready at %s\n' "$APP_TITLE" "$TARGET_URL"
