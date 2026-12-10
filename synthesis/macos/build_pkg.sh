#!/bin/sh
# ## Overview
# Declarative macOS Flat Package (.pkg) builder supporting Offline Air-Gapped (4-subpackage XAR),
# Online Mode A (self-contained engine), and Online Mode B (remote <pkg-ref> HTTPS streaming),
# compiling via native pkgbuild/productbuild, cross-OS bomutils+xar, or remote macOS Vagrant.
#
# ## Usage
# ./synthesis/macos/build_pkg.sh <TARGET_DIR_OR_PACKAGING_JSON> [--out <path.pkg>] [--online|--offline|--online-remote-pkgs] [OPTIONS]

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
OUT_PKG=''
OUT_DIR="${LIBSCRIPT_ROOT_DIR}/dist/pkg"
VARIANT='online'
VARIANT_POLICY="${LIBSCRIPT_CLI_VARIANT:-${LIBSCRIPT_VARIANT:-}}"
MACOS_PKG_MGR="${LIBSCRIPT_PKG_MGR:-brew}"
ONLINE_REMOTE_PKGS=0
PKG_BASE_URL=''
CACHE_DIR=''
SOURCE_DIR=''
USER_MODE=0
BUNDLE_ID_OVR=''
APP_NAME_OVR=''
APP_VER_OVR=''
SIGN_IDENTITY="${MACOS_INSTALLER_IDENTITY:-}"
NOTARIZE_PROFILE="${MACOS_NOTARIZE_PROFILE:-}"
USE_REMOTE_MACOS=0
FAST_SMOKE="${LIBSCRIPT_FAST_SMOKE_PAYLOAD:-0}"

# ## show_help
# Displays CLI options for building declarative macOS .pkg installers.
show_help() {
  cat << EOF_HELP
Usage: $(basename "$THIS_FILE") <TARGET_DIR_OR_PACKAGING_JSON> [OPTIONS]

Options:
  --out, --output <path>       Output .pkg file path
  --out-dir <dir>              Output directory when --out is omitted (default: dist/pkg)
  --online                     Online Mode A: self-contained lightweight engine (default)
  --offline                    Offline Air-Gapped Mode: 4-subpackage flat XAR with cached archives
  --variant <online|offline>   Explicit variant selector
  --online-remote-pkgs         Online Mode B: ultra-thin Apple Distribution.xml remote <pkg-ref> HTTPS streaming
  --pkg-base-url <url>         HTTPS base URL for --online-remote-pkgs
  --cache-dir <dir>            Hydrated macOS offline cache directory
  --source-dir <dir>           Custom engine source directory override for harvesting
  --user-mode                  Build current-user / non-root relocatable package
  --elevated-mode              Build system-wide /Library package (default)
  --bundle-id <id>             Override reverse-DNS bundle identifier
  --app-name <title>           Override display title
  --app-version <ver>          Override package version
  --sign-identity <id>         Developer ID Installer identity for productsign
  --notarize-profile <prof>    xcrun notarytool keychain profile for notarization & stapling
  --use-remote-macos           Compile on vagrant/macos-14-arm64 via compile_macos_remote.sh
  --fast-smoke                 Stage compact core engine subset for rapid smoke verification
  --help, -h                   Show this help text
EOF_HELP
  exit 0
}

# ## _pkg_handle_variant_arg
# Separates delivery mode (online/offline) from variant provenance policy (libscript/distro/distro-backing).
_pkg_handle_variant_arg() {
  case "${1:-}" in
    online) VARIANT='online' ;;
    offline) VARIANT='offline'; ONLINE_REMOTE_PKGS=0 ;;
    *) VARIANT_POLICY="$1"; export LIBSCRIPT_CLI_VARIANT="$1"; export LIBSCRIPT_VARIANT="$1" ;;
  esac
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --out|--output|--out-file) OUT_PKG="$2"; shift 2 ;;
    --out=*|--output=*|--out-file=*) OUT_PKG="${1#*=}"; shift ;;
    --out-dir) OUT_DIR="$2"; shift 2 ;;
    --out-dir=*) OUT_DIR="${1#*=}"; shift ;;
    --online) VARIANT='online'; shift ;;
    --offline) VARIANT='offline'; ONLINE_REMOTE_PKGS=0; shift ;;
    --variant) _pkg_handle_variant_arg "$2"; shift 2 ;;
    --variant=*) _pkg_handle_variant_arg "${1#*=}"; shift ;;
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
    --cache-dir) CACHE_DIR="$2"; shift 2 ;;
    --cache-dir=*) CACHE_DIR="${1#*=}"; shift ;;
    --source-dir) SOURCE_DIR="$2"; shift 2 ;;
    --source-dir=*) SOURCE_DIR="${1#*=}"; shift ;;
    --user-mode) USER_MODE=1; shift ;;
    --elevated-mode) USER_MODE=0; shift ;;
    --bundle-id) BUNDLE_ID_OVR="$2"; shift 2 ;;
    --bundle-id=*) BUNDLE_ID_OVR="${1#*=}"; shift ;;
    --app-name) APP_NAME_OVR="$2"; shift 2 ;;
    --app-name=*) APP_NAME_OVR="${1#*=}"; shift ;;
    --app-version) APP_VER_OVR="$2"; shift 2 ;;
    --app-version=*) APP_VER_OVR="${1#*=}"; shift ;;
    --sign-identity) SIGN_IDENTITY="$2"; shift 2 ;;
    --sign-identity=*) SIGN_IDENTITY="${1#*=}"; shift ;;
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
REQ_LICENSES=$(jq -r 'if .branding.require_all_accepted == false then "0" else "1" end' "$PKG_JSON")
PRIMARY_PORT=$(jq -r '.services[0].port_binding // .wizard_copy.port_1_default // "8000"' "$PKG_JSON")
CHAINED_CSV=$(jq -r '([.chained_packages[]? | (.id // (.component | split("/") | last))] | join(",")) // ""' "$PKG_JSON")

