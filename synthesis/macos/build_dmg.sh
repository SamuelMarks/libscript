#!/bin/sh
# ## Overview
# Declarative Apple Disk Image (.dmg) synthesizer supporting Offline Air-Gapped, Online Mode A,
# and Online Mode B across pkg-suite and app-dragdrop Finder layouts, with .VolumeIcon.icns,
# .background/dmg_background.png, /Applications symlink, UDIF SLA, and multi-backend UDZO/ULFO compression.
#
# ## Usage
# ./synthesis/macos/build_dmg.sh <TARGET_DIR_OR_PACKAGING_JSON> [--out <path.dmg>] [--online|--offline|--online-remote-pkgs] [OPTIONS]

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
OUT_DMG=''
OUT_DIR="${LIBSCRIPT_ROOT_DIR}/dist/dmg"
VARIANT='online'
VARIANT_POLICY="${LIBSCRIPT_CLI_VARIANT:-${LIBSCRIPT_VARIANT:-}}"
MACOS_PKG_MGR="${LIBSCRIPT_PKG_MGR:-brew}"
ONLINE_REMOTE_PKGS=0
PKG_BASE_URL=''
CACHE_DIR=''
SOURCE_DIR=''
DMG_LAYOUT_OVR=''
DMG_BG_OVR=''
BUNDLE_ID_OVR=''
APP_NAME_OVR=''
APP_VER_OVR=''
SIGN_IDENTITY="${MACOS_INSTALLER_IDENTITY:-}"
APP_SIGN_IDENTITY="${MACOS_APP_IDENTITY:-}"
NOTARIZE_PROFILE="${MACOS_NOTARIZE_PROFILE:-}"
USE_REMOTE_MACOS=0
FAST_SMOKE="${LIBSCRIPT_FAST_SMOKE_PAYLOAD:-0}"
PREBUILT_PKG=''

# ## show_help
# Displays CLI options for building declarative macOS .dmg disk images.
show_help() {
  cat << EOF_HELP
Usage: $(basename "$THIS_FILE") <TARGET_DIR_OR_PACKAGING_JSON> [OPTIONS]

Options:
  --out, --output <path>        Output .dmg file path
  --out-dir <dir>               Output directory when --out is omitted (default: dist/dmg)
  --online                      Online Mode A: self-contained lightweight engine (default)
  --offline                     Offline Air-Gapped Mode: 4-subpackage .pkg + cached archives
  --variant <online|offline>    Explicit variant selector
  --online-remote-pkgs          Online Mode B: ultra-thin remote <pkg-ref> HTTPS streaming
  --pkg-base-url <url>          HTTPS base URL for --online-remote-pkgs
  --dmg-layout <mode>           Finder layout: pkg-suite (default) or app-dragdrop
  --dmg-background <png>        Custom Finder canvas PNG override
  --prebuilt-pkg <path.pkg>     Embed an already-built .pkg instead of invoking build_pkg.sh
  --cache-dir <dir>             Hydrated macOS offline cache directory
  --source-dir <dir>            Custom engine source directory override
  --bundle-id <id>              Override reverse-DNS bundle identifier
  --app-name <title>            Override display title & volume name
  --app-version <ver>           Override version string
  --sign-identity <id>          Developer ID Installer identity for embedded .pkg
  --app-sign-identity <id>      Developer ID Application identity for .app & .dmg codesign
  --notarize-profile <prof>     xcrun notarytool keychain profile
  --use-remote-macos            Compile on vagrant/macos-14-arm64 via compile_macos_remote.sh
  --fast-smoke                  Stage compact core engine subset for rapid smoke verification
  --help, -h                    Show this help text
EOF_HELP
  exit 0
}

