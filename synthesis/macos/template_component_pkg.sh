#!/bin/sh
# ## Overview
# Generates the staging tree (root/, scripts/, PackageInfo, Distribution.xml, LaunchDaemon plist)
# for a standalone modular LibScript macOS component .pkg installer.
#
# ## Usage
# ./synthesis/macos/template_component_pkg.sh --component <name> --version <ver> --variant <online|offline> --stage-dir <dir> [--offline-source <dir>]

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

COMPONENT=''
VERSION='1.0.0'
VARIANT='online'
STAGE_DIR=''
OFFLINE_SOURCE=''
REGISTRY_PATH="${SCRIPT_DIR}/pkg_receipt_registry.json"

# ## show_help
# Prints CLI options for standalone component .pkg template synthesis.
show_help() {
  printf 'Usage: %s --component <name> --version <ver> --variant <online|offline> --stage-dir <dir> [--offline-source <dir>]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --component) COMPONENT="$2"; shift 2 ;;
    --component=*) COMPONENT="${1#*=}"; shift ;;
    --version) VERSION="$2"; shift 2 ;;
    --version=*) VERSION="${1#*=}"; shift ;;
    --variant) VARIANT="$2"; shift 2 ;;
    --variant=*) VARIANT="${1#*=}"; shift ;;
    --stage-dir) STAGE_DIR="$2"; shift 2 ;;
    --stage-dir=*) STAGE_DIR="${1#*=}"; shift ;;
    --offline-source) OFFLINE_SOURCE="$2"; shift 2 ;;
    --offline-source=*) OFFLINE_SOURCE="${1#*=}"; shift ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

if [ -z "$COMPONENT" ] || [ -z "$STAGE_DIR" ]; then
  printf '[ERROR] --component and --stage-dir are required.\n' >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install jq latest >/dev/null 2>&1 || true
fi

PKG_ID=$(jq -r --arg c "$COMPONENT" '.components[$c].pkg_identifier // ("org.libscript.component." + $c)' "$REGISTRY_PATH")
TITLE=$(jq -r --arg c "$COMPONENT" '.components[$c].title // $c' "$REGISTRY_PATH")
XML_TITLE=$(printf '%s' "$TITLE" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g')
CATEGORY=$(jq -r --arg c "$COMPONENT" '.components[$c].category // "runtimes"' "$REGISTRY_PATH")
LAUNCHD_LABEL=$(jq -r --arg c "$COMPONENT" '.components[$c].launchd_label // empty' "$REGISTRY_PATH")
DEFAULT_PORT=$(jq -r --arg c "$COMPONENT" '.components[$c].default_port // empty' "$REGISTRY_PATH")
INSTALL_PREFIX=$(jq -r --arg c "$COMPONENT" '.components[$c].install_prefix // ("/Library/LibScript/" + $c)' "$REGISTRY_PATH")
DATA_DIR=$(jq -r --arg c "$COMPONENT" '.components[$c].data_dir // empty' "$REGISTRY_PATH")
SHARED_REF=$(jq -r --arg c "$COMPONENT" 'if .components[$c].shared_ref_counted == false then "false" else "true" end' "$REGISTRY_PATH")

REL_PREFIX="${INSTALL_PREFIX#/}"
ROOT_DIR="${STAGE_DIR}/root"
SCRIPTS_DIR="${STAGE_DIR}/scripts"
RES_DIR="${STAGE_DIR}/Resources/en.lproj"

rm -rf "$STAGE_DIR"
mkdir -p "${ROOT_DIR}/${REL_PREFIX}/bin" "${ROOT_DIR}/${REL_PREFIX}/etc" "$SCRIPTS_DIR" "$RES_DIR"

# Write component metadata receipt inside payload
jq -n \
  --arg comp "$COMPONENT" \
  --arg ver "$VERSION" \
  --arg var "$VARIANT" \
  --arg pkg_id "$PKG_ID" \
  --arg title "$TITLE" \
  --arg label "$LAUNCHD_LABEL" \
  --arg prefix "$INSTALL_PREFIX" \
  --arg data_dir "$DATA_DIR" \
  --argjson shared "$SHARED_REF" \
  '{
    component: $comp,
    version: $ver,
    variant: $var,
    pkg_identifier: $pkg_id,
    title: $title,
    launchd_label: (if $label == "" then null else $label end),
    install_prefix: $prefix,
    data_dir: (if $data_dir == "" then null else $data_dir end),
    shared_ref_counted: $shared
  }' > "${ROOT_DIR}/${REL_PREFIX}/etc/component_receipt.json"

