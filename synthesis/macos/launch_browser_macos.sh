#!/bin/sh
# ## Overview
# Launches post-installation web portals on macOS when an interactive WindowServer session
# is active, and writes valid macOS .webloc XML plist shortcuts for resilient Finder access.
#
# ## Usage
# ./synthesis/macos/launch_browser_macos.sh --app-title <title> --url <url> [--shortcut-dir <dir>] [--headless]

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

APP_TITLE='LibScript Portal'
TARGET_URL='http://localhost:8000/'
SHORTCUT_DIR=''
HEADLESS=0

# ## show_help
# Displays CLI options for macOS browser launch and .webloc generation.
show_help() {
  printf 'Usage: %s --app-title <title> --url <url> [--shortcut-dir <dir>] [--headless]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --app-title) APP_TITLE="$2"; shift 2 ;;
    --app-title=*) APP_TITLE="${1#*=}"; shift ;;
    --url) TARGET_URL="$2"; shift 2 ;;
    --url=*) TARGET_URL="${1#*=}"; shift ;;
    --shortcut-dir) SHORTCUT_DIR="$2"; shift 2 ;;
    --shortcut-dir=*) SHORTCUT_DIR="${1#*=}"; shift ;;
    --headless) HEADLESS=1; shift ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

XML_URL=$(printf '%s' "$TARGET_URL" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')

# ## write_webloc
# Writes a valid Apple .webloc Internet Location XML plist file.
write_webloc() {
  _dest_webloc="$1"
  mkdir -p "$(dirname "$_dest_webloc")"
  cat << EOF_WL > "$_dest_webloc"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>URL</key>
  <string>${XML_URL}</string>
</dict>
</plist>
EOF_WL
}

if [ -n "$SHORTCUT_DIR" ]; then
  write_webloc "${SHORTCUT_DIR}/${APP_TITLE}.webloc"
  printf '[OK] Wrote macOS Internet Location shortcut: %s/%s.webloc\n' "$SHORTCUT_DIR" "$APP_TITLE"
fi

if [ "$HEADLESS" -eq 0 ] && [ "${COMMAND_LINE_INSTALL:-0}" != '1' ] && command -v open >/dev/null 2>&1 && pgrep -x WindowServer >/dev/null 2>&1; then
  open "$TARGET_URL" 2>/dev/null || true
  printf '[OK] Launched browser URL on macOS desktop: %s\n' "$TARGET_URL"
else
  if [ -z "$SHORTCUT_DIR" ]; then
    _fallback_dir="${TMPDIR:-/tmp}"
    [ -d "${HOME:-/nonexistent}/Desktop" ] && _fallback_dir="${HOME}/Desktop"
    write_webloc "${_fallback_dir}/${APP_TITLE}.webloc"
    printf '[INFO] Headless environment detected; wrote .webloc fallback to %s/%s.webloc\n' "$_fallback_dir" "$APP_TITLE"
  fi
fi