_bpkg_this="$THIS_FILE"
_bpkg_dir="$SCRIPT_DIR"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/os_info.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="$_bpkg_this"
SCRIPT_DIR="$_bpkg_dir"
unset _bpkg_this _bpkg_dir || true

case "${ARCH:-arm64}" in
  x86_64|amd64) _arch_short='x64' ;;
  *) _arch_short='arm64' ;;
esac

if [ -z "$CACHE_DIR" ]; then
  CACHE_DIR="${LIBSCRIPT_CACHE_DIR:-${LIBSCRIPT_ROOT_DIR}/cache/macos-${_arch_short}}"
fi

if [ -z "$OUT_PKG" ]; then
  _mode_sfx="$VARIANT"
  [ "$ONLINE_REMOTE_PKGS" -eq 1 ] && _mode_sfx='online-remote'
  mkdir -p "$OUT_DIR"
  OUT_PKG="${OUT_DIR}/${APP_ID}-${APP_VERSION}-macos-${_arch_short}-${_mode_sfx}.pkg"
else
  case "$OUT_PKG" in *.pkg) ;; *) OUT_PKG="${OUT_PKG}.pkg" ;; esac
  mkdir -p "$(dirname "$OUT_PKG")"
fi
CHOICES_OUT="${OUT_PKG%.pkg}_choices.xml"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/ls_build_pkg_${APP_ID}.XXXXXX")"
trap 'rm -rf "${WORK_DIR:?}"' EXIT INT TERM

# 1. Synthesize or locate macOS branding & EULA resources
BRAND_DIR="${WORK_DIR}/branding"
"${SCRIPT_DIR}/synthesize_branding.sh" "$PKG_JSON" --output-dir "$BRAND_DIR" >/dev/null

# 2. Generate Distribution.xml, ChoiceChangesXML, Brewfile, and normalized directories.env
set -- "$PKG_JSON" --out-xml "${WORK_DIR}/Distribution.xml" --choices-xml "$CHOICES_OUT" --stage-dir "$WORK_DIR" --variant "$VARIANT" --pkg-mgr "$MACOS_PKG_MGR" --app-name "$APP_TITLE" --app-version "$APP_VERSION"
if [ -n "$VARIANT_POLICY" ] && [ "$VARIANT_POLICY" != 'libscript' ]; then
  set -- "$@" --variant "$VARIANT_POLICY"
  [ "$VARIANT" = 'offline' ] && set -- "$@" --offline
fi
[ "$ONLINE_REMOTE_PKGS" -eq 1 ] && set -- "$@" --online-remote-pkgs
[ -n "$PKG_BASE_URL" ] && set -- "$@" --pkg-base-url "$PKG_BASE_URL"
[ -n "$BUNDLE_ID_OVR" ] && set -- "$@" --bundle-id "$BUNDLE_ID_OVR"
[ "$USER_MODE" -eq 1 ] && set -- "$@" --user-mode
"${SCRIPT_DIR}/template_pkg.sh" "$@"

