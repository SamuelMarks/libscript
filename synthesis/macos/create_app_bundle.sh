#!/bin/sh
# ## Overview
# Synthesizes a native macOS Application Bundle (<AppTitle>.app) with Info.plist, PkgInfo,
# app.icns, executable MacOS/launcher, and optional Uninstall <AppTitle>.command.
#
# ## Usage
# ./synthesis/macos/create_app_bundle.sh <TARGET_DIR_OR_JSON> --out-dir <dir> [--icon <icns>] [--app-sign-identity <id>] [--with-uninstaller]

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
OUT_DIR=''
ICON_ICNS=''
APP_SIGN_IDENTITY="${MACOS_APP_IDENTITY:-}"
WITH_UNINSTALLER=0
APP_NAME_OVR=''
APP_VER_OVR=''
BUNDLE_ID_OVR=''

# ## show_help
# Displays CLI options for macOS .app bundle synthesis.
show_help() {
  printf 'Usage: %s <TARGET_DIR_OR_JSON> --out-dir <dir> [--icon <icns>] [--app-sign-identity <id>] [--with-uninstaller]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --out-dir|-o) OUT_DIR="$2"; shift 2 ;;
    --out-dir=*) OUT_DIR="${1#*=}"; shift ;;
    --icon) ICON_ICNS="$2"; shift 2 ;;
    --icon=*) ICON_ICNS="${1#*=}"; shift ;;
    --app-sign-identity) APP_SIGN_IDENTITY="$2"; shift 2 ;;
    --app-sign-identity=*) APP_SIGN_IDENTITY="${1#*=}"; shift ;;
    --with-uninstaller) WITH_UNINSTALLER=1; shift ;;
    --app-name) APP_NAME_OVR="$2"; shift 2 ;;
    --app-name=*) APP_NAME_OVR="${1#*=}"; shift ;;
    --app-version) APP_VER_OVR="$2"; shift 2 ;;
    --app-version=*) APP_VER_OVR="${1#*=}"; shift ;;
    --bundle-id) BUNDLE_ID_OVR="$2"; shift 2 ;;
    --bundle-id=*) BUNDLE_ID_OVR="${1#*=}"; shift ;;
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

if [ -z "$TARGET_SPEC" ] || [ -z "$OUT_DIR" ]; then
  printf '[ERROR] Target spec and --out-dir are required.\n' >&2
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

APP_ID=$(jq -r '.name // "libscript-app"' "$PKG_JSON")
APP_TITLE="${APP_NAME_OVR:-$(jq -r '.title // .name // "LibScript Deployment"' "$PKG_JSON")}"
APP_VERSION="${APP_VER_OVR:-$(jq -r '.version // "1.0.0"' "$PKG_JSON")}"
BUNDLE_ID="${BUNDLE_ID_OVR:-$(jq -r '.bundle_identifier // ("org.libscript.app." + (.name // "app"))' "$PKG_JSON")}"
PRIMARY_PORT=$(jq -r '.services[0].port_binding // .wizard_copy.port_1_default // "8000"' "$PKG_JSON")
PORTAL_URL="http://localhost:${PRIMARY_PORT}/"

XML_TITLE=$(printf '%s' "$APP_TITLE" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')
APP_BUNDLE="${OUT_DIR}/${APP_TITLE}.app"
rm -rf "${APP_BUNDLE:?}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"

if [ -z "$ICON_ICNS" ] || [ ! -f "$ICON_ICNS" ]; then
  _tmp_b="${OUT_DIR}/.tmp_app_brand_$$"
  "${SCRIPT_DIR}/synthesize_branding.sh" "$PKG_JSON" --output-dir "$_tmp_b" >/dev/null
  cp -f "${_tmp_b}/app.icns" "${APP_BUNDLE}/Contents/Resources/app.icns"
  rm -rf "$_tmp_b"
else
  cp -f "$ICON_ICNS" "${APP_BUNDLE}/Contents/Resources/app.icns"
fi

printf 'APPL????' > "${APP_BUNDLE}/Contents/PkgInfo"

cat << EOF_INFO > "${APP_BUNDLE}/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>${XML_TITLE}</string>
  <key>CFBundleExecutable</key>
  <string>launcher</string>
  <key>CFBundleIconFile</key>
  <string>app.icns</string>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}.companion</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${XML_TITLE}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${APP_VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${APP_VERSION}</string>
  <key>LSMinimumSystemVersion</key>
  <string>11.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF_INFO

cat << EOF_LAUNCH > "${APP_BUNDLE}/Contents/MacOS/launcher"
#!/bin/sh
# ## Overview
# Native macOS .app companion launcher for ${APP_TITLE} (${BUNDLE_ID}).
#
# ## Usage
# "${APP_TITLE}.app/Contents/MacOS/launcher" [--open-portal|--status|--logs|--healthcheck|--uninstall|--version]

set -feu
if [ "\${SCRIPT_NAME-}" ]; then
  THIS_FILE="\${SCRIPT_NAME}"
elif [ "\${BASH_SOURCE-}" ]; then
  THIS_FILE="\${BASH_SOURCE}"
elif [ "\${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="\${(%):-%x}"
else
  THIS_FILE="\${0}"
fi
case "\${STACK+x}" in
  *':'"\${THIS_FILE}"':'*)
    printf '[STOP]     processing "%s"\n' "\${THIS_FILE}" >&2
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) ;;
esac
export STACK="\${STACK:-}\${THIS_FILE}"':'
SCRIPT_DIR=\$(cd -- "\$(dirname -- "\${THIS_FILE}")" && pwd)
export SCRIPT_DIR
: "\${LIBSCRIPT_ROOT_DIR:=/Library/Application Support/${APP_ID}/libscript}"