# ## _dmg_handle_variant_arg
# Separates delivery mode (online/offline) from variant provenance policy (libscript/distro/distro-backing).
_dmg_handle_variant_arg() {
  case "${1:-}" in
    online) VARIANT='online' ;;
    offline) VARIANT='offline'; ONLINE_REMOTE_PKGS=0 ;;
    *) VARIANT_POLICY="$1"; export LIBSCRIPT_CLI_VARIANT="$1"; export LIBSCRIPT_VARIANT="$1" ;;
  esac
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --out|--output|--out-file) OUT_DMG="$2"; shift 2 ;;
    --out=*|--output=*|--out-file=*) OUT_DMG="${1#*=}"; shift ;;
    --out-dir) OUT_DIR="$2"; shift 2 ;;
    --out-dir=*) OUT_DIR="${1#*=}"; shift ;;
    --online) VARIANT='online'; shift ;;
    --offline) VARIANT='offline'; ONLINE_REMOTE_PKGS=0; shift ;;
    --variant) _dmg_handle_variant_arg "$2"; shift 2 ;;
    --variant=*) _dmg_handle_variant_arg "${1#*=}"; shift ;;
    --prefer-distro|--choose-official) VARIANT_POLICY='distro'; export LIBSCRIPT_CLI_VARIANT='distro'; export LIBSCRIPT_VARIANT='distro'; shift ;;
    --prefer-libscript) VARIANT_POLICY='libscript'; export LIBSCRIPT_CLI_VARIANT='libscript'; export LIBSCRIPT_VARIANT='libscript'; shift ;;
    --distro-components) export LIBSCRIPT_DISTRO_COMPONENTS="${LIBSCRIPT_DISTRO_COMPONENTS:+${LIBSCRIPT_DISTRO_COMPONENTS},}$2"; shift 2 ;;
    --distro-components=*) export LIBSCRIPT_DISTRO_COMPONENTS="${LIBSCRIPT_DISTRO_COMPONENTS:+${LIBSCRIPT_DISTRO_COMPONENTS},}${1#*=}"; shift ;;
    --libscript-components) export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:+${LIBSCRIPT_LIBSCRIPT_COMPONENTS},}$2"; shift 2 ;;
    --libscript-components=*) export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:+${LIBSCRIPT_LIBSCRIPT_COMPONENTS},}${1#*=}"; shift ;;
    --pkg-mgr) MACOS_PKG_MGR="$2"; export LIBSCRIPT_PKG_MGR="$2"; shift 2 ;;
    --pkg-mgr=*) MACOS_PKG_MGR="${1#*=}"; export LIBSCRIPT_PKG_MGR="${1#*=}"; shift ;;
    --version-policy) export LIBSCRIPT_CLI_VERSION_POLICY="$2"; export LIBSCRIPT_VERSION_POLICY="$2"; shift 2 ;;
    --version-policy=*) export LIBSCRIPT_CLI_VERSION_POLICY="${1#*=}"; export LIBSCRIPT_VERSION_POLICY="${1#*=}"; shift ;;
    --strict-variant|--no-variant-fallback) export LIBSCRIPT_STRICT_VARIANT='1'; export LIBSCRIPT_CLI_VARIANT_FALLBACK='error'; shift ;;
    --online-remote-pkgs) ONLINE_REMOTE_PKGS=1; VARIANT='online'; shift ;;
    --pkg-base-url) PKG_BASE_URL="$2"; shift 2 ;;
    --pkg-base-url=*) PKG_BASE_URL="${1#*=}"; shift ;;
    --dmg-layout) DMG_LAYOUT_OVR="$2"; shift 2 ;;
    --dmg-layout=*) DMG_LAYOUT_OVR="${1#*=}"; shift ;;
    --dmg-format) shift 2 ;;
    --dmg-format=*) shift ;;
    --dmg-volname) APP_NAME_OVR="$2"; shift 2 ;;
    --dmg-volname=*) APP_NAME_OVR="${1#*=}"; shift ;;
    --dmg-background) DMG_BG_OVR="$2"; shift 2 ;;
    --dmg-background=*) DMG_BG_OVR="${1#*=}"; shift ;;
    --prebuilt-pkg) PREBUILT_PKG="$2"; shift 2 ;;
    --prebuilt-pkg=*) PREBUILT_PKG="${1#*=}"; shift ;;
    --cache-dir) CACHE_DIR="$2"; shift 2 ;;
    --cache-dir=*) CACHE_DIR="${1#*=}"; shift ;;
    --source-dir) SOURCE_DIR="$2"; shift 2 ;;
    --source-dir=*) SOURCE_DIR="${1#*=}"; shift ;;
    --bundle-id) BUNDLE_ID_OVR="$2"; shift 2 ;;
    --bundle-id=*) BUNDLE_ID_OVR="${1#*=}"; shift ;;
    --app-name) APP_NAME_OVR="$2"; shift 2 ;;
    --app-name=*) APP_NAME_OVR="${1#*=}"; shift ;;
    --app-version) APP_VER_OVR="$2"; shift 2 ;;
    --app-version=*) APP_VER_OVR="${1#*=}"; shift ;;
    --sign-identity) SIGN_IDENTITY="$2"; shift 2 ;;
    --sign-identity=*) SIGN_IDENTITY="${1#*=}"; shift ;;
    --app-sign-identity) APP_SIGN_IDENTITY="$2"; shift 2 ;;
    --app-sign-identity=*) APP_SIGN_IDENTITY="${1#*=}"; shift ;;
    --notarize-profile) NOTARIZE_PROFILE="$2"; shift 2 ;;
    --notarize-profile=*) NOTARIZE_PROFILE="${1#*=}"; shift ;;
    --use-remote-macos) USE_REMOTE_MACOS=1; shift ;;
    --fast-smoke) FAST_SMOKE=1; shift ;;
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