# Read normalized directories without eval
BUNDLE_ID="org.libscript.pkg.${APP_ID}"
MACOS_APP_DIR="/Library/LibScript/${APP_ID}"
MACOS_DATA_DIR="/Library/Application Support/${APP_ID}/data"
MACOS_LOGS_DIR="/Library/Logs/${APP_ID}"
MACOS_BACKUPS_DIR="/Library/Application Support/${APP_ID}/backups"
while IFS='=' read -r _dk _dv; do
  _dv_clean=$(printf '%s' "$_dv" | sed "s/^'//; s/'$//")
  case "$_dk" in
    BUNDLE_ID) BUNDLE_ID="$_dv_clean" ;;
    MACOS_APP_DIR) MACOS_APP_DIR="$_dv_clean" ;;
    MACOS_DATA_DIR) MACOS_DATA_DIR="$_dv_clean" ;;
    MACOS_LOGS_DIR) MACOS_LOGS_DIR="$_dv_clean" ;;
    MACOS_BACKUPS_DIR) MACOS_BACKUPS_DIR="$_dv_clean" ;;
  esac
done < "${WORK_DIR}/directories.env"

ENGINE_DEST="/Library/Application Support/${APP_ID}/libscript"
[ "$USER_MODE" -eq 1 ] && ENGINE_DEST="${MACOS_APP_DIR}/libscript"
REL_ENG="${ENGINE_DEST#/}"
REL_APP="${MACOS_APP_DIR#/}"

# ## generate_uninstall_command
# Emits reference-count-aware Uninstall <App>.command supporting GUI osascript prompt and CLI --yes [--purge-data].
generate_uninstall_command() {
  _u_path="$1"
  _upper_app=$(printf '%s' "$APP_ID" | tr '[:lower:]-' '[:upper:]_')
  mkdir -p "$(dirname "$_u_path")"
  cat << EOF_UNINST > "$_u_path"
#!/bin/sh
# ## Overview
# Reference-count-aware macOS uninstaller for ${APP_TITLE} (${BUNDLE_ID}).
# ## Usage
# "./Uninstall ${APP_TITLE}.command" [--yes] [--purge-data]
set -feu
AUTO_YES=0
PURGE_FLAG="\${PURGE_${_upper_app}:-}"
for _a in "\$@"; do
  case "\$_a" in
    --yes|-y) AUTO_YES=1 ;;
    --purge-data) PURGE_FLAG='--purge-data' ;;
  esac
done

if [ "\$AUTO_YES" -eq 0 ] && [ "\${COMMAND_LINE_INSTALL:-0}" != '1' ] && command -v osascript >/dev/null 2>&1; then
  _btn=\$(osascript -e 'display dialog "Uninstall ${APP_TITLE}? Choose Keep Data to preserve databases under ${MACOS_DATA_DIR}, or Purge Data to remove all state." buttons {"Cancel", "Purge Data", "Keep Data"} default button "Keep Data"' 2>/dev/null || printf 'Cancel')
  case "\$_btn" in
    *'Purge Data'*) PURGE_FLAG='--purge-data' ;;
    *'Keep Data'*) PURGE_FLAG='' ;;
    *) printf '[INFO] Uninstall cancelled.\n'; exit 0 ;;
  esac
fi

_chainer='${ENGINE_DEST}/synthesis/macos/pkg_chainer.sh'
if [ -x "\$_chainer" ]; then
  if [ -n "\$PURGE_FLAG" ]; then
    "\$_chainer" --action uninstall --app-id '${APP_ID}' --purge-data || true
  else
    "\$_chainer" --action uninstall --app-id '${APP_ID}' || true
  fi
fi

if [ "\$(id -u 2>/dev/null || printf '1')" = '0' ] && command -v pkgutil >/dev/null 2>&1; then
  for _sub in '' '.engine' '.runtimes' '.databases' '.codebase' '.bootstrap'; do
    pkgutil --forget "${BUNDLE_ID}\${_sub}" >/dev/null 2>&1 || true
  done
fi

rm -rf '${MACOS_APP_DIR}' '/etc/paths.d/libscript-${APP_ID}' 2>/dev/null || true
if [ "\$PURGE_FLAG" = '--purge-data' ]; then
  rm -rf '${MACOS_DATA_DIR}' '${MACOS_BACKUPS_DIR}' 2>/dev/null || true
else
  printf '[DATA-SAFE] Preserved ${MACOS_DATA_DIR} and ${MACOS_BACKUPS_DIR}\n'
fi
printf '[PASS] Uninstalled ${APP_TITLE}.\n'
EOF_UNINST
  chmod 0755 "$_u_path"
}

