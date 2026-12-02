#!/bin/sh
# ## Overview
# Synthesizes Linux package branding, FreeDesktop `.desktop` application entries, SVG/PNG
# hicolor & pixmap icons, DEP-5 `copyright`, and SPDX license files from a `packaging.json` manifest.
#
# ## Usage
# ./synthesis/linux/synthesize_branding.sh <PACKAGING_JSON> --output-dir <dir> [--app-id <id>] [--app-title <title>]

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

PKG_JSON=''
OUT_DIR=''
APP_ID_OVR=''
APP_TITLE_OVR=''

# ## show_help
# Displays CLI options for Linux branding and license synthesis.
show_help() {
  printf 'Usage: %s <PACKAGING_JSON> --output-dir <dir> [--app-id <id>] [--app-title <title>]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --output-dir|--out-dir) OUT_DIR="$2"; shift 2 ;;
    --output-dir=*|--out-dir=*) OUT_DIR="${1#*=}"; shift ;;
    --app-id) APP_ID_OVR="$2"; shift 2 ;;
    --app-id=*) APP_ID_OVR="${1#*=}"; shift ;;
    --app-title) APP_TITLE_OVR="$2"; shift 2 ;;
    --app-title=*) APP_TITLE_OVR="${1#*=}"; shift ;;
    *)
      [ -z "$PKG_JSON" ] && PKG_JSON="$1"
      shift
      ;;
  esac
done

if [ -n "$PKG_JSON" ] && [ -d "$PKG_JSON" ] && [ -f "${PKG_JSON%/}/packaging.json" ]; then
  PKG_JSON="${PKG_JSON%/}/packaging.json"
fi
if [ -z "$PKG_JSON" ] || [ ! -f "$PKG_JSON" ] || [ -z "$OUT_DIR" ]; then
  printf '[ERROR] Valid PACKAGING_JSON and --output-dir are required.\n' >&2
  exit 1
fi

mkdir -p "$OUT_DIR/licenses" "$OUT_DIR/icons" "$OUT_DIR/applications"

APP_ID="${APP_ID_OVR:-$(jq -r '.name // .app_id // "libscript-app"' "$PKG_JSON")}"
APP_TITLE="${APP_TITLE_OVR:-$(jq -r '.title // .app_title // .name // "LibScript Application"' "$PKG_JSON")}"
PRIMARY_COLOR=$(jq -r '.branding_palette.primary_color // "#0B57D0"' "$PKG_JSON")
SECONDARY_COLOR=$(jq -r '.branding_palette.secondary_color // "#1E293B"' "$PKG_JSON")
PRIMARY_PORT=$(jq -r '.services[0].port_binding // .wizard_copy.port_1_default // "8000"' "$PKG_JSON")

# 1. Harvest multi-component DEP-5 copyright, consolidated TXT, and SPDX expression
"${LIBSCRIPT_ROOT_DIR}/synthesis/msi/harvest_licenses.sh" \
  "$PKG_JSON" \
  --out-dir "${OUT_DIR}/licenses" \
  --format all >/dev/null

if [ -f "${OUT_DIR}/licenses/debian_copyright" ]; then
  cp -f "${OUT_DIR}/licenses/debian_copyright" "${OUT_DIR}/copyright"
else
  printf 'Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/\nUpstream-Name: %s\n\nFiles: *\nCopyright: LibScript Contributors\nLicense: MIT\n' "$APP_ID" > "${OUT_DIR}/copyright"
fi

if [ -f "${OUT_DIR}/licenses/consolidated_license.txt" ]; then
  cp -f "${OUT_DIR}/licenses/consolidated_license.txt" "${OUT_DIR}/LICENSE.txt"
else
  printf 'Software License Agreement for %s\nSPDX-License-Identifier: MIT\n' "$APP_TITLE" > "${OUT_DIR}/LICENSE.txt"
fi

if [ -f "${OUT_DIR}/licenses/spdx_expression.txt" ]; then
  cp -f "${OUT_DIR}/licenses/spdx_expression.txt" "${OUT_DIR}/spdx_expression.txt"
