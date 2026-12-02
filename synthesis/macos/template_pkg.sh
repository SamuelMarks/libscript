#!/bin/sh
# ## Overview
# Generates Apple Distribution.xml, PackageInfo manifests, normalized macOS directory mappings,
# and companion <out>_choices.xml (ChoiceChangesXML) from packaging.json for online,
# online-remote-pkgs, and 4-subpackage offline macOS .pkg installers.
#
# ## Usage
# ./synthesis/macos/template_pkg.sh <TARGET_DIR_OR_JSON> --out-xml <Distribution.xml> [--choices-xml <choices.xml>] [--stage-dir <dir>] [OPTIONS]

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
OUT_XML=''
CHOICES_XML=''
STAGE_DIR=''
VARIANT='online'
ONLINE_REMOTE_PKGS=0
PKG_BASE_URL=''
BUNDLE_ID_OVR=''
APP_NAME_OVR=''
APP_VER_OVR=''
USER_MODE=0

# ## show_help
# Displays CLI options for declarative macOS Distribution.xml & ChoiceChangesXML generation.
show_help() {
  printf 'Usage: %s <TARGET_DIR_OR_JSON> --out-xml <Distribution.xml> [--choices-xml <choices.xml>] [OPTIONS]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --out-xml|--out|-o) OUT_XML="$2"; shift 2 ;;
    --out-xml=*|--out=*) OUT_XML="${1#*=}"; shift ;;
    --choices-xml) CHOICES_XML="$2"; shift 2 ;;
    --choices-xml=*) CHOICES_XML="${1#*=}"; shift ;;
    --stage-dir) STAGE_DIR="$2"; shift 2 ;;
    --stage-dir=*) STAGE_DIR="${1#*=}"; shift ;;
    --variant) VARIANT="$2"; shift 2 ;;
    --variant=*) VARIANT="${1#*=}"; shift ;;
    --online) VARIANT='online'; shift ;;
    --offline) VARIANT='offline'; ONLINE_REMOTE_PKGS=0; shift ;;
    --online-remote-pkgs) ONLINE_REMOTE_PKGS=1; VARIANT='online'; shift ;;
    --pkg-base-url) PKG_BASE_URL="$2"; shift 2 ;;
    --pkg-base-url=*) PKG_BASE_URL="${1#*=}"; shift ;;
    --bundle-id) BUNDLE_ID_OVR="$2"; shift 2 ;;
    --bundle-id=*) BUNDLE_ID_OVR="${1#*=}"; shift ;;
    --app-name) APP_NAME_OVR="$2"; shift 2 ;;
    --app-name=*) APP_NAME_OVR="${1#*=}"; shift ;;
    --app-version) APP_VER_OVR="$2"; shift 2 ;;
    --app-version=*) APP_VER_OVR="${1#*=}"; shift ;;
    --user-mode) USER_MODE=1; shift ;;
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

if [ -z "$TARGET_SPEC" ] || [ -z "$OUT_XML" ]; then
  printf '[ERROR] Target packaging.json/directory and --out-xml are required.\n' >&2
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

# ## xml_esc
# Escapes &, <, >, ", and ' for XML elements and attributes.
xml_esc() {
  printf '%s' "$1" | sed "s/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/\"/\&quot;/g; s/'/\&apos;/g"
}

# ## normalize_macos_dir
# Translates Windows WiX folder tokens ([ProgramFiles64Folder], [CommonAppDataFolder], [ProductName]) into idiomatic macOS paths.
normalize_macos_dir() {
  _raw="$1"
  _prod="$2"
  printf '%s' "$_raw" | sed \
    -e "s|\\[ProgramFiles64Folder\\]|/Library/LibScript/|g" \
    -e "s|\\[ProgramFilesFolder\\]|/Library/LibScript/|g" \
    -e "s|\\[CommonAppDataFolder\\]|/Library/Application Support/|g" \
    -e "s|\\[ProductName\\]|${_prod}|g" \
    -e 's|\\|/|g' \
    -e 's|//\{1,\}|/|g'
}