# ## generate_lifecycle_scripts
# Writes headless-safe, EULA-guarded, secret-scrubbing preinstall and postinstall scripts into $1.
generate_lifecycle_scripts() {
  _sdir="$1"
  _prop_offline='0'
  [ "$VARIANT" = 'offline' ] && _prop_offline='1'
  mkdir -p "$_sdir"

  cat << EOF_PRE > "${_sdir}/preinstall"
#!/bin/sh
# ## Overview
# Preinstall validation hook for ${APP_TITLE} (${BUNDLE_ID}).
# Enforces unattended AGREE_ALL_LICENSES=1 guard, TCP port policy, and offline/online environment setup.
# ## Usage
# Invoked automatically by macOS installd (\$3 = target mountpoint).
set -feu
TARGET_VOL="\${3:-/}"
PROP_OFFLINE='${_prop_offline}'
PROP_REMOTE='${ONLINE_REMOTE_PKGS}'
REQUIRE_ALL_ACCEPTED='${REQ_LICENSES}'

# Load pre-seeded configuration file without eval if present
for _seed in "/Library/Application Support/${APP_ID}/seed.env" "/tmp/libscript_${APP_ID}_seed.env"; do
  if [ -f "\$_seed" ]; then
    while IFS='=' read -r _k _v || [ -n "\$_k" ]; do
      case "\$_k" in ''|'#'*) continue ;; esac
      case "\$_k" in
        AGREE_ALL_LICENSES) AGREE_ALL_LICENSES="\$_v" ;;
        PORT_CONFLICT_POLICY) PORT_CONFLICT_POLICY="\$_v" ;;
        USER_DB_STRATEGY) export USER_DB_STRATEGY="\$_v" ;;
      esac
    done < "\$_seed"
  fi
done

# Unattended EULA acceptance guard (matches MSI CheckUnattendedLicenseAgreement)
if [ "\$REQUIRE_ALL_ACCEPTED" = '1' ] && [ "\${COMMAND_LINE_INSTALL:-0}" = '1' ]; then
  if [ "\${AGREE_ALL_LICENSES:-0}" != '1' ]; then
    printf '[ERROR] Unattended CLI install requires AGREE_ALL_LICENSES=1 (via environment or /tmp/libscript_${APP_ID}_seed.env) to accept bundled component EULAs.\n' >&2
    exit 64
  fi
fi

# TCP port conflict check when PORT_CONFLICT_POLICY=fail
if [ "\${PORT_CONFLICT_POLICY:-warn}" = 'fail' ] && command -v lsof >/dev/null 2>&1; then
  if lsof -nP -iTCP:'${PRIMARY_PORT}' -sTCP:LISTEN >/dev/null 2>&1; then
    printf '[ERROR] TCP port ${PRIMARY_PORT} is already in use and PORT_CONFLICT_POLICY=fail.\n' >&2
    exit 65
  fi
fi

# Online Mode A reachability advisory (skipped in offline air-gapped mode)
if [ "\$PROP_OFFLINE" = '0' ] && [ "\$PROP_REMOTE" = '0' ] && [ "\${LIBSCRIPT_SKIP_NET_CHECK:-0}" != '1' ]; then
  if [ -f "\${TARGET_VOL%/}/${REL_ENG}/engine/common/pkg_mgr.sh" ]; then
    SCRIPT_NAME="\${TARGET_VOL%/}/${REL_ENG}/engine/common/pkg_mgr.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "\$SCRIPT_NAME"
    libscript_fetch_stdout 'https://github.com' >/dev/null 2>&1 || printf '[WARN] Outbound HTTPS check failed; check HTTPS_PROXY if behind a corporate proxy.\n' >&2
  fi
fi

mkdir -p "\${TARGET_VOL%/}${MACOS_DATA_DIR}" "\${TARGET_VOL%/}${MACOS_LOGS_DIR}" "\${TARGET_VOL%/}${MACOS_BACKUPS_DIR}" 2>/dev/null || true
exit 0
EOF_PRE
  chmod 0755 "${_sdir}/preinstall"

  cat << EOF_POST > "${_sdir}/postinstall"
#!/bin/sh
# ## Overview
# Postinstall orchestration hook for ${APP_TITLE} (${BUNDLE_ID}).
# Loads seed configuration, enforces offline air-gapped guards, runs pkg_chainer & sql_provisioner,
# suppresses osascript when headless, and scrubs credentials from install.log (0600).
# ## Usage
# Invoked automatically by macOS installd (\$3 = target mountpoint).
set -feu
TARGET_VOL="\${3:-/}"
PROP_OFFLINE='${_prop_offline}'
LOG_DIR="\${TARGET_VOL%/}${MACOS_LOGS_DIR}"
mkdir -p "\$LOG_DIR" 2>/dev/null || true
INSTALL_LOG="\${LOG_DIR}/install.log"
: > "\$INSTALL_LOG"
chmod 0600 "\$INSTALL_LOG" 2>/dev/null || true

USER_DB_STRATEGY="\${USER_DB_STRATEGY:-local}"
DB_URL=''
PORT_1='${PRIMARY_PORT}'
LAUNCH_PORTAL='1'