else
  printf 'MIT\n' > "${OUT_DIR}/spdx_expression.txt"
fi

# 2. Synthesize scalable SVG icon & valid 1x1 PNG fallback icon
BADGE_TXT=$(printf '%s' "$APP_TITLE" | awk '{print toupper(substr($1,1,2))}')
[ -z "$BADGE_TXT" ] && BADGE_TXT='LS'
cat << EOF_SVG > "${OUT_DIR}/icons/${APP_ID}.svg"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="${PRIMARY_COLOR}"/>
      <stop offset="100%" stop-color="${SECONDARY_COLOR}"/>
    </linearGradient>
  </defs>
  <rect x="12" y="12" width="232" height="232" rx="44" fill="url(#bg)"/>
  <text x="128" y="152" font-family="sans-serif" font-size="92" font-weight="700" text-anchor="middle" fill="#FFFFFF">${BADGE_TXT}</text>
</svg>
EOF_SVG

ICON_CFG=$(jq -r '.branding.images.logo // .branding.icon // empty' "$PKG_JSON")
if [ -n "$ICON_CFG" ] && [ -f "${LIBSCRIPT_ROOT_DIR}/${ICON_CFG}" ]; then
  case "$ICON_CFG" in
    *.png) cp -f "${LIBSCRIPT_ROOT_DIR}/${ICON_CFG}" "${OUT_DIR}/icons/${APP_ID}.png" ;;
  esac
fi
if [ ! -f "${OUT_DIR}/icons/${APP_ID}.png" ]; then
  # Minimal valid 1x1 RGBA PNG header+IDAT+IEND via base64 / awk
  _png_b64='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='
  if command -v base64 >/dev/null 2>&1; then
    printf '%s' "$_png_b64" | base64 -d > "${OUT_DIR}/icons/${APP_ID}.png" 2>/dev/null || printf '%s' "$_png_b64" | base64 -D > "${OUT_DIR}/icons/${APP_ID}.png" 2>/dev/null || true
  fi
  if [ ! -s "${OUT_DIR}/icons/${APP_ID}.png" ] && command -v openssl >/dev/null 2>&1; then
    printf '%s\n' "$_png_b64" | openssl base64 -d -out "${OUT_DIR}/icons/${APP_ID}.png" 2>/dev/null || true
  fi
fi

# 3. Synthesize FreeDesktop .desktop launcher entry
cat << EOF_DESK > "${OUT_DIR}/applications/${APP_ID}.desktop"
[Desktop Entry]
Version=1.0
Type=Application
Name=${APP_TITLE}
Comment=Manage and open ${APP_TITLE} (LibScript Stack)
Exec=/usr/local/bin/${APP_ID}-cli status
Icon=${APP_ID}
Terminal=true
Categories=System;Server;Development;
EOF_DESK

cat << EOF_WEB > "${OUT_DIR}/applications/${APP_ID}-portal.desktop"
[Desktop Entry]
Version=1.0
Type=Application
Name=${APP_TITLE} Web Portal
Comment=Open ${APP_TITLE} in default web browser
Exec=xdg-open http://localhost:${PRIMARY_PORT}/
Icon=${APP_ID}
Terminal=false
Categories=Network;WebDevelopment;
EOF_WEB

WELCOME_BODY=$(jq -r '.welcome_text // .branding.text.welcome_body // empty' "$PKG_JSON")
[ -z "$WELCOME_BODY" ] && WELCOME_BODY="Welcome to the ${APP_TITLE} Linux Package Setup."
FINISH_BODY=$(jq -r '.finish_text // .branding.text.finish_body // empty' "$PKG_JSON")
[ -z "$FINISH_BODY" ] && FINISH_BODY="${APP_TITLE} is installed and ready at http://localhost:${PRIMARY_PORT}/"
printf '%s\n' "$WELCOME_BODY" > "${OUT_DIR}/welcome.txt"
printf '%s\n' "$FINISH_BODY" > "${OUT_DIR}/conclusion.txt"

printf '[OK] Synthesized Linux branding and DEP-5/SPDX assets at %s\n' "$OUT_DIR"