if [ -z "$TARGET_SPEC" ]; then
  printf '[ERROR] Target directory or packaging.json is required.\n' >&2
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

APP_ID=$(jq -r '.name // .app_id // "libscript-app"' "$PKG_JSON")
APP_TITLE="${APP_NAME_OVR:-$(jq -r '.title // .app_title // .name // .app_id // "LibScript Deployment"' "$PKG_JSON")}"
APP_VERSION="${APP_VER_OVR:-$(jq -r '.version // "1.0.0"' "$PKG_JSON")}"
if [ -z "$VARIANT_POLICY" ]; then
  VARIANT_POLICY=$(jq -r '.variant_policy.per_platform.macos // .variant_policy.default_variant // "libscript"' "$PKG_JSON" 2>/dev/null || printf 'libscript')
fi
DMG_LAYOUT="${DMG_LAYOUT_OVR:-$(jq -r '.dmg.layout // "pkg-suite"' "$PKG_JSON")}"
DMG_FORMAT=$(jq -r '.dmg.format // "UDZO"' "$PKG_JSON")
PRIMARY_PORT=$(jq -r '.services[0].port_binding // .wizard_copy.port_1_default // "8000"' "$PKG_JSON")

_bdmg_this="$THIS_FILE"
_bdmg_dir="$SCRIPT_DIR"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/os_info.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="$_bdmg_this"
SCRIPT_DIR="$_bdmg_dir"
unset _bdmg_this _bdmg_dir || true

case "${ARCH:-arm64}" in
  x86_64|amd64) _arch_short='x64' ;;
  *) _arch_short='arm64' ;;
esac

if [ -z "$OUT_DMG" ]; then
  _mode_sfx="$VARIANT"
  [ "$ONLINE_REMOTE_PKGS" -eq 1 ] && _mode_sfx='online-remote'
  mkdir -p "$OUT_DIR"
  OUT_DMG="${OUT_DIR}/${APP_ID}-${APP_VERSION}-macos-${_arch_short}-${_mode_sfx}.dmg"
else
  case "$OUT_DMG" in *.dmg) ;; *) OUT_DMG="${OUT_DMG}.dmg" ;; esac
  mkdir -p "$(dirname "$OUT_DMG")"