for _seed in "/Library/Application Support/${APP_ID}/seed.env" "/tmp/libscript_${APP_ID}_seed.env"; do
  if [ -f "\$_seed" ]; then
    while IFS='=' read -r _k _v || [ -n "\$_k" ]; do
      case "\$_k" in ''|'#'*) continue ;; esac
      case "\$_k" in
        *PASSWORD*|*SECRET*|*TOKEN*|*KEY*)
          printf '[SEED] %s=********\n' "\$_k" >> "\$INSTALL_LOG"
          ;;
        *)
          printf '[SEED] %s=%s\n' "\$_k" "\$_v" >> "\$INSTALL_LOG"
          ;;
      esac
      case "\$_k" in
        USER_DB_STRATEGY) USER_DB_STRATEGY="\$_v" ;;
        DB_URL) DB_URL="\$_v" ;;
        PORT_1) PORT_1="\$_v" ;;
        LAUNCH_PORTAL) LAUNCH_PORTAL="\$_v" ;;
      esac
    done < "\$_seed"
  fi
done
export USER_DB_STRATEGY

if [ "\$PROP_OFFLINE" = '1' ]; then
  PROP_OFFLINE=1
  LIBSCRIPT_OFFLINE=1
  LIBSCRIPT_FORCE_OFFLINE=1
  PIP_NO_INDEX=1
  PIP_FIND_LINKS="\${TARGET_VOL%/}/${REL_ENG}/cache/wheels"
  npm_config_offline='true'
  export PROP_OFFLINE LIBSCRIPT_OFFLINE LIBSCRIPT_FORCE_OFFLINE PIP_NO_INDEX PIP_FIND_LINKS npm_config_offline
  printf '[OFFLINE] Air-gapped enforcement enabled (PROP_OFFLINE=1, LIBSCRIPT_FORCE_OFFLINE=1, PIP_NO_INDEX=1).\n' >> "\$INSTALL_LOG"
fi

ENG_ROOT="\${TARGET_VOL%/}/${REL_ENG}"
CHAINED_PKGS='${CHAINED_CSV}'
if [ -n "\$CHAINED_PKGS" ] && [ -x "\${ENG_ROOT}/synthesis/macos/pkg_chainer.sh" ]; then
  if [ "\$TARGET_VOL" = '/' ] && [ "\$(id -u 2>/dev/null || printf '1')" = '0' ]; then
    "\${ENG_ROOT}/synthesis/macos/pkg_chainer.sh" --action install --app-id '${APP_ID}' --packages "\$CHAINED_PKGS" --variant '${VARIANT_POLICY}' --pkg-mgr '${MACOS_PKG_MGR}' >> "\$INSTALL_LOG" 2>&1 || true
  fi
fi

if [ -x "\${ENG_ROOT}/synthesis/macos/sql_provisioner.sh" ]; then
  LIBSCRIPT_SKIP_DAEMON_EXEC=1 "\${ENG_ROOT}/synthesis/macos/sql_provisioner.sh" \
    --action provision --app-id '${APP_ID}' --strategy "\$USER_DB_STRATEGY" --db-url "\$DB_URL" >> "\$INSTALL_LOG" 2>&1 || true
fi

if [ "\$LAUNCH_PORTAL" = '1' ] && [ "\${COMMAND_LINE_INSTALL:-0}" != '1' ] && [ -x "\${ENG_ROOT}/synthesis/macos/launch_browser_macos.sh" ]; then
  "\${ENG_ROOT}/synthesis/macos/launch_browser_macos.sh" --app-title '${APP_TITLE}' --url "http://localhost:\${PORT_1}/" >> "\$INSTALL_LOG" 2>&1 || true
fi

# Final pass ensuring any stray credential patterns are scrubbed from install.log
sed -e 's/PASSWORD=[^[:space:]]*/PASSWORD=********/g' -e 's/SECRET=[^[:space:]]*/SECRET=********/g' -e 's/TOKEN=[^[:space:]]*/TOKEN=********/g' -e 's/API_KEY=[^[:space:]]*/API_KEY=********/g' "\$INSTALL_LOG" > "\${INSTALL_LOG}.clean" && mv "\${INSTALL_LOG}.clean" "\$INSTALL_LOG"
chmod 0600 "\$INSTALL_LOG" 2>/dev/null || true
exit 0
EOF_POST
  chmod 0755 "${_sdir}/postinstall"
}

# 3. Stage payload sub-package tree(s)
SUBPKGS_STAGE="${WORK_DIR}/subpkgs_stage"
mkdir -p "$SUBPKGS_STAGE"