APP_ID=$(jq -r '.name // "libscript-app"' "$PKG_JSON")
APP_TITLE="${APP_NAME_OVR:-$(jq -r '.title // .name // "LibScript Deployment"' "$PKG_JSON")}"
APP_VERSION="${APP_VER_OVR:-$(jq -r '.version // "1.0.0"' "$PKG_JSON")}"
TOPOLOGY=$(jq -r '.topology // "standalone"' "$PKG_JSON")
PROD_CLEAN=$(printf '%s' "$APP_TITLE" | tr -cd 'A-Za-z0-9_-')
[ -z "$PROD_CLEAN" ] && PROD_CLEAN='LibScriptApp'

SLUG=$(printf '%s' "$APP_ID" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g; s/-\{1,\}/-/g; s/^-//; s/-$//')
[ -z "$SLUG" ] && SLUG='deployment'

BUNDLE_ID="${BUNDLE_ID_OVR:-$(jq -r '.bundle_identifier // empty' "$PKG_JSON")}"
[ -z "$BUNDLE_ID" ] && BUNDLE_ID="org.libscript.pkg.${SLUG}"

if [ -z "$PKG_BASE_URL" ]; then
  PKG_BASE_URL=$(jq -r '.online_remote_pkg_base_url // "https://releases.libscript.org/macos/pkg"' "$PKG_JSON")
fi
PKG_BASE_URL="${PKG_BASE_URL%/}"

RAW_APP_DIR=$(jq -r '.directories.macos_app_default // .directories.app_default // "/Library/LibScript/[ProductName]"' "$PKG_JSON")
RAW_DATA_DIR=$(jq -r '.directories.macos_data_default // .directories.data_default // "/Library/Application Support/[ProductName]/data"' "$PKG_JSON")
RAW_LOGS_DIR=$(jq -r '.directories.macos_logs_default // "/Library/Logs/[ProductName]"' "$PKG_JSON")
RAW_BAK_DIR=$(jq -r '.directories.macos_backups_default // .directories.backups_default // "/Library/Application Support/[ProductName]/backups"' "$PKG_JSON")

MACOS_APP_DIR=$(normalize_macos_dir "$RAW_APP_DIR" "$PROD_CLEAN")
MACOS_DATA_DIR=$(normalize_macos_dir "$RAW_DATA_DIR" "$PROD_CLEAN")
MACOS_LOGS_DIR=$(normalize_macos_dir "$RAW_LOGS_DIR" "$PROD_CLEAN")
MACOS_BACKUPS_DIR=$(normalize_macos_dir "$RAW_BAK_DIR" "$PROD_CLEAN")

if [ "$USER_MODE" -eq 1 ]; then
  MACOS_APP_DIR="/Users/Shared/LibScript/${PROD_CLEAN}"
  MACOS_DATA_DIR="/Users/Shared/LibScript/${PROD_CLEAN}/data"
  MACOS_LOGS_DIR="/Users/Shared/LibScript/${PROD_CLEAN}/logs"
  MACOS_BACKUPS_DIR="/Users/Shared/LibScript/${PROD_CLEAN}/backups"
fi

if [ -z "$STAGE_DIR" ]; then
  STAGE_DIR="$(dirname "$OUT_XML")"
fi
mkdir -p "$STAGE_DIR" "$(dirname "$OUT_XML")"

cat << EOF_DIRS > "${STAGE_DIR}/directories.env"
APP_ID='${APP_ID}'
APP_SLUG='${SLUG}'
BUNDLE_ID='${BUNDLE_ID}'
TOPOLOGY='${TOPOLOGY}'
MACOS_APP_DIR='${MACOS_APP_DIR}'
MACOS_DATA_DIR='${MACOS_DATA_DIR}'
MACOS_LOGS_DIR='${MACOS_LOGS_DIR}'
MACOS_BACKUPS_DIR='${MACOS_BACKUPS_DIR}'
EOF_DIRS

if [ -z "$CHOICES_XML" ]; then
  _out_base="${OUT_XML%.xml}"
  CHOICES_XML="${_out_base}_choices.xml"
fi

ROOT_VOL_BOOL='true'
USER_HOME_BOOL='false'
LOCAL_SYS_BOOL='true'
AUTH_ATTR='Root'
if [ "$USER_MODE" -eq 1 ]; then
  ROOT_VOL_BOOL='false'
  USER_HOME_BOOL='true'
  AUTH_ATTR='None'
fi

XML_TITLE=$(xml_esc "$APP_TITLE")
XML_VER=$(xml_esc "$APP_VERSION")

TMP_OUTLINE="$(mktemp "${TMPDIR:-/tmp}/ls_dist_outline.XXXXXX")"
TMP_CHOICES="$(mktemp "${TMPDIR:-/tmp}/ls_dist_choices.XXXXXX")"
TMP_PKGREFS="$(mktemp "${TMPDIR:-/tmp}/ls_dist_pkgrefs.XXXXXX")"
TMP_CHG="$(mktemp "${TMPDIR:-/tmp}/ls_choices_plist.XXXXXX")"
trap 'rm -f "$TMP_OUTLINE" "$TMP_CHOICES" "$TMP_PKGREFS" "$TMP_CHG"' EXIT INT TERM

# ## add_choice_change
# Appends a ChoiceChangesXML dict entry enabling unattended CLI selection overrides.
add_choice_change() {
  _cid="$1"
  _sel="$2"
  cat << EOF_CC >> "$TMP_CHG"
  <dict>
    <key>attributeSetting</key>
    <integer>${_sel}</integer>
    <key>choiceAttribute</key>
    <string>selected</string>
    <key>choiceIdentifier</key>
    <string>${_cid}</string>
  </dict>
EOF_CC
}

if [ "$ONLINE_REMOTE_PKGS" -eq 1 ]; then
  # Online Mode B: Native Apple Distribution.xml remote <pkg-ref> HTTPS streaming
  printf '    <line choice="choice_bootstrap"/>\n' >> "$TMP_OUTLINE"
  cat << EOF_CB >> "$TMP_CHOICES"
  <choice id="choice_bootstrap" visible="true" enabled="false" selected="true" title="${XML_TITLE} Bootstrap Orchestrator" description="Lightweight LibScript orchestrator and service configuration.">
    <pkg-ref id="${BUNDLE_ID}.bootstrap"/>
  </choice>
EOF_CB
  printf '  <pkg-ref id="%s.bootstrap" version="%s" installKBytes="64" auth="%s">#bootstrap.pkg</pkg-ref>\n' "$BUNDLE_ID" "$XML_VER" "$AUTH_ATTR" >> "$TMP_PKGREFS"
  add_choice_change 'choice_bootstrap' 1

  REGISTRY_PATH="${SCRIPT_DIR}/pkg_receipt_registry.json"
  _chained=$(jq -r '.chained_packages[]? | (.id // (.component | split("/") | last))' "$PKG_JSON" 2>/dev/null || true)
  if [ -z "$_chained" ]; then
    _chained=$(jq -r '.features[]?.id // empty' "$PKG_JSON" 2>/dev/null || true)
  fi
  [ -z "$_chained" ] && _chained='python nodejs'
  for _c in $_chained; do
    _csafe=$(printf '%s' "$_c" | tr -c 'a-zA-Z0-9_-' '-')
    _cid="choice_${_csafe}"
    _cpid="org.libscript.component.${_csafe}"
    _ctitle="$_c"
    if [ -f "$REGISTRY_PATH" ]; then
      _cpid=$(jq -r --arg k "$_c" '.components[$k].pkg_identifier // ("org.libscript.component." + $k)' "$REGISTRY_PATH")
      _ctitle=$(jq -r --arg k "$_c" '.components[$k].title // $k' "$REGISTRY_PATH")
    fi
    _xctitle=$(xml_esc "$_ctitle")
    printf '    <line choice="%s"/>\n' "$_cid" >> "$TMP_OUTLINE"
    cat << EOF_CR >> "$TMP_CHOICES"
  <choice id="${_cid}" visible="true" selected="my.target.receiptForIdentifier('${_cpid}') == null" title="${_xctitle}" description="Streams and installs ${_xctitle} on demand over HTTPS if not already installed.">
    <pkg-ref id="${_cpid}"/>
  </choice>
EOF_CR
    printf '  <pkg-ref id="%s" version="%s" installKBytes="20480" archiveKBytes="8192" auth="%s">%s/libscript-%s-%s-online.pkg</pkg-ref>\n' \
      "$_cpid" "$XML_VER" "$AUTH_ATTR" "$PKG_BASE_URL" "$_csafe" "$XML_VER" >> "$TMP_PKGREFS"
    add_choice_change "$_cid" 1
  done
elif [ "$VARIANT" = 'offline' ]; then
  # Offline Air-Gapped Mode: 4 sub-packages mirroring MSI DiskId 1-4
  for _bucket in engine runtimes databases codebase; do
    _btitle='LibScript Core Engine &amp; Stack Hooks'
    _bdesc='Core autonomous POSIX orchestration engine, service wrappers, and offline manifest.'
    _benabled='false'
    case "$_bucket" in
      runtimes)
        _btitle='Air-Gapped Language Runtimes &amp; Web Servers'
        _bdesc='Pre-verified macOS Python, Node.js, and HTTP ingress archives.'
        _benabled='true'
        ;;
      databases)
        _btitle='Air-Gapped Database &amp; Search Engines'
        _bdesc='Pre-verified macOS relational, document, cache, and search engine archives.'
        _benabled='true'
        ;;
      codebase)
        _btitle="${XML_TITLE} Application Codebase &amp; Wheels"
        _bdesc='Pre-verified application release archive, Python wheels, and frontend assets.'
        _benabled='false'
        ;;
    esac
    printf '    <line choice="choice_%s"/>\n' "$_bucket" >> "$TMP_OUTLINE"
    cat << EOF_CO >> "$TMP_CHOICES"
  <choice id="choice_${_bucket}" visible="true" enabled="${_benabled}" selected="true" title="${_btitle}" description="${_bdesc}">
    <pkg-ref id="${BUNDLE_ID}.${_bucket}"/>
  </choice>