fi

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/ls_build_dmg_${APP_ID}.XXXXXX")"
MNT_DIR=''
# ## cleanup_dmg_work
# Detaches any transient writable DMG mountpoint and cleans temporary workspace.
cleanup_dmg_work() {
  if [ -n "$MNT_DIR" ] && [ -d "$MNT_DIR" ] && command -v hdiutil >/dev/null 2>&1; then
    hdiutil detach "$MNT_DIR" -quiet >/dev/null 2>&1 || hdiutil detach "$MNT_DIR" -force >/dev/null 2>&1 || true
  fi
  rm -rf "${WORK_DIR:?}"
}
trap cleanup_dmg_work EXIT INT TERM

VOL_STAGE="${WORK_DIR}/vol_stage"
BRAND_DIR="${WORK_DIR}/branding"
mkdir -p "${VOL_STAGE}/.background" "${VOL_STAGE}/Licenses"

# 1. Synthesize branding, icons, HTML/RTF licenses, and UDIF SLA definitions
"${SCRIPT_DIR}/synthesize_branding.sh" "$PKG_JSON" --output-dir "$BRAND_DIR" >/dev/null

# 2. Generate Finder layout manifest & AppleScript
"${SCRIPT_DIR}/template_dmg.sh" "$PKG_JSON" --stage-dir "$WORK_DIR" --dmg-layout "$DMG_LAYOUT" --volname "$APP_TITLE" >/dev/null

# 3. Stage .VolumeIcon.icns, .background/dmg_background.png, /Applications symlink, Licenses/, and .webloc
cp -f "${BRAND_DIR}/volume.icns" "${VOL_STAGE}/.VolumeIcon.icns"
if [ -n "$DMG_BG_OVR" ] && [ -f "$DMG_BG_OVR" ]; then
  cp -f "$DMG_BG_OVR" "${VOL_STAGE}/.background/dmg_background.png"
else
  cp -f "${BRAND_DIR}/dmg_background.png" "${VOL_STAGE}/.background/dmg_background.png"
fi
if [ -x '/usr/bin/SetFile' ]; then
  /usr/bin/SetFile -a C "$VOL_STAGE" 2>/dev/null || true
fi

rm -f "${VOL_STAGE}/Applications"
ln -sf '/Applications' "${VOL_STAGE}/Applications"

for _lf in consolidated_license.html consolidated_license.rtf consolidated_license.txt licenses_manifest.json; do
  [ -f "${BRAND_DIR}/licenses/${_lf}" ] && cp -f "${BRAND_DIR}/licenses/${_lf}" "${VOL_STAGE}/Licenses/${_lf}"
done

# 4. Stage <AppTitle>.app + Uninstall <AppTitle>.command + .webloc shortcut
set -- "$PKG_JSON" --out-dir "$VOL_STAGE" --icon "${BRAND_DIR}/app.icns" --with-uninstaller --app-name "$APP_TITLE" --app-version "$APP_VERSION"
[ -n "$BUNDLE_ID_OVR" ] && set -- "$@" --bundle-id "$BUNDLE_ID_OVR"
[ -n "$APP_SIGN_IDENTITY" ] && set -- "$@" --app-sign-identity "$APP_SIGN_IDENTITY"
"${SCRIPT_DIR}/create_app_bundle.sh" "$@" >/dev/null

"${SCRIPT_DIR}/launch_browser_macos.sh" --app-title "${APP_TITLE} Portal" --url "http://localhost:${PRIMARY_PORT}/" --shortcut-dir "$VOL_STAGE" --headless >/dev/null