# Create compact smoke source if --fast-smoke is requested and no explicit --source-dir was passed
HARVEST_SRC="$SOURCE_DIR"
if [ "$FAST_SMOKE" = '1' ] && [ -z "$HARVEST_SRC" ]; then
  HARVEST_SRC="${WORK_DIR}/smoke_engine"
  mkdir -p "${HARVEST_SRC}/engine/common" "${HARVEST_SRC}/engine/hooks/databases" "${HARVEST_SRC}/engine/hooks/web-servers" "${HARVEST_SRC}/synthesis/macos"
  cp -f "${LIBSCRIPT_ROOT_DIR}/libscript.sh" "${HARVEST_SRC}/libscript.sh"
  for _ef in pkg_mgr.sh log.sh os_info.sh priv.sh service_install.sh extract.sh; do
    [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/${_ef}" ] && cp -f "${LIBSCRIPT_ROOT_DIR}/engine/common/${_ef}" "${HARVEST_SRC}/engine/common/${_ef}"
  done
  cp -f "${LIBSCRIPT_ROOT_DIR}/engine/hooks/databases/provision_logical_db.sh" "${HARVEST_SRC}/engine/hooks/databases/" 2>/dev/null || true
  cp -f "${LIBSCRIPT_ROOT_DIR}/engine/hooks/web-servers/provision_logical_vhost.sh" "${HARVEST_SRC}/engine/hooks/web-servers/" 2>/dev/null || true
  for _mf in pkg_chainer.sh sql_provisioner.sh pkg_receipt_registry.json launch_browser_macos.sh; do
    [ -f "${SCRIPT_DIR}/${_mf}" ] && cp -f "${SCRIPT_DIR}/${_mf}" "${HARVEST_SRC}/synthesis/macos/${_mf}"
  done
fi

# ## populate_engine_extras
# Stages stack packaging.json, /etc/paths.d entry, CLI launcher, and Uninstall.command into an engine root.
populate_engine_extras() {
  _eroot="$1"
  mkdir -p "${_eroot}/${REL_APP}/bin" "${_eroot}/${REL_ENG}"
  cp -f "$PKG_JSON" "${_eroot}/${REL_APP}/packaging.json"
  cat << EOF_CLI > "${_eroot}/${REL_APP}/bin/${APP_ID}-cli"
#!/bin/sh
# ## Overview
# Stack CLI wrapper for ${APP_TITLE}.
# ## Usage
# ${MACOS_APP_DIR}/bin/${APP_ID}-cli [args...]
set -feu
exec '${ENGINE_DEST}/libscript.sh' "\$@"
EOF_CLI
  chmod 0755 "${_eroot}/${REL_APP}/bin/${APP_ID}-cli"
  cp -f "${_eroot}/${REL_APP}/bin/${APP_ID}-cli" "${_eroot}/${REL_APP}/bin/${APP_ID}-cli.command"
  generate_uninstall_command "${_eroot}/${REL_APP}/Uninstall ${APP_TITLE}.command"
  if [ -f "${WORK_DIR}/Brewfile" ]; then
    cp -f "${WORK_DIR}/Brewfile" "${_eroot}/${REL_APP}/Brewfile"
  fi
  if [ -f "${WORK_DIR}/MacPortsfile" ]; then
    cp -f "${WORK_DIR}/MacPortsfile" "${_eroot}/${REL_APP}/MacPortsfile"
  fi
  if [ -f "${WORK_DIR}/distro_variant_manifest.json" ]; then
    cp -f "${WORK_DIR}/distro_variant_manifest.json" "${_eroot}/${REL_APP}/distro_variant_manifest.json"
  fi
  if [ "$USER_MODE" -eq 0 ]; then
    mkdir -p "${_eroot}/etc/paths.d"
    printf '%s/bin\n' "$MACOS_APP_DIR" > "${_eroot}/etc/paths.d/libscript-${APP_ID}"
  fi
}

SUBPKG_NAMES=''
if [ "$ONLINE_REMOTE_PKGS" -eq 1 ]; then
  # Online Mode B: ultra-thin bootstrap subpackage (~50 KB)
  SUBPKG_NAMES='bootstrap'
  mkdir -p "${SUBPKGS_STAGE}/bootstrap/root/${REL_ENG}/synthesis/macos" "${SUBPKGS_STAGE}/bootstrap/scripts"
  for _mf in pkg_chainer.sh sql_provisioner.sh pkg_receipt_registry.json; do
    [ -f "${SCRIPT_DIR}/${_mf}" ] && cp -f "${SCRIPT_DIR}/${_mf}" "${SUBPKGS_STAGE}/bootstrap/root/${REL_ENG}/synthesis/macos/${_mf}"
  done
  populate_engine_extras "${SUBPKGS_STAGE}/bootstrap/root"
  generate_lifecycle_scripts "${SUBPKGS_STAGE}/bootstrap/scripts"
elif [ "$VARIANT" = 'offline' ]; then
  # Offline Air-Gapped Mode: 4 sub-packages (engine, runtimes, databases, codebase)
  SUBPKG_NAMES='engine runtimes databases codebase'
  SPLIT_TMP="${WORK_DIR}/split"
  set -- --pkg-split-dir "$SPLIT_TMP"
  [ -n "$HARVEST_SRC" ] && set -- "$@" --source-dir "$HARVEST_SRC"
  [ -d "$CACHE_DIR" ] && set -- "$@" --include-cache "$CACHE_DIR"
  "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/harvest_payload.sh" "$@" >/dev/null

  for _b in $SUBPKG_NAMES; do
    mkdir -p "${SUBPKGS_STAGE}/${_b}/root/${REL_ENG}" "${SUBPKGS_STAGE}/${_b}/scripts"
    if [ -d "${SPLIT_TMP}/${_b}" ]; then
      cp -Rf "${SPLIT_TMP}/${_b}"/. "${SUBPKGS_STAGE}/${_b}/root/${REL_ENG}/" 2>/dev/null || true
    fi
    # Ensure non-empty payload directory so pkgbuild/mkbom always has at least 1 file
    printf 'subpackage=%s\nvariant=offline\n' "$_b" > "${SUBPKGS_STAGE}/${_b}/root/${REL_ENG}/.pkg_part_${_b}"
  done
  populate_engine_extras "${SUBPKGS_STAGE}/engine/root"
  generate_lifecycle_scripts "${SUBPKGS_STAGE}/engine/scripts"
  for _b_noop in runtimes databases codebase; do
    printf '#!/bin/sh\n# ## Overview\n# Subpackage %s postinstall marker.\n# ## Usage\n# Internal.\nexit 0\n' "$_b_noop" > "${SUBPKGS_STAGE}/${_b_noop}/scripts/postinstall"
    chmod 0755 "${SUBPKGS_STAGE}/${_b_noop}/scripts/postinstall"
  done
else
  # Online Mode A (default): self-contained lightweight engine
  SUBPKG_NAMES='engine'
  mkdir -p "${SUBPKGS_STAGE}/engine/root/${REL_ENG}" "${SUBPKGS_STAGE}/engine/scripts"
  set -- --output-dir "${SUBPKGS_STAGE}/engine/root/${REL_ENG}"
  [ -n "$HARVEST_SRC" ] && set -- "$@" --source-dir "$HARVEST_SRC"
  "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/harvest_payload.sh" "$@" >/dev/null
  populate_engine_extras "${SUBPKGS_STAGE}/engine/root"
  generate_lifecycle_scripts "${SUBPKGS_STAGE}/engine/scripts"
fi

# Stage product Resources/
RES_STAGE="${WORK_DIR}/Resources"
mkdir -p "${RES_STAGE}/en.lproj"
for _rf in installer_background.png installer_background_dark.png welcome.html license.html license.rtf conclusion.html; do
  [ -f "${BRAND_DIR}/${_rf}" ] && cp -f "${BRAND_DIR}/${_rf}" "${RES_STAGE}/${_rf}"
  [ -f "${BRAND_DIR}/Resources/en.lproj/${_rf}" ] && cp -f "${BRAND_DIR}/Resources/en.lproj/${_rf}" "${RES_STAGE}/en.lproj/${_rf}"
done
if [ -f "${WORK_DIR}/Brewfile" ]; then
  cp -f "${WORK_DIR}/Brewfile" "${RES_STAGE}/Brewfile"
  cp -f "${WORK_DIR}/Brewfile" "${OUT_PKG%.pkg}.Brewfile"
  cp -f "${WORK_DIR}/Brewfile" "$(dirname -- "$OUT_PKG")/Brewfile"
fi
if [ -f "${WORK_DIR}/distro_variant_manifest.json" ]; then
  cp -f "${WORK_DIR}/distro_variant_manifest.json" "${RES_STAGE}/distro_variant_manifest.json"
  cp -f "${WORK_DIR}/distro_variant_manifest.json" "$(dirname -- "$OUT_PKG")/distro_variant_manifest.json"
fi

# 4. Compile final flat Product .pkg via remote macOS, native productbuild, or cross-OS bomutils+xar
if [ "$USE_REMOTE_MACOS" -eq 1 ]; then
  "${SCRIPT_DIR}/compile_macos_remote.sh" --format pkg --stage-dir "$WORK_DIR" --out "$OUT_PKG"
elif [ "${LIBSCRIPT_FORCE_CROSS_PKG:-0}" != '1' ] && command -v pkgbuild >/dev/null 2>&1 && command -v productbuild >/dev/null 2>&1; then
  BUILT_SUBPKGS="${WORK_DIR}/built_subpkgs"
  mkdir -p "$BUILT_SUBPKGS"
  for _sp in $SUBPKG_NAMES; do
    if command -v xattr >/dev/null 2>&1; then
      xattr -cr "${SUBPKGS_STAGE}/${_sp}/root" 2>/dev/null || true
    fi
    COPYFILE_DISABLE=1 pkgbuild \
      --root "${SUBPKGS_STAGE}/${_sp}/root" \
      --scripts "${SUBPKGS_STAGE}/${_sp}/scripts" \
      --identifier "${BUNDLE_ID}.${_sp}" \
      --version "$APP_VERSION" \
      --install-location '/' \
      "${BUILT_SUBPKGS}/${_sp}.pkg" >/dev/null
  done
  UNSIGNED_OUT="$OUT_PKG"
  [ -n "$SIGN_IDENTITY" ] && UNSIGNED_OUT="${WORK_DIR}/unsigned_product.pkg"
  productbuild \
    --distribution "${WORK_DIR}/Distribution.xml" \
    --resources "$RES_STAGE" \
    --package-path "$BUILT_SUBPKGS" \
    "$UNSIGNED_OUT" >/dev/null
  if [ -n "$SIGN_IDENTITY" ] && command -v productsign >/dev/null 2>&1; then
    productsign --sign "$SIGN_IDENTITY" "$UNSIGNED_OUT" "$OUT_PKG" >/dev/null
  elif [ "$UNSIGNED_OUT" != "$OUT_PKG" ]; then
    mv -f "$UNSIGNED_OUT" "$OUT_PKG"
  fi
  if [ -n "$NOTARIZE_PROFILE" ] && command -v xcrun >/dev/null 2>&1; then
    xcrun notarytool submit "$OUT_PKG" --keychain-profile "$NOTARIZE_PROFILE" --wait
    xcrun stapler staple "$OUT_PKG"
  fi
else
  # Cross-OS flat-package compilation via _lib/toolchains/bomutils + _lib/toolchains/xar
  if ! command -v mkbom >/dev/null 2>&1; then
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install bomutils latest >/dev/null 2>&1 || true
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/bomutils/env.sh" ]; then
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/bomutils/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "$SCRIPT_NAME"
    fi
  fi
  if ! command -v xar >/dev/null 2>&1; then
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install xar latest >/dev/null 2>&1 || true
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/xar/env.sh" ]; then
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/xar/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "$SCRIPT_NAME"
    fi
  fi
  FLAT_DIR="${WORK_DIR}/flat_product"
  mkdir -p "$FLAT_DIR"
  cp -f "${WORK_DIR}/Distribution.xml" "${FLAT_DIR}/Distribution"
  cp -Rf "$RES_STAGE" "${FLAT_DIR}/Resources"
  XAR_ITEMS='Distribution Resources'
  for _sp in $SUBPKG_NAMES; do
    _sp_dir="${FLAT_DIR}/${_sp}.pkg"
    mkdir -p "$_sp_dir"
    _fc=$(find "${SUBPKGS_STAGE}/${_sp}/root" | wc -l | tr -d ' ')
    _kb=$(du -sk "${SUBPKGS_STAGE}/${_sp}/root" 2>/dev/null | awk '{print ($1 > 0) ? $1 : 4}')
    cat << EOF_PI > "${_sp_dir}/PackageInfo"
<?xml version="1.0" encoding="utf-8"?>
<pkg-info overwrite-permissions="true" relocatable="false" identifier="${BUNDLE_ID}.${_sp}" postinstall-action="none" version="${APP_VERSION}" format-version="2" install-location="/" auth="root">
  <payload numberOfFiles="${_fc}" installKBytes="${_kb}"/>
  <scripts>
    <preinstall file="./preinstall"/>
    <postinstall file="./postinstall"/>
  </scripts>
</pkg-info>
EOF_PI
    mkbom "${SUBPKGS_STAGE}/${_sp}/root" "${_sp_dir}/Bom"
    (cd "${SUBPKGS_STAGE}/${_sp}/root" && find . | cpio -o -H odc 2>/dev/null | gzip -c) > "${_sp_dir}/Payload"
    (cd "${SUBPKGS_STAGE}/${_sp}/scripts" && find . | cpio -o -H odc 2>/dev/null | gzip -c) > "${_sp_dir}/Scripts"
    XAR_ITEMS="${XAR_ITEMS} ${_sp}.pkg"
  done
  _abs_out="$(cd -- "$(dirname -- "$OUT_PKG")" && pwd)/$(basename -- "$OUT_PKG")"
  # shellcheck disable=SC2086
  (cd "$FLAT_DIR" && xar --compression=none -cf "$_abs_out" $XAR_ITEMS)
fi

if [ ! -s "$OUT_PKG" ]; then
  printf '[ERROR] Failed to synthesize macOS .pkg at: %s\n' "$OUT_PKG" >&2
  exit 1
fi

printf '[PASS] Successfully built macOS .pkg (%s, remote=%s): %s\n' "$VARIANT" "$ONLINE_REMOTE_PKGS" "$OUT_PKG"