# Stage offline cached archive(s) when --variant offline is requested
if [ "$VARIANT" = 'offline' ] && [ -n "$OFFLINE_SOURCE" ] && [ -d "$OFFLINE_SOURCE" ]; then
  mkdir -p "${ROOT_DIR}/${REL_PREFIX}/cache/${CATEGORY}"
  set +f
  for _cand in "${OFFLINE_SOURCE}/${CATEGORY}"/*"${COMPONENT}"* "${OFFLINE_SOURCE}/wheels"/*"${COMPONENT}"*; do
    if [ -f "$_cand" ]; then
      case "$_cand" in *.pruned) continue ;; esac
      cp -f "$_cand" "${ROOT_DIR}/${REL_PREFIX}/cache/${CATEGORY}/"
    fi
  done
  set -f
fi

# Create wrapper CLI script inside component bin/
cat << EOF_WRAP > "${ROOT_DIR}/${REL_PREFIX}/bin/libscript-${COMPONENT}-ctl"
#!/bin/sh
# ## Overview
# Component control wrapper for ${TITLE} (${COMPONENT} ${VERSION}).
# ## Usage
# ${INSTALL_PREFIX}/bin/libscript-${COMPONENT}-ctl [status|start|stop|version]
set -feu
_act="\${1:-version}"
case "\$_act" in
  version|--version) printf '%s %s (%s)\n' '${COMPONENT}' '${VERSION}' '${VARIANT}' ;;
  status|start|stop)
    if [ -x '/Library/LibScript/Engine/libscript.sh' ]; then
      LIBSCRIPT_INIT_SYSTEM='launchd' '/Library/LibScript/Engine/libscript.sh' "\$_act" '${COMPONENT}' '${VERSION}' || true
    else
      printf '%s\n' "\$_act"
    fi
    ;;
  *)
    printf 'Usage: %s [status|start|stop|version]\n' "\$0" >&2
    exit 1
    ;;
esac
EOF_WRAP
chmod 0755 "${ROOT_DIR}/${REL_PREFIX}/bin/libscript-${COMPONENT}-ctl"

# Emit LaunchDaemon plist if component exposes a background service
if [ -n "$LAUNCHD_LABEL" ]; then
  mkdir -p "${ROOT_DIR}/Library/LaunchDaemons"
  cat << EOF_PLIST > "${ROOT_DIR}/Library/LaunchDaemons/${LAUNCHD_LABEL}.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LAUNCHD_LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/sh</string>
    <string>-c</string>
    <string>if [ -x /Library/LibScript/Engine/libscript.sh ]; then exec /Library/LibScript/Engine/libscript.sh start ${COMPONENT} ${VERSION}; fi; exec ${INSTALL_PREFIX}/bin/libscript-${COMPONENT}-ctl status</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <false/>
  <key>WorkingDirectory</key>
  <string>${INSTALL_PREFIX}</string>
  <key>StandardOutPath</key>
  <string>/Library/Logs/LibScript/${COMPONENT}.out.log</string>
  <key>StandardErrorPath</key>
  <string>/Library/Logs/LibScript/${COMPONENT}.err.log</string>
</dict>
</plist>
EOF_PLIST
fi

# Emit idempotent preinstall script
cat << EOF_PRE > "${SCRIPTS_DIR}/preinstall"
#!/bin/sh
# ## Overview
# Preinstall hook for ${PKG_ID} (${VARIANT}).
# ## Usage
# Invoked automatically by macOS installd (\$3 = target mountpoint).
set -feu
TARGET_VOL="\${3:-/}"
COMP_VARIANT='${VARIANT}'
COMP_DATA_DIR='${DATA_DIR}'
if [ "\$COMP_VARIANT" = 'online' ] && [ "\${LIBSCRIPT_SKIP_NET_CHECK:-0}" != '1' ]; then
  if [ -f '/Library/LibScript/Engine/engine/common/pkg_mgr.sh' ]; then
    SCRIPT_NAME='/Library/LibScript/Engine/engine/common/pkg_mgr.sh'
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "\$SCRIPT_NAME"
    if ! libscript_fetch_stdout 'https://github.com' >/dev/null 2>&1; then
      printf '[WARN] Online installer could not verify HTTPS reachability; continuing with local cache fallback.\n' >&2
    fi
  fi
fi
mkdir -p "\${TARGET_VOL%/}/Library/Logs/LibScript" 2>/dev/null || true
if [ -n "\$COMP_DATA_DIR" ]; then
  mkdir -p "\${TARGET_VOL%/}\${COMP_DATA_DIR}" 2>/dev/null || true
fi
exit 0
EOF_PRE
chmod 0755 "${SCRIPTS_DIR}/preinstall"

# Emit idempotent postinstall script with ref-count registration & offline/online wiring
cat << EOF_POST > "${SCRIPTS_DIR}/postinstall"
#!/bin/sh
# ## Overview
# Postinstall hook for ${PKG_ID} (${VARIANT}) managing reference receipts and launchd registration.
# ## Usage
# Invoked automatically by macOS installd (\$3 = target mountpoint).
set -feu
TARGET_VOL="\${3:-/}"
STATE_ROOT="\${LIBSCRIPT_STATE_ROOT:-\${TARGET_VOL%/}/Library/Application Support/LibScript}"
RECEIPT_DIR="\${STATE_ROOT}/receipts/${COMPONENT}"
mkdir -p "\$RECEIPT_DIR" 2>/dev/null || true
APP_REF="\${LIBSCRIPT_CALLER_APP_ID:-standalone}"
printf 'version=%s\nvariant=%s\npkg_id=%s\nport=%s\n' '${VERSION}' '${VARIANT}' '${PKG_ID}' '${DEFAULT_PORT}' > "\${RECEIPT_DIR}/\${APP_REF}.ref"

COMP_VARIANT='${VARIANT}'
COMP_LABEL='${LAUNCHD_LABEL}'
if [ "\$COMP_VARIANT" = 'offline' ]; then
  LIBSCRIPT_OFFLINE=1
  LIBSCRIPT_FORCE_OFFLINE=1
  export LIBSCRIPT_OFFLINE LIBSCRIPT_FORCE_OFFLINE
fi

if [ "\$TARGET_VOL" = '/' ] && [ "\$(id -u 2>/dev/null || printf '1')" = '0' ]; then
  if [ -x '/Library/LibScript/Engine/libscript.sh' ]; then
    LIBSCRIPT_HOME='${INSTALL_PREFIX}' '/Library/LibScript/Engine/libscript.sh' install '${COMPONENT}' '${VERSION}' || true
    if [ -n "\$COMP_LABEL" ]; then
      LIBSCRIPT_INIT_SYSTEM='launchd' '/Library/LibScript/Engine/libscript.sh' install-service '${COMPONENT}' '${VERSION}' || true
    fi
  fi
fi
exit 0
EOF_POST
chmod 0755 "${SCRIPTS_DIR}/postinstall"

# Compute file count and install size in KiB
FILE_COUNT=$(find "$ROOT_DIR" | wc -l | tr -d ' ')
INSTALL_KB=$(du -sk "$ROOT_DIR" 2>/dev/null | awk '{print ($1 > 0) ? $1 : 4}')

cat << EOF_PKGINFO > "${STAGE_DIR}/PackageInfo"
<?xml version="1.0" encoding="utf-8"?>
<pkg-info overwrite-permissions="true" relocatable="false" identifier="${PKG_ID}" postinstall-action="none" version="${VERSION}" format-version="2" generator-version="LibScript-1.0" install-location="/" auth="root">
  <payload numberOfFiles="${FILE_COUNT}" installKBytes="${INSTALL_KB}"/>
  <bundle-version/>
  <upgrade-bundle/>
  <update-bundle/>
  <atomic-update-bundle/>
  <strict-identifier/>
  <relocate/>
  <scripts>
    <preinstall file="./preinstall"/>
    <postinstall file="./postinstall"/>
  </scripts>
</pkg-info>
EOF_PKGINFO

cat << EOF_DIST > "${STAGE_DIR}/Distribution.xml"
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
  <title>${XML_TITLE} (${VERSION})</title>
  <options customize="allow" require-scripts="true" rootVolumeOnly="true" hostArchitectures="x86_64,arm64"/>
  <domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>
  <choices-outline>
    <line choice="choice_${COMPONENT}"/>
  </choices-outline>
  <choice id="choice_${COMPONENT}" visible="true" title="${XML_TITLE}" description="Installs ${XML_TITLE} (${VARIANT} variant) into ${INSTALL_PREFIX}.">
    <pkg-ref id="${PKG_ID}"/>
  </choice>
  <pkg-ref id="${PKG_ID}" version="${VERSION}" installKBytes="${INSTALL_KB}" auth="Root">#${COMPONENT}-inner.pkg</pkg-ref>
</installer-gui-script>
EOF_DIST

printf '[PASS] Staged standalone component .pkg tree for %s (%s, %s) at %s\n' "$COMPONENT" "$VERSION" "$VARIANT" "$STAGE_DIR"