# 5. Build or stage Install <AppTitle>.pkg when layout is pkg-suite
if [ "$DMG_LAYOUT" = 'pkg-suite' ]; then
  STAGE_PKG="${VOL_STAGE}/Install ${APP_TITLE}.pkg"
  if [ -n "$PREBUILT_PKG" ] && [ -f "$PREBUILT_PKG" ]; then
    cp -f "$PREBUILT_PKG" "$STAGE_PKG"
    _pb_choices="${PREBUILT_PKG%.pkg}_choices.xml"
    [ -f "$_pb_choices" ] && cp -f "$_pb_choices" "${VOL_STAGE}/choices.xml"
  else
    set -- "$PKG_JSON" --out "$STAGE_PKG" --variant "$VARIANT" --pkg-mgr "$MACOS_PKG_MGR" --app-name "$APP_TITLE" --app-version "$APP_VERSION"
    if [ -n "$VARIANT_POLICY" ] && [ "$VARIANT_POLICY" != 'libscript' ]; then
      set -- "$@" --variant "$VARIANT_POLICY"
      [ "$VARIANT" = 'offline' ] && set -- "$@" --offline
    fi
    [ "$ONLINE_REMOTE_PKGS" -eq 1 ] && set -- "$@" --online-remote-pkgs
    [ -n "$PKG_BASE_URL" ] && set -- "$@" --pkg-base-url "$PKG_BASE_URL"
    [ -n "$CACHE_DIR" ] && set -- "$@" --cache-dir "$CACHE_DIR"
    [ -n "$SOURCE_DIR" ] && set -- "$@" --source-dir "$SOURCE_DIR"
    [ -n "$BUNDLE_ID_OVR" ] && set -- "$@" --bundle-id "$BUNDLE_ID_OVR"
    [ -n "$SIGN_IDENTITY" ] && set -- "$@" --sign-identity "$SIGN_IDENTITY"
    [ "$FAST_SMOKE" = '1' ] && set -- "$@" --fast-smoke
    "${SCRIPT_DIR}/build_pkg.sh" "$@"
    _gen_choices="${STAGE_PKG%.pkg}_choices.xml"
    [ -f "$_gen_choices" ] && mv -f "$_gen_choices" "${VOL_STAGE}/choices.xml"
    _gen_brewfile="${STAGE_PKG%.pkg}.Brewfile"
    if [ -f "$_gen_brewfile" ]; then
      cp -f "$_gen_brewfile" "${VOL_STAGE}/Brewfile"
      cp -f "$_gen_brewfile" "$(dirname -- "$OUT_DMG")/Brewfile"
      mv -f "$_gen_brewfile" "${OUT_DMG%.dmg}.Brewfile"
    fi
  fi
elif [ -n "$VARIANT_POLICY" ] && [ "$VARIANT_POLICY" != 'libscript' ]; then
  "${SCRIPT_DIR}/template_pkg.sh" "$PKG_JSON" --out-xml "${WORK_DIR}/dmg_dist.xml" --stage-dir "$WORK_DIR" --variant "$VARIANT_POLICY" --pkg-mgr "$MACOS_PKG_MGR" >/dev/null
  if [ -f "${WORK_DIR}/Brewfile" ]; then
    cp -f "${WORK_DIR}/Brewfile" "${VOL_STAGE}/Brewfile"
    cp -f "${WORK_DIR}/Brewfile" "${OUT_DMG%.dmg}.Brewfile"
  fi
  if [ -f "${WORK_DIR}/distro_variant_manifest.json" ]; then
    cp -f "${WORK_DIR}/distro_variant_manifest.json" "${VOL_STAGE}/distro_variant_manifest.json"
  fi
fi

# 6. Compress into UDIF .dmg via remote macOS, native hdiutil, or cross-OS libdmg-hfsplus
rm -f "$OUT_DMG"
if [ "$USE_REMOTE_MACOS" -eq 1 ]; then
  "${SCRIPT_DIR}/compile_macos_remote.sh" --format dmg --stage-dir "$WORK_DIR" --out "$OUT_DMG"