EOF_CO
    printf '  <pkg-ref id="%s.%s" version="%s" installKBytes="4096" auth="%s">#%s.pkg</pkg-ref>\n' \
      "$BUNDLE_ID" "$_bucket" "$XML_VER" "$AUTH_ATTR" "$_bucket" >> "$TMP_PKGREFS"
    add_choice_change "choice_${_bucket}" 1
  done
else
  # Online Mode A (Default): Self-contained lightweight engine + customizable feature choices
  printf '    <line choice="choice_engine"/>\n' >> "$TMP_OUTLINE"
  cat << EOF_CE >> "$TMP_CHOICES"
  <choice id="choice_engine" visible="true" enabled="false" selected="true" title="${XML_TITLE} Core Engine" description="Installs the self-contained LibScript orchestration engine, launchd services, and stack configuration.">
    <pkg-ref id="${BUNDLE_ID}.engine"/>
  </choice>
EOF_CE
  printf '  <pkg-ref id="%s.engine" version="%s" installKBytes="4096" auth="%s">#engine.pkg</pkg-ref>\n' \
    "$BUNDLE_ID" "$XML_VER" "$AUTH_ATTR" >> "$TMP_PKGREFS"
  add_choice_change 'choice_engine' 1

  _feat_cnt=$(jq -r '.features // [] | length' "$PKG_JSON" 2>/dev/null || printf '0')
  _fi=0
  while [ "$_fi" -lt "$_feat_cnt" ]; do
    _fid=$(jq -r ".features[$_fi].id" "$PKG_JSON" | tr -c 'a-zA-Z0-9_-' '_')
    _ftitle=$(xml_esc "$(jq -r ".features[$_fi].title // .features[$_fi].id" "$PKG_JSON")")
    _fdesc=$(xml_esc "$(jq -r ".features[$_fi].description // \"\"" "$PKG_JSON")")
    _fdef=$(jq -r "if .features[$_fi].default == false then \"false\" else \"true\" end" "$PKG_JSON")
    _fmand=$(jq -r "if .features[$_fi].mandatory == true then \"false\" else \"true\" end" "$PKG_JSON")
    _fsel_int=1
    [ "$_fdef" = 'false' ] && _fsel_int=0
    printf '    <line choice="choice_feat_%s"/>\n' "$_fid" >> "$TMP_OUTLINE"
    cat << EOF_CF >> "$TMP_CHOICES"
  <choice id="choice_feat_${_fid}" visible="true" enabled="${_fmand}" selected="${_fdef}" title="${_ftitle}" description="${_fdesc}">
    <pkg-ref id="${BUNDLE_ID}.engine"/>
  </choice>
EOF_CF
    add_choice_change "choice_feat_${_fid}" "$_fsel_int"
    _fi=$((_fi + 1))
  done
fi

MIN_FREE_MB=512
[ "$VARIANT" = 'offline' ] && MIN_FREE_MB=2048

{
  cat << EOF_HEAD
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
  <title>${XML_TITLE} (${XML_VER})</title>
  <options customize="allow" require-scripts="true" rootVolumeOnly="${ROOT_VOL_BOOL}" hostArchitectures="x86_64,arm64"/>
  <domains enable_anywhere="false" enable_currentUserHome="${USER_HOME_BOOL}" enable_localSystem="${LOCAL_SYS_BOOL}"/>
  <background file="installer_background.png" alignment="bottomleft" scaling="tofit"/>
  <background-darkAqua file="installer_background_dark.png" alignment="bottomleft" scaling="tofit"/>
  <welcome file="welcome.html" mime-type="text/html"/>
  <license file="license.html" mime-type="text/html"/>
  <conclusion file="conclusion.html" mime-type="text/html"/>
  <installation-check script="ls_installation_check();"/>
  <volume-check script="ls_volume_check();"/>
  <script><![CDATA[
function ls_installation_check() {
  if (system.compareVersions(system.version.ProductVersion, '11.0') < 0) {
    my.result.title = 'Unsupported macOS Version';
    my.result.message = '${XML_TITLE} requires macOS 11.0 (Big Sur) or later.';
    my.result.type = 'Fatal';
    return false;
  }
  return true;
}
function ls_volume_check() {
  var minBytes = ${MIN_FREE_MB} * 1024 * 1024;
  if (my.target && my.target.freeBytes && my.target.freeBytes < minBytes) {
    my.result.title = 'Insufficient Disk Space';
    my.result.message = 'At least ${MIN_FREE_MB} MB of free disk space is required on the target volume.';
    my.result.type = 'Warn';
    return true;
  }
  return true;
}
function ls_has_receipt(pkgId) {
  return (my.target && my.target.receiptForIdentifier(pkgId) != null);
}
var LS_TOPOLOGY = '${TOPOLOGY}';
function ls_should_install_local_db() {
  if (typeof system !== 'undefined' && system.env && system.env['USER_DB_STRATEGY'] === 'remote') {
    return false;
  }
  return true;
}
]]></script>
  <choices-outline>
EOF_HEAD
  cat "$TMP_OUTLINE"
  printf '  </choices-outline>\n'
  cat "$TMP_CHOICES"
  cat "$TMP_PKGREFS"
  printf '</installer-gui-script>\n'
} > "$OUT_XML"

{
  printf '<?xml version="1.0" encoding="UTF-8"?>\n'
  printf '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
  printf '<plist version="1.0">\n<array>\n'
  cat "$TMP_CHG"
  printf '</array>\n</plist>\n'
} > "$CHOICES_XML"

printf '[PASS] Generated Distribution.xml (%s, remote=%s) -> %s\n' "$VARIANT" "$ONLINE_REMOTE_PKGS" "$OUT_XML"
printf '[PASS] Generated ChoiceChangesXML -> %s\n' "$CHOICES_XML"
