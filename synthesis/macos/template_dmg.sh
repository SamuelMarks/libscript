#!/bin/sh
# ## Overview
# Generates declarative .dmg staging manifests, AppleScript Finder window geometry scripts,
# and UDIF SLA license descriptors from packaging.json for pkg-suite and app-dragdrop layouts.
#
# ## Usage
# ./synthesis/macos/template_dmg.sh <TARGET_DIR_OR_JSON> --stage-dir <dir> [--dmg-layout <pkg-suite|app-dragdrop>] [--volname <name>]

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

TARGET_SPEC=''
STAGE_DIR=''
DMG_LAYOUT_OVR=''
VOLNAME_OVR=''

# ## show_help
# Displays CLI options for declarative .dmg template generation.
show_help() {
  printf 'Usage: %s <TARGET_DIR_OR_JSON> --stage-dir <dir> [--dmg-layout <pkg-suite|app-dragdrop>] [--volname <name>]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --stage-dir) STAGE_DIR="$2"; shift 2 ;;
    --stage-dir=*) STAGE_DIR="${1#*=}"; shift ;;
    --dmg-layout) DMG_LAYOUT_OVR="$2"; shift 2 ;;
    --dmg-layout=*) DMG_LAYOUT_OVR="${1#*=}"; shift ;;
    --volname) VOLNAME_OVR="$2"; shift 2 ;;
    --volname=*) VOLNAME_OVR="${1#*=}"; shift ;;
    -*)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
    *)
      [ -z "$TARGET_SPEC" ] && TARGET_SPEC="$1"
      shift
      ;;
  esac
done

if [ -z "$TARGET_SPEC" ] || [ -z "$STAGE_DIR" ]; then
  printf '[ERROR] Target spec and --stage-dir are required.\n' >&2
  exit 1
fi

PKG_JSON="$TARGET_SPEC"
if [ -d "$TARGET_SPEC" ]; then
  PKG_JSON="${TARGET_SPEC}/packaging.json"
fi
if [ ! -f "$PKG_JSON" ]; then
  printf '[ERROR] packaging.json not found at: %s\n' "$PKG_JSON" >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install jq latest >/dev/null 2>&1 || true
fi

APP_TITLE="${VOLNAME_OVR:-$(jq -r '.title // .name // "LibScript Installer"' "$PKG_JSON")}"
DMG_LAYOUT="${DMG_LAYOUT_OVR:-$(jq -r '.dmg.layout // "pkg-suite"' "$PKG_JSON")}"
DMG_FS=$(jq -r '.dmg.filesystem // "HFS+"' "$PKG_JSON")
DMG_FMT=$(jq -r '.dmg.format // "UDZO"' "$PKG_JSON")
WIN_BOUNDS=$(jq -r '.dmg.window_bounds // "100, 100, 700, 500"' "$PKG_JSON")
ICON_SIZE=$(jq -r '.dmg.icon_size // 96' "$PKG_JSON")

mkdir -p "$STAGE_DIR"

jq -n \
  --arg vol "$APP_TITLE" \
  --arg layout "$DMG_LAYOUT" \
  --arg fs "$DMG_FS" \
  --arg fmt "$DMG_FMT" \
  --arg bounds "$WIN_BOUNDS" \
  --argjson isize "$ICON_SIZE" \
  '{
    volume_name: $vol,
    layout: $layout,
    filesystem: $fs,
    format: $fmt,
    window_bounds: $bounds,
    icon_size: $isize
  }' > "${STAGE_DIR}/dmg_manifest.json"

cat << EOF_AS > "${STAGE_DIR}/finder_layout.applescript"
tell application "Finder"
  tell disk "${APP_TITLE}"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {${WIN_BOUNDS}}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to ${ICON_SIZE}
    set background picture of viewOptions to file ".background:dmg_background.png"
    if exists item "Install ${APP_TITLE}.pkg" then
      set position of item "Install ${APP_TITLE}.pkg" of container window to {160, 190}
    end if
    if exists item "${APP_TITLE}.app" then
      set position of item "${APP_TITLE}.app" of container window to {160, 310}
    end if
    if exists item "Applications" then
      set position of item "Applications" of container window to {440, 190}
    end if
    if exists item "Uninstall ${APP_TITLE}.command" then
      set position of item "Uninstall ${APP_TITLE}.command" of container window to {440, 310}
    end if
    close
    open
    update without registering applications
    delay 1
  end tell
end tell
EOF_AS

printf '[PASS] Generated .dmg layout manifest and AppleScript in %s\n' "$STAGE_DIR"