ACTION="\${1:---gui}"
case "\$ACTION" in
  --version|-v)
    printf '%s %s (%s)\n' '${APP_TITLE}' '${APP_VERSION}' '${BUNDLE_ID}'
    ;;
  --open-portal)
    command -v open >/dev/null 2>&1 && open '${PORTAL_URL}'
    ;;
  --status|--healthcheck)
    if [ -x "\${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_chainer.sh" ]; then
      "\${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_chainer.sh" --action status
    else
      printf '[OK] %s companion bundle ready (%s)\n' '${APP_TITLE}' '${PORTAL_URL}'
    fi
    ;;
  --logs)
    tail -n 50 '/Library/Logs/${APP_ID}/install.log' 2>/dev/null || printf '[INFO] No install.log recorded yet.\n'
    ;;
  --uninstall)
    if [ -x '/Library/LibScript/${APP_ID}/Uninstall ${APP_TITLE}.command' ]; then
      exec '/Library/LibScript/${APP_ID}/Uninstall ${APP_TITLE}.command' --yes
    fi
    ;;
  *)
    if command -v osascript >/dev/null 2>&1 && [ "\${COMMAND_LINE_INSTALL:-0}" != '1' ]; then
      _choice=\$(osascript -e 'choose from list {"Open Web Portal", "View Service Status", "Open Logs Folder"} with title "${APP_TITLE}" with prompt "Select an action for ${APP_TITLE}:" default items {"Open Web Portal"}' 2>/dev/null || printf 'false')
      case "\$_choice" in
        *'Open Web Portal'*) open '${PORTAL_URL}' ;;
        *'Open Logs Folder'*) open '/Library/Logs' ;;
      esac
    else
      printf '%s %s (%s)\n' '${APP_TITLE}' '${APP_VERSION}' '${PORTAL_URL}'
    fi
    ;;
esac
EOF_LAUNCH
chmod 0755 "${APP_BUNDLE}/Contents/MacOS/launcher"

if [ "$WITH_UNINSTALLER" -eq 1 ]; then
  _upper=$(printf '%s' "$APP_ID" | tr '[:lower:]-' '[:upper:]_')
  cat << EOF_UN > "${OUT_DIR}/Uninstall ${APP_TITLE}.command"
#!/bin/sh
# ## Overview
# Reference-count-aware macOS uninstaller for ${APP_TITLE}.
#
# ## Usage
# "./Uninstall ${APP_TITLE}.command" [--yes] [--purge-data]

set -feu
if [ "\${SCRIPT_NAME-}" ]; then
  THIS_FILE="\${SCRIPT_NAME}"
elif [ "\${BASH_SOURCE-}" ]; then
  THIS_FILE="\${BASH_SOURCE}"
elif [ "\${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="\${(%):-%x}"
else
  THIS_FILE="\${0}"
fi
case "\${STACK+x}" in
  *':'"\${THIS_FILE}"':'*) exit 0 ;;
esac
export STACK="\${STACK:-}\${THIS_FILE}"':'
SCRIPT_DIR=\$(cd -- "\$(dirname -- "\${THIS_FILE}")" && pwd)
export SCRIPT_DIR
: "\${LIBSCRIPT_ROOT_DIR:=/Library/Application Support/${APP_ID}/libscript}"

AUTO_YES=0
PURGE_FLAG="\${PURGE_${_upper}:-}"
for _arg in "\$@"; do
  case "\$_arg" in
    --yes|-y) AUTO_YES=1 ;;
    --purge-data) PURGE_FLAG='--purge-data' ;;
  esac
done

if [ "\$AUTO_YES" -eq 0 ] && [ "\${COMMAND_LINE_INSTALL:-0}" != '1' ] && command -v osascript >/dev/null 2>&1; then
  _ans=\$(osascript -e 'display dialog "Uninstall ${APP_TITLE}? Keep Data preserves databases; Purge Data deletes all state." buttons {"Cancel", "Purge Data", "Keep Data"} default button "Keep Data"' 2>/dev/null || printf 'Cancel')
  case "\$_ans" in
    *'Purge Data'*) PURGE_FLAG='--purge-data' ;;
    *'Keep Data'*) PURGE_FLAG='' ;;
    *) exit 0 ;;
  esac
fi

if [ -x "\${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_chainer.sh" ]; then
  if [ -n "\$PURGE_FLAG" ]; then
    "\${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_chainer.sh" --action uninstall --app-id '${APP_ID}' --purge-data || true
  else
    "\${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_chainer.sh" --action uninstall --app-id '${APP_ID}' || true
  fi
fi
printf '[PASS] Uninstalled %s.\n' '${APP_TITLE}'
EOF_UN
  chmod 0755 "${OUT_DIR}/Uninstall ${APP_TITLE}.command"
fi

if [ -n "$APP_SIGN_IDENTITY" ] && command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --options runtime --sign "$APP_SIGN_IDENTITY" "$APP_BUNDLE"
fi

printf '[PASS] Synthesized macOS application bundle: %s\n' "$APP_BUNDLE"