elif [ "${LIBSCRIPT_FORCE_CROSS_DMG:-0}" != '1' ] && command -v hdiutil >/dev/null 2>&1; then
  RW_DMG="${WORK_DIR}/rw_stage.dmg"
  hdiutil create -volname "$APP_TITLE" -srcfolder "$VOL_STAGE" -fs 'HFS+' -ov -format UDRW "$RW_DMG" >/dev/null 2>&1 || \
    hdiutil create -volname "$APP_TITLE" -srcfolder "$VOL_STAGE" -ov -format UDRW "$RW_DMG" >/dev/null 2>&1

  # Apply Finder icon view coordinates only when explicitly enabled in an interactive GUI session
  if [ "${LIBSCRIPT_DMG_APPLY_FINDER_AS:-0}" = '1' ] && command -v osascript >/dev/null 2>&1 && pgrep -x WindowServer >/dev/null 2>&1; then
    MNT_DIR="${WORK_DIR}/mnt_rw"
    mkdir -p "$MNT_DIR"
    if hdiutil attach -readwrite -noverify -noautoopen -mountpoint "$MNT_DIR" "$RW_DMG" >/dev/null 2>&1; then
      osascript "${WORK_DIR}/finder_layout.applescript" >/dev/null 2>&1 || true
      sync || true
      hdiutil detach "$MNT_DIR" -quiet >/dev/null 2>&1 || hdiutil detach "$MNT_DIR" -force >/dev/null 2>&1 || true
      MNT_DIR=''
    fi
  fi

  hdiutil convert "$RW_DMG" -ov -format "$DMG_FORMAT" -imagekey zlib-level=9 -o "$OUT_DMG" >/dev/null 2>&1 || \
    hdiutil convert "$RW_DMG" -ov -format UDZO -o "$OUT_DMG" >/dev/null 2>&1
  if [ ! -f "$OUT_DMG" ] && [ -f "${OUT_DMG}.dmg" ]; then
    mv -f "${OUT_DMG}.dmg" "$OUT_DMG"
  fi

  # Attach UDIF Software License Agreement resources
  if [ -f "${BRAND_DIR}/sla_license.plist" ]; then
    hdiutil udifrez -xml "${BRAND_DIR}/sla_license.plist" '' "$OUT_DMG" >/dev/null 2>&1 || true
  fi

  if [ -n "$APP_SIGN_IDENTITY" ] && command -v codesign >/dev/null 2>&1; then
    codesign --force --sign "$APP_SIGN_IDENTITY" "$OUT_DMG"
  fi
  if [ -n "$NOTARIZE_PROFILE" ] && command -v xcrun >/dev/null 2>&1; then
    xcrun notarytool submit "$OUT_DMG" --keychain-profile "$NOTARIZE_PROFILE" --wait
    xcrun stapler staple "$OUT_DMG"
  fi
else
  # Cross-OS compressed UDZO .dmg compilation via _lib/toolchains/libdmg-hfsplus
  if ! command -v dmg >/dev/null 2>&1; then
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install libdmg-hfsplus latest >/dev/null 2>&1 || true
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/libdmg-hfsplus/env.sh" ]; then
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/libdmg-hfsplus/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "$SCRIPT_NAME"
    fi
  fi
  if command -v dmg >/dev/null 2>&1; then
    if command -v genisoimage >/dev/null 2>&1; then
      genisoimage -D -V "$APP_TITLE" -no-pad -r -apple -o "${WORK_DIR}/raw.iso" "$VOL_STAGE" >/dev/null 2>&1
      dmg dmg "${WORK_DIR}/raw.iso" "$OUT_DMG" >/dev/null 2>&1 || dmg build "$VOL_STAGE" "$OUT_DMG" >/dev/null 2>&1
    elif command -v xorriso >/dev/null 2>&1; then
      xorriso -as mkisofs -V "$APP_TITLE" -r -o "${WORK_DIR}/raw.iso" "$VOL_STAGE" >/dev/null 2>&1
      dmg dmg "${WORK_DIR}/raw.iso" "$OUT_DMG" >/dev/null 2>&1 || dmg build "$VOL_STAGE" "$OUT_DMG" >/dev/null 2>&1
    else
      dmg build "$VOL_STAGE" "$OUT_DMG" >/dev/null 2>&1
    fi
  fi
fi

if [ ! -s "$OUT_DMG" ]; then
  printf '[ERROR] Failed to synthesize macOS .dmg at: %s\n' "$OUT_DMG" >&2
  exit 1
fi

printf '[PASS] Successfully built macOS .dmg (%s, layout=%s): %s\n' "$VARIANT" "$DMG_LAYOUT" "$OUT_DMG"
