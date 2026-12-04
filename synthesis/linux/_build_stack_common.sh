#!/bin/sh
# ## Overview
# Unified declarative stack, multi-package, 4-way offline split, remote-repo streaming,
# and meta-package builder engine shared by `build_deb.sh`, `build_rpm.sh`, and `build_apk.sh`.
#
# ## Usage
# ./synthesis/linux/_build_stack_common.sh --format <deb|rpm|apk> <TARGET_DIR_OR_PACKAGING_JSON> [OPTIONS]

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

# Source os_info.sh and variant_resolver.sh safely without invoking raw uname
_sv_this="$THIS_FILE"; _sv_dir="$SCRIPT_DIR"; _sv_st="$STACK"
for _bsc_lib in 'engine/common/os_info.sh' 'engine/common/variant_resolver.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_bsc_lib}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "$SCRIPT_NAME"
done
unset SCRIPT_NAME _bsc_lib || true
THIS_FILE="$_sv_this"; SCRIPT_DIR="$_sv_dir"; STACK="$_sv_st"
export STACK

FMT='deb'
TARGET_SPEC=''
OUT_PKG=''
OUT_DIR=''
VARIANT='online'
ONLINE_REMOTE_REPO=0
REPO_BASE_URL=''
CACHE_DIR=''
SOURCE_DIR=''
APP_PAYLOAD_DIR=''
USER_MODE=0
APP_NAME_OVR=''
APP_VER_OVR=''
ARCH_OVR=''
GPG_KEY="${LINUX_GPG_KEY_ID:-}"
APK_KEY="${LINUX_APK_RSA_KEY:-}"
APK_KEY_NAME='libscript-alpine.rsa.pub'
WITH_REPO=0
MULTI_PKG='auto'
USE_REMOTE_LINUX=0
FAST_SMOKE="${LIBSCRIPT_FAST_SMOKE_PAYLOAD:-0}"
FORCE_CROSS="${LIBSCRIPT_FORCE_CROSS_LINUX_PKG:-0}"

# ## show_help
# Displays CLI options for Linux stack & meta-package builders.
show_help() {
  cat << EOF_HELP
Usage: $(basename "$THIS_FILE") --format <deb|rpm|apk> <TARGET_DIR_OR_PACKAGING_JSON> [OPTIONS]

Options:
  --out, --output <path>        Primary output .deb/.rpm/.apk file path
  --out-dir <dir>               Output directory for multi-package & meta-package sets
  --online                      Online Mode A: lightweight harvested engine (default)
  --offline                     Offline Air-Gapped Mode: 4-subpackage split (engine, runtimes, databases, codebase) + meta
  --online-remote-repo          Online Mode B: ultra-thin repository bootstrap package
  --repo-base-url <url>         HTTPS base URL for --online-remote-repo
  --cache-dir <dir>             Hydrated Linux offline cache directory
  --source-dir <dir>            Custom engine source directory override
  --app-payload-dir <dir>       Custom application codebase/service directory staged into <app>-core
  --multi-package               Emit standalone libscript-<comp> packages + custom service pkgs + <app>-meta
  --monolithic                  Emit single standalone package without sibling component packages
  --with-repo                   Automatically index output directory via synthesis/repogen
  --arch <x86_64|arm64|all>     Target CPU architecture override
  --app-name <title>            Override display title
  --app-version <ver>           Override package version
  --gpg-key <id>                GPG key ID for .deb / .rpm / repo signing
  --apk-key <pem_path>          PEM RSA private key path for .apk / APKINDEX signing
  --use-remote-linux            Compile inside Vagrant guest (debian-13 / rockylinux-10.2 / alpine-3.24)
  --force-cross                 Force ISO C11 cross-OS packer even when native tools exist
  --fast-smoke                  Stage compact core engine subset for rapid smoke verification
  --user-mode                   Build relocatable non-root /opt/libscript-user package
  --help, -h                    Show this help text
EOF_HELP
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --format) FMT="$2"; shift 2 ;;
    --format=*) FMT="${1#*=}"; shift ;;
    --out|--output|--out-file) OUT_PKG="$2"; shift 2 ;;
    --out=*|--output=*|--out-file=*) OUT_PKG="${1#*=}"; shift ;;
    --out-dir) OUT_DIR="$2"; shift 2 ;;
    --out-dir=*) OUT_DIR="${1#*=}"; shift ;;
    --online) VARIANT='online'; shift ;;
    --offline) VARIANT='offline'; ONLINE_REMOTE_REPO=0; shift ;;
    --variant)
      case "$2" in
        online|offline) VARIANT="$2"; [ "$VARIANT" = 'offline' ] && ONLINE_REMOTE_REPO=0 ;;
        *) export LIBSCRIPT_CLI_VARIANT="$2"; export LIBSCRIPT_VARIANT="$2" ;;
      esac
      shift 2
      ;;
    --variant=*)
      _vv="${1#*=}"
      case "$_vv" in
        online|offline) VARIANT="$_vv"; [ "$VARIANT" = 'offline' ] && ONLINE_REMOTE_REPO=0 ;;
        *) export LIBSCRIPT_CLI_VARIANT="$_vv"; export LIBSCRIPT_VARIANT="$_vv" ;;
      esac
      shift
      ;;
    --prefer-distro|--choose-official) export LIBSCRIPT_CLI_VARIANT='distro'; export LIBSCRIPT_VARIANT='distro'; shift ;;
    --prefer-libscript) export LIBSCRIPT_CLI_VARIANT='libscript'; export LIBSCRIPT_VARIANT='libscript'; shift ;;
    --distro-components) export LIBSCRIPT_DISTRO_COMPONENTS="$2"; shift 2 ;;
    --distro-components=*) export LIBSCRIPT_DISTRO_COMPONENTS="${1#*=}"; shift ;;
    --libscript-components) export LIBSCRIPT_LIBSCRIPT_COMPONENTS="$2"; shift 2 ;;
    --libscript-components=*) export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${1#*=}"; shift ;;
    --target-distro) export LIBSCRIPT_TARGET_DISTRO="$2"; shift 2 ;;
    --target-distro=*) export LIBSCRIPT_TARGET_DISTRO="${1#*=}"; shift ;;
    --pkg-mgr) export LIBSCRIPT_PKG_MGR="$2"; shift 2 ;;
    --pkg-mgr=*) export LIBSCRIPT_PKG_MGR="${1#*=}"; shift ;;
    --version-policy) export LIBSCRIPT_CLI_VERSION_POLICY="$2"; export LIBSCRIPT_VERSION_POLICY="$2"; shift 2 ;;
    --version-policy=*) export LIBSCRIPT_CLI_VERSION_POLICY="${1#*=}"; export LIBSCRIPT_VERSION_POLICY="${1#*=}"; shift ;;
    --strict-variant|--no-variant-fallback) export LIBSCRIPT_STRICT_VARIANT='1'; export LIBSCRIPT_CLI_VARIANT_FALLBACK='error'; shift ;;
    --online-remote-repo|--online-remote-pkgs) ONLINE_REMOTE_REPO=1; VARIANT='online'; shift ;;
    --repo-base-url|--pkg-base-url) REPO_BASE_URL="$2"; shift 2 ;;
    --repo-base-url=*|--pkg-base-url=*) REPO_BASE_URL="${1#*=}"; shift ;;
    --cache-dir) CACHE_DIR="$2"; shift 2 ;;
    --cache-dir=*) CACHE_DIR="${1#*=}"; shift ;;
    --source-dir) SOURCE_DIR="$2"; shift 2 ;;
    --source-dir=*) SOURCE_DIR="${1#*=}"; shift ;;
    --app-payload-dir) APP_PAYLOAD_DIR="$2"; shift 2 ;;
    --app-payload-dir=*) APP_PAYLOAD_DIR="${1#*=}"; shift ;;
    --multi-package|--emit-components) MULTI_PKG='1'; shift ;;
    --monolithic) MULTI_PKG='0'; shift ;;
    --with-repo) WITH_REPO=1; shift ;;
    --user-mode) USER_MODE=1; shift ;;
    --elevated-mode) USER_MODE=0; shift ;;
    --arch) ARCH_OVR="$2"; shift 2 ;;
    --arch=*) ARCH_OVR="${1#*=}"; shift ;;
    --app-name) APP_NAME_OVR="$2"; shift 2 ;;
    --app-name=*) APP_NAME_OVR="${1#*=}"; shift ;;
    --app-version) APP_VER_OVR="$2"; shift 2 ;;
    --app-version=*) APP_VER_OVR="${1#*=}"; shift ;;
    --gpg-key) GPG_KEY="$2"; shift 2 ;;
    --gpg-key=*) GPG_KEY="${1#*=}"; shift ;;
    --apk-key) APK_KEY="$2"; shift 2 ;;
    --apk-key=*) APK_KEY="${1#*=}"; shift ;;
    --apk-key-name) APK_KEY_NAME="$2"; shift 2 ;;
    --apk-key-name=*) APK_KEY_NAME="${1#*=}"; shift ;;
    --use-remote-linux) USE_REMOTE_LINUX=1; shift ;;
    --force-cross) FORCE_CROSS='1'; shift ;;
    --fast-smoke) FAST_SMOKE='1'; shift ;;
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

if [ "$TARGET_SPEC" = 'openedx' ]; then
  TARGET_SPEC="${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx"
fi

PKG_JSON="$TARGET_SPEC"
if [ -d "$TARGET_SPEC" ]; then
  if [ -f "${TARGET_SPEC}/packaging.json" ]; then
    PKG_JSON="${TARGET_SPEC}/packaging.json"
  fi
fi
if [ ! -f "$PKG_JSON" ]; then
  printf '[ERROR] packaging.json not found at: %s\n' "$PKG_JSON" >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  STACK='' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install jq latest >/dev/null 2>&1 || true
fi

RAW_ID=$(jq -r '.name // .app_id // "libscript-app"' "$PKG_JSON")
APP_ID=$(printf '%s' "$RAW_ID" | tr '[:upper:]_' '[:lower:]-' | sed 's/[^a-z0-9+.-]/-/g; s/^-*//; s/-*$//')
[ -z "$APP_ID" ] && APP_ID='libscript-app'
APP_TITLE="${APP_NAME_OVR:-$(jq -r '.title // .app_title // .name // "LibScript Deployment"' "$PKG_JSON")}"
RAW_VER="${APP_VER_OVR:-$(jq -r '.version // "1.0.0"' "$PKG_JSON")}"
CLEAN_VER=$(printf '%s' "$RAW_VER" | sed 's/^v//; s/-/./g; s/[^0-9A-Za-z.+~]/./g')
case "$CLEAN_VER" in [0-9]*) ;; *) CLEAN_VER="0.${CLEAN_VER}" ;; esac

TOPOLOGY=$(jq -r '.topology // "standalone"' "$PKG_JSON")
CHAINED_COUNT=$(jq '(.chained_packages // []) | length' "$PKG_JSON")
if [ "$MULTI_PKG" = 'auto' ]; then
  if [ "$TOPOLOGY" = 'suite_orchestrator' ] || [ "$CHAINED_COUNT" -gt 0 ]; then
    MULTI_PKG='1'
  else
    MULTI_PKG='0'
  fi
fi

EFF_ARCH="${ARCH_OVR:-${ARCH:-x86_64}}"
case "$EFF_ARCH" in
  arm64|aarch64) ARCH_SHORT='arm64'; DEB_ARCH='arm64'; RPM_ARCH='aarch64'; APK_ARCH='aarch64' ;;
  all|noarch) ARCH_SHORT='all'; DEB_ARCH='all'; RPM_ARCH='noarch'; APK_ARCH='noarch' ;;
  *) ARCH_SHORT='x64'; DEB_ARCH='amd64'; RPM_ARCH='x86_64'; APK_ARCH='x86_64' ;;
esac

if [ -z "$CACHE_DIR" ]; then
  CACHE_DIR="${LIBSCRIPT_CACHE_DIR:-${LIBSCRIPT_ROOT_DIR}/cache/linux-${ARCH_SHORT}}"
fi

[ -z "$OUT_DIR" ] && OUT_DIR="${LIBSCRIPT_ROOT_DIR}/dist/${FMT}"
if [ -n "$OUT_PKG" ]; then
  case "$OUT_PKG" in
    *."${FMT}") ;;
    *) OUT_PKG="${OUT_PKG}.${FMT}" ;;
  esac
  OUT_DIR=$(dirname -- "$OUT_PKG")
  mkdir -p "$OUT_DIR"
else
  mkdir -p "$OUT_DIR"
  _sfx="$VARIANT"
  [ "$ONLINE_REMOTE_REPO" -eq 1 ] && _sfx='online-remote'
  case "$FMT" in
    deb) OUT_PKG="${OUT_DIR}/${APP_ID}_${CLEAN_VER}-${_sfx}_${DEB_ARCH}.deb" ;;
    rpm) OUT_PKG="${OUT_DIR}/${APP_ID}-${CLEAN_VER}-1.${_sfx}.${RPM_ARCH}.rpm" ;;
    apk) OUT_PKG="${OUT_DIR}/${APP_ID}-${CLEAN_VER}-r1.${APK_ARCH}.apk" ;;
  esac
fi

if [ "$USE_REMOTE_LINUX" -eq 1 ]; then
  "${SCRIPT_DIR}/compile_linux_remote.sh" --format "$FMT" --target "$PKG_JSON" --out "$OUT_PKG" --variant "$VARIANT"
  exit 0
fi

# Generate ephemeral Alpine RSA signing keypair if none provided and openssl is available
if [ "$FMT" = 'apk' ] && [ -z "$APK_KEY" ] && command -v openssl >/dev/null 2>&1; then
  mkdir -p "${OUT_DIR}/keys"
  APK_KEY="${OUT_DIR}/keys/libscript-alpine.rsa"
  if [ ! -f "$APK_KEY" ]; then
    openssl genrsa -out "$APK_KEY" 2048 >/dev/null 2>&1 || true
    openssl rsa -in "$APK_KEY" -pubout -out "${OUT_DIR}/keys/${APK_KEY_NAME}" >/dev/null 2>&1 || true
  fi
fi

STEM_OUT="${OUT_PKG%."${FMT}"}"
PRESEED_FILE="${STEM_OUT}_preseed.cfg"
SEED_EXAMPLE="${STEM_OUT}_seed.env.example"

WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_bld_${FMT}_${APP_ID}.XXXXXX")
trap 'rm -rf "${WORK_DIR:?}"' EXIT INT TERM

# 1. Synthesize branding, DEP-5 copyright, consolidated EULA, and SPDX expression
BRAND_DIR="${WORK_DIR}/branding"
"${SCRIPT_DIR}/synthesize_branding.sh" "$PKG_JSON" --output-dir "$BRAND_DIR" --app-id "$APP_ID" --app-title "$APP_TITLE" >/dev/null
SPDX_LIC=$(cat "${BRAND_DIR}/spdx_expression.txt" 2>/dev/null || printf 'MIT')

# 2. Generate normalized directories.env, Debconf wizard, custom init units, and lifecycle hooks
TPL_STAGE="${WORK_DIR}/tpl"
set -- "$PKG_JSON" --stage-dir "$TPL_STAGE" --seed-out "$SEED_EXAMPLE" --variant "$VARIANT" --app-name "$APP_TITLE" --app-version "$CLEAN_VER"
[ "$FMT" = 'deb' ] && set -- "$@" --preseed-out "$PRESEED_FILE"
[ "$ONLINE_REMOTE_REPO" -eq 1 ] && set -- "$@" --online-remote-repo --repo-base-url "${REPO_BASE_URL:-https://releases.libscript.org/linux}"
[ "$USER_MODE" -eq 1 ] && set -- "$@" --user-mode
"${SCRIPT_DIR}/template_linux_pkg.sh" "$@"

LINUX_APP_DIR="/opt/libscript/${APP_ID}"
LINUX_CONF_DIR="/etc/libscript/${APP_ID}"
PUBLISHER='LibScript Packager'
HOMEPAGE='https://github.com/SamuelMarks/libscript'
MAINT_EMAIL='libscript@local'
SECTION='admin'
PRIORITY='optional'
RPM_GROUP='Applications/System'
RECOMMENDS_CSV=''
SUGGESTS_CSV=''
CONFLICTS_CSV=''
while IFS='=' read -r _dk _dv; do
  _dvc=$(printf '%s' "$_dv" | sed "s/^'//; s/'$//")
  case "$_dk" in
    LINUX_APP_DIR) LINUX_APP_DIR="$_dvc" ;;
    LINUX_CONF_DIR) LINUX_CONF_DIR="$_dvc" ;;
    PUBLISHER) PUBLISHER="$_dvc" ;;
    HOMEPAGE) HOMEPAGE="$_dvc" ;;
    MAINT_EMAIL) MAINT_EMAIL="$_dvc" ;;
    SECTION) SECTION="$_dvc" ;;
    PRIORITY) PRIORITY="$_dvc" ;;
    RPM_GROUP) RPM_GROUP="$_dvc" ;;
    RECOMMENDS_CSV) RECOMMENDS_CSV="$_dvc" ;;
    SUGGESTS_CSV) SUGGESTS_CSV="$_dvc" ;;
    CONFLICTS_CSV) CONFLICTS_CSV="$_dvc" ;;
  esac
done < "${TPL_STAGE}/directories.env"

MAINT_FULL="${PUBLISHER} <${MAINT_EMAIL}>"
ENGINE_DEST="${LINUX_APP_DIR}/libscript"
REL_APP="${LINUX_APP_DIR#/}"
REL_ENG="${ENGINE_DEST#/}"
REL_CONF="${LINUX_CONF_DIR#/}"

# ## invoke_pack
# Invokes _pack_archive.sh with common metadata, signing keys, and cross-packer flags.
invoke_pack() {
  set -- --format "$FMT" \
    --maintainer "$MAINT_FULL" \
    --license "$SPDX_LIC" \
    --url "$HOMEPAGE" \
    --section "$SECTION" \
    --priority "$PRIORITY" \
    --group "$RPM_GROUP" \
    "$@"
  [ -n "$GPG_KEY" ] && set -- "$@" --gpg-key "$GPG_KEY"
  [ -n "$APK_KEY" ] && [ -f "$APK_KEY" ] && set -- "$@" --apk-key "$APK_KEY" --apk-key-name "$APK_KEY_NAME"
  [ "$FORCE_CROSS" = '1' ] && set -- "$@" --force-cross
  "${SCRIPT_DIR}/_pack_archive.sh" "$@"
}

# ## populate_app_extras
# Stages DEP-5 copyright, %license, .desktop launchers, icons, CLI wrapper, uninstaller, and init units into $1.
populate_app_extras() {
  _p_root="$1"
  _p_pkgname="$2"
  mkdir -p "${_p_root}/${REL_APP}/bin" \
    "${_p_root}/${REL_CONF}" \
    "${_p_root}/usr/share/doc/${_p_pkgname}" \
    "${_p_root}/usr/share/licenses/${_p_pkgname}" \
    "${_p_root}/usr/share/applications" \
    "${_p_root}/usr/share/icons/hicolor/scalable/apps" \
    "${_p_root}/usr/share/pixmaps" \
    "${_p_root}/etc/profile.d"

  cp -f "$PKG_JSON" "${_p_root}/${REL_APP}/packaging.json"
  cp -f "${BRAND_DIR}/copyright" "${_p_root}/usr/share/doc/${_p_pkgname}/copyright"
  cp -f "${BRAND_DIR}/LICENSE.txt" "${_p_root}/usr/share/licenses/${_p_pkgname}/LICENSE"
  cp -Rf "${BRAND_DIR}/applications"/. "${_p_root}/usr/share/applications"/ 2>/dev/null || true
  [ -f "${BRAND_DIR}/icons/${APP_ID}.svg" ] && cp -f "${BRAND_DIR}/icons/${APP_ID}.svg" "${_p_root}/usr/share/icons/hicolor/scalable/apps/${APP_ID}.svg"
  [ -f "${BRAND_DIR}/icons/${APP_ID}.png" ] && cp -f "${BRAND_DIR}/icons/${APP_ID}.png" "${_p_root}/usr/share/pixmaps/${APP_ID}.png"

  if [ -n "$APP_PAYLOAD_DIR" ] && [ -d "$APP_PAYLOAD_DIR" ]; then
    mkdir -p "${_p_root}/${REL_APP}/app"
    cp -Rf "${APP_PAYLOAD_DIR}"/. "${_p_root}/${REL_APP}/app"/ 2>/dev/null || true
  fi

  cat << EOF_CONF > "${_p_root}/${REL_CONF}/stack.conf"
# Configuration for ${APP_TITLE} (preserved across upgrades via conffiles / %config(noreplace))
APP_ID=${APP_ID}
APP_VERSION=${CLEAN_VER}
EOF_CONF

  cat << EOF_PROF > "${_p_root}/etc/profile.d/libscript-${APP_ID}.sh"
# Add ${APP_TITLE} CLI to PATH
case ":\${PATH:-}:" in
  *:"${LINUX_APP_DIR}/bin":*) ;;
  *) PATH="\${PATH:+\$PATH:}${LINUX_APP_DIR}/bin"; export PATH ;;
esac
EOF_PROF

  cat << EOF_CLI > "${_p_root}/${REL_APP}/bin/${APP_ID}-cli"
#!/bin/sh
# ## Overview
# Stack CLI wrapper for ${APP_TITLE}.
# ## Usage
# ${LINUX_APP_DIR}/bin/${APP_ID}-cli [args...]
set -feu
exec '${ENGINE_DEST}/libscript.sh' "\$@"
EOF_CLI
  chmod 0755 "${_p_root}/${REL_APP}/bin/${APP_ID}-cli"

  cat << EOF_UNINST > "${_p_root}/${REL_APP}/bin/${APP_ID}-uninstall"
#!/bin/sh
# ## Overview
# Reference-count-aware uninstaller helper for ${APP_TITLE}.
# ## Usage
# ${LINUX_APP_DIR}/bin/${APP_ID}-uninstall [--yes] [--purge-data]
set -feu
PURGE_ARG=''
for _ua in "\$@"; do
  case "\$_ua" in
    --purge-data) PURGE_ARG='--purge-data' ;;
  esac
done
if [ -x '${ENGINE_DEST}/synthesis/linux/pkg_chainer.sh' ]; then
  if [ -n "\$PURGE_ARG" ]; then
    '${ENGINE_DEST}/synthesis/linux/pkg_chainer.sh' --action uninstall --app-id '${APP_ID}' --purge-data || true
  else
    '${ENGINE_DEST}/synthesis/linux/pkg_chainer.sh' --action uninstall --app-id '${APP_ID}' || true
  fi
fi
printf '[PASS] Uninstalled ${APP_TITLE} stack references.\n'
EOF_UNINST
  chmod 0755 "${_p_root}/${REL_APP}/bin/${APP_ID}-uninstall"

  if [ -d "${TPL_STAGE}/init_units/systemd" ] && [ -n "$(ls -A "${TPL_STAGE}/init_units/systemd" 2>/dev/null)" ]; then
    mkdir -p "${_p_root}/lib/systemd/system"
    cp -Rf "${TPL_STAGE}/init_units/systemd"/. "${_p_root}/lib/systemd/system"/
  fi
  if [ -d "${TPL_STAGE}/init_units/openrc" ] && [ -n "$(ls -A "${TPL_STAGE}/init_units/openrc" 2>/dev/null)" ]; then
    mkdir -p "${_p_root}/etc/init.d"
    cp -Rf "${TPL_STAGE}/init_units/openrc"/. "${_p_root}/etc/init.d"/
  fi
}

# Prepare compact smoke source when --fast-smoke is enabled
HARVEST_SRC="$SOURCE_DIR"
if [ "$FAST_SMOKE" = '1' ] && [ -z "$HARVEST_SRC" ]; then
  HARVEST_SRC="${WORK_DIR}/smoke_engine"
  mkdir -p "${HARVEST_SRC}/engine/common" "${HARVEST_SRC}/engine/hooks/databases" "${HARVEST_SRC}/engine/hooks/web-servers" "${HARVEST_SRC}/synthesis/linux"
  cp -f "${LIBSCRIPT_ROOT_DIR}/libscript.sh" "${HARVEST_SRC}/libscript.sh"
  for _ef in pkg_mgr.sh log.sh os_info.sh priv.sh service_install.sh extract.sh python_env.sh; do
    [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/${_ef}" ] && cp -f "${LIBSCRIPT_ROOT_DIR}/engine/common/${_ef}" "${HARVEST_SRC}/engine/common/${_ef}"
  done
  cp -f "${LIBSCRIPT_ROOT_DIR}/engine/hooks/databases/provision_logical_db.sh" "${HARVEST_SRC}/engine/hooks/databases/" 2>/dev/null || true
  cp -f "${LIBSCRIPT_ROOT_DIR}/engine/hooks/web-servers/provision_logical_vhost.sh" "${HARVEST_SRC}/engine/hooks/web-servers/" 2>/dev/null || true
  for _lf in pkg_chainer.sh sql_provisioner.sh linux_receipt_registry.json launch_browser_linux.sh; do
    [ -f "${SCRIPT_DIR}/${_lf}" ] && cp -f "${SCRIPT_DIR}/${_lf}" "${HARVEST_SRC}/synthesis/linux/${_lf}"
  done
fi

META_DEPS=''
DISTRO_MANIFEST_JSON='[]'
LIBSCRIPT_MANIFEST_JSON_ARR='[]'
OPENRC_SERVICES_LIST=''

# ## add_meta_dep
# Appends a deduplicated package dependency constraint to META_DEPS.
add_meta_dep() {
  _amd_pkg="$1"
  _amd_ver="${2:-}"
  if [ -n "$_amd_ver" ]; then
    _entry="${_amd_pkg} (>= ${_amd_ver})"
  else
    _entry="$_amd_pkg"
  fi
  case ", ${META_DEPS}," in
    *", ${_entry},"*) return 0 ;;
  esac
  if [ -z "$META_DEPS" ]; then
    META_DEPS="$_entry"
  else
    META_DEPS="${META_DEPS}, ${_entry}"
  fi
}

_bsc_plat='debian'
_bsc_pm='apt-get'
case "$FMT" in
  apk) _bsc_plat='alpine'; _bsc_pm='apk' ;;
  rpm) _bsc_plat='rocky'; _bsc_pm='dnf' ;;
  deb)
    case "${LIBSCRIPT_TARGET_DISTRO:-}" in
      ubuntu*|noble*|jammy*) _bsc_plat='ubuntu' ;;
      *) _bsc_plat='debian' ;;
    esac
    _bsc_pm='apt-get'
    ;;
esac

# 3. Build standalone reusable component packages (`libscript-<comp>`) OR native OS Depends/Requires/depend when `--variant=distro` / `distro-backing`
if [ "$MULTI_PKG" = '1' ] && [ "$ONLINE_REMOTE_REPO" -eq 0 ]; then
  _ci=0
  while [ "$_ci" -lt "$CHAINED_COUNT" ]; do
    _cid=$(jq -r ".chained_packages[$_ci].id // empty" "$PKG_JSON")
    _cpath=$(jq -r ".chained_packages[$_ci].component // empty" "$PKG_JSON")
    _cver_raw=$(jq -r ".chained_packages[$_ci].version // \"latest\"" "$PKG_JSON")
    [ -z "$_cid" ] && _cid=$(basename -- "$_cpath")
    _cid_slug=$(printf '%s' "$_cid" | tr '[:upper:]_' '[:lower:]-' | sed 's/[^a-z0-9+.-]/-/g')
    _cver="$_cver_raw"
    if [ "$_cver" = 'latest' ] || [ -z "$_cver" ]; then _cver='1.0.0'; fi
    _cver_clean=$(printf '%s' "$_cver" | sed 's/^v//; s/-/./g')
    case "$_cver_clean" in [0-9]*) ;; *) _cver_clean='1.0.0' ;; esac

    # Check if component exists in _lib/ or linux_receipt_registry.json -> reusable component, else custom project package!
    _is_reusable=0
    if jq -e --arg c "$_cid_slug" '.components[$c]' "${SCRIPT_DIR}/linux_receipt_registry.json" >/dev/null 2>&1; then
      _is_reusable=1
    elif [ -d "${LIBSCRIPT_ROOT_DIR}/${_cpath}" ] || [ -n "$(find "${LIBSCRIPT_ROOT_DIR}/_lib" -maxdepth 2 -type d -name "$_cid_slug" 2>/dev/null | head -n 1)" ]; then
      _is_reusable=1
    fi

    if [ "$_is_reusable" -eq 1 ]; then
      _comp_canon=$(libscript_canonical_component "$_cid_slug")
      _comp_var=$(LIBSCRIPT_TARGET_OS="$_bsc_plat" LIBSCRIPT_TARGET_DISTRO="$_bsc_plat" libscript_resolve_variant "$_comp_canon" "$_cver_raw" 'package')
      if [ "$_comp_var" = 'distro' ]; then
        _native_spec=$(LIBSCRIPT_TARGET_OS="$_bsc_plat" LIBSCRIPT_TARGET_DISTRO="$_bsc_plat" libscript_resolve_distro_pkg_spec "$_comp_canon" "$_cver_raw" "$_bsc_plat" "$_bsc_pm" 2>/dev/null || true)
        [ -z "$_native_spec" ] && _native_spec="$_comp_canon"
        if [ "$FMT" = 'deb' ] && [ "$_comp_canon" = 'valkey' ]; then
          add_meta_dep 'valkey-server | redis-server'
        elif [ "$FMT" = 'deb' ] && [ "$_comp_canon" = 'mysql' ]; then
          add_meta_dep 'default-mysql-server | mariadb-server'
        else
          for _np in $_native_spec; do
            if [ "$FMT" = 'deb' ] && [ "$_np" = 'postgresql' ]; then
              add_meta_dep 'postgresql' '15'
            else
              add_meta_dep "$_np"
            fi
          done
        fi
        if [ "$FMT" = 'apk' ]; then
          _orc_u=''
          case "$_comp_canon" in
            postgres) _orc_u='postgresql' ;;
            mariadb|mysql) _orc_u='mariadb' ;;
            redis) _orc_u='redis' ;;
            valkey) _orc_u='valkey' ;;
            nginx) _orc_u='nginx' ;;
            caddy) _orc_u='caddy' ;;
            httpd) _orc_u='apache2' ;;
            rabbitmq) _orc_u='rabbitmq' ;;
            memcached) _orc_u='memcached' ;;
          esac
          if [ -n "$_orc_u" ]; then
            case " $OPENRC_SERVICES_LIST " in
              *" $_orc_u "*) ;;
              *) OPENRC_SERVICES_LIST="${OPENRC_SERVICES_LIST}${OPENRC_SERVICES_LIST:+ }${_orc_u}" ;;
            esac
          fi
        fi
        # shellcheck disable=SC2016
        DISTRO_MANIFEST_JSON=$(printf '%s\n' "$DISTRO_MANIFEST_JSON" | jq --arg c "$_comp_canon" --arg p "$_native_spec" '. + [{component: $c, packages: ($p | split(" ") | map(select(length > 0)))}]')
      else
        set -- --component "$_cid_slug" --version "$_cver_clean" --format "$FMT" --variant "$VARIANT" --arch "$EFF_ARCH" --out-dir "$OUT_DIR"
        [ -d "$CACHE_DIR" ] && set -- "$@" --offline-source "$CACHE_DIR"
        [ "$FORCE_CROSS" = '1' ] && set -- "$@" --force-cross
        "${SCRIPT_DIR}/build_component_linux_pkg.sh" "$@" >/dev/null
        add_meta_dep "libscript-${_cid_slug}" "$_cver_clean"
        # shellcheck disable=SC2016
        LIBSCRIPT_MANIFEST_JSON_ARR=$(printf '%s\n' "$LIBSCRIPT_MANIFEST_JSON_ARR" | jq --arg c "$_comp_canon" --arg p "libscript-${_cid_slug}" '. + [{component: $c, package: $p}]')
      fi
    else
      # Custom project service/workload component (e.g. my_server_api!)
      _cust_pkg="${APP_ID}-${_cid_slug}"
      [ "$_cid_slug" = "$APP_ID" ] && _cust_pkg="${APP_ID}-core"
      _cust_stage="${WORK_DIR}/cust_${_cid_slug}"
      mkdir -p "${_cust_stage}/root/opt/libscript/${APP_ID}/${_cid_slug}/bin" \
        "${_cust_stage}/root/usr/share/doc/${_cust_pkg}" \
        "${_cust_stage}/root/usr/share/licenses/${_cust_pkg}" \
        "${_cust_stage}/hooks"
      cp -f "${BRAND_DIR}/copyright" "${_cust_stage}/root/usr/share/doc/${_cust_pkg}/copyright"
      cp -f "${BRAND_DIR}/LICENSE.txt" "${_cust_stage}/root/usr/share/licenses/${_cust_pkg}/LICENSE"
      cat << EOF_CSVC > "${_cust_stage}/root/opt/libscript/${APP_ID}/${_cid_slug}/bin/${_cid_slug}-serve"
#!/bin/sh
# ## Overview
# Service runner entrypoint for custom workload ${_cid_slug}.
# ## Usage
# ${_cid_slug}-serve [start|stop|status]
set -feu
printf '[ACTIVE] ${_cid_slug} (%s)\n' "\${1:-status}"
EOF_CSVC
      chmod 0755 "${_cust_stage}/root/opt/libscript/${APP_ID}/${_cid_slug}/bin/${_cid_slug}-serve"
      mkdir -p "${_cust_stage}/root/lib/systemd/system" "${_cust_stage}/root/etc/init.d"
      cat << EOF_CU > "${_cust_stage}/root/lib/systemd/system/${_cust_pkg}.service"
[Unit]
Description=${APP_TITLE} - ${_cid} Service
After=network.target

[Service]
Type=simple
ExecStart=/opt/libscript/${APP_ID}/${_cid_slug}/bin/${_cid_slug}-serve start
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF_CU
      cat << EOF_CORC > "${_cust_stage}/root/etc/init.d/${_cust_pkg}"
#!/sbin/openrc-run
# ## Overview
# OpenRC init script for ${_cust_pkg}.
# ## Usage
# rc-service ${_cust_pkg} <start|stop|status>
name="${_cust_pkg}"
command="/opt/libscript/${APP_ID}/${_cid_slug}/bin/${_cid_slug}-serve"
command_args="start"
command_background="yes"
pidfile="/run/${_cust_pkg}.pid"
EOF_CORC
      chmod 0755 "${_cust_stage}/root/etc/init.d/${_cust_pkg}"
      cp -Rf "${TPL_STAGE}/hooks"/. "${_cust_stage}/hooks"/

      case "$FMT" in
        deb) _cust_out="${OUT_DIR}/${_cust_pkg}_${_cver_clean}-1_${DEB_ARCH}.deb" ;;
        rpm) _cust_out="${OUT_DIR}/${_cust_pkg}-${_cver_clean}-1.${RPM_ARCH}.rpm" ;;
        apk) _cust_out="${OUT_DIR}/${_cust_pkg}-${_cver_clean}-r1.${APK_ARCH}.apk" ;;
      esac
      invoke_pack --out "$_cust_out" --name "$_cust_pkg" --version "$_cver_clean" --arch "$EFF_ARCH" \
        --summary "${APP_TITLE} - ${_cid} Application Service" \
        --root-dir "${_cust_stage}/root" --hooks-dir "${_cust_stage}/hooks"
      add_meta_dep "$_cust_pkg" "$_cver_clean"
    fi
    _ci=$((_ci + 1))
  done

  # Also emit a dedicated service package for any custom services[] entry not already in chained_packages
  _svc_cnt=$(jq '(.services // []) | length' "$PKG_JSON")
  _si=0
  while [ "$_si" -lt "$_svc_cnt" ]; do
    _sid=$(jq -r ".services[$_si].id" "$PKG_JSON" | tr '[:upper:]_' '[:lower:]-')
    case ",$META_DEPS," in
      *"-${_sid} "*|*"libscript-${_sid} "*) ;;
      *)
        _spkg="${APP_ID}-${_sid}"
        [ "$_sid" = "$APP_ID" ] && _spkg="${APP_ID}-service"
        _sstage="${WORK_DIR}/svc_${_sid}"
        mkdir -p "${_sstage}/root/opt/libscript/${APP_ID}/${_sid}/bin" \
          "${_sstage}/root/usr/share/doc/${_spkg}" \
          "${_sstage}/root/usr/share/licenses/${_spkg}" \
          "${_sstage}/root/lib/systemd/system" \
          "${_sstage}/root/etc/init.d" \
          "${_sstage}/hooks"
        cp -f "${BRAND_DIR}/copyright" "${_sstage}/root/usr/share/doc/${_spkg}/copyright"
        cp -f "${BRAND_DIR}/LICENSE.txt" "${_sstage}/root/usr/share/licenses/${_spkg}/LICENSE"
        [ -f "${TPL_STAGE}/init_units/systemd/${APP_ID}-${_sid}.service" ] && cp -f "${TPL_STAGE}/init_units/systemd/${APP_ID}-${_sid}.service" "${_sstage}/root/lib/systemd/system/"
        [ -f "${TPL_STAGE}/init_units/openrc/${APP_ID}-${_sid}" ] && cp -f "${TPL_STAGE}/init_units/openrc/${APP_ID}-${_sid}" "${_sstage}/root/etc/init.d/"
        printf 'service=%s\nversion=%s\n' "$_sid" "$CLEAN_VER" > "${_sstage}/root/opt/libscript/${APP_ID}/${_sid}/service.meta"
        cp -Rf "${TPL_STAGE}/hooks"/. "${_sstage}/hooks"/
        case "$FMT" in
          deb) _sout="${OUT_DIR}/${_spkg}_${CLEAN_VER}-1_${DEB_ARCH}.deb" ;;
          rpm) _sout="${OUT_DIR}/${_spkg}-${CLEAN_VER}-1.${RPM_ARCH}.rpm" ;;
          apk) _sout="${OUT_DIR}/${_spkg}-${CLEAN_VER}-r1.${APK_ARCH}.apk" ;;
        esac
        invoke_pack --out "$_sout" --name "$_spkg" --version "$CLEAN_VER" --arch "$EFF_ARCH" \
          --summary "${APP_TITLE} - ${_sid} Service Package" \
          --root-dir "${_sstage}/root" --hooks-dir "${_sstage}/hooks"
        add_meta_dep "$_spkg" "$CLEAN_VER"
        ;;
    esac
    _si=$((_si + 1))
  done
fi

# Inject Alpine OpenRC service activation via engine/common/service.sh into postinst when distro services are resolved
if [ "$FMT" = 'apk' ] && [ -n "$OPENRC_SERVICES_LIST" ] && [ -f "${TPL_STAGE}/hooks/postinst" ]; then
  _pi_tmp="${WORK_DIR}/postinst_openrc.tmp"
  sed '/^[[:space:]]*exit 0[[:space:]]*$/d' "${TPL_STAGE}/hooks/postinst" > "$_pi_tmp"
  for _orc_svc in $OPENRC_SERVICES_LIST; do
    printf 'if [ -x "%s/engine/common/service.sh" ]; then "%s/engine/common/service.sh" enable %s >/dev/null 2>&1 || true; "%s/engine/common/service.sh" start %s >/dev/null 2>&1 || true; fi\n' \
      "$ENGINE_DEST" "$ENGINE_DEST" "$_orc_svc" "$ENGINE_DEST" "$_orc_svc" >> "$_pi_tmp"
  done
  printf 'exit 0\n' >> "$_pi_tmp"
  mv -f "$_pi_tmp" "${TPL_STAGE}/hooks/postinst"
  chmod 0755 "${TPL_STAGE}/hooks/postinst"
fi

jq -n \
  --arg format "$FMT" \
  --arg platform "$_bsc_plat" \
  --arg pkg_mgr "$_bsc_pm" \
  --arg app_id "$APP_ID" \
  --arg version "$CLEAN_VER" \
  --arg depends "$META_DEPS" \
  --argjson distro_packages "$DISTRO_MANIFEST_JSON" \
  --argjson libscript_components "$LIBSCRIPT_MANIFEST_JSON_ARR" \
  '{
    format: $format,
    platform: $platform,
    pkg_mgr: $pkg_mgr,
    app_id: $app_id,
    version: $version,
    depends: $depends,
    distro_packages: $distro_packages,
    libscript_components: $libscript_components
  }' > "${OUT_DIR}/distro_variant_manifest.json"

# 4. Build Online Remote-Repo (Mode B), 4-Way Air-Gapped Offline Split, or Online Self-Contained Engine (Mode A)
BASE_URL_EFF="${REPO_BASE_URL:-$(jq -r '.online_remote_repo_base_url // "https://releases.libscript.org/linux"' "$PKG_JSON")}"

if [ "$ONLINE_REMOTE_REPO" -eq 1 ]; then
  # Mode B: ultra-thin (~10-20 KB) repository bootstrap package
  REM_ROOT="${WORK_DIR}/remote_root"
  mkdir -p "$REM_ROOT"
  populate_app_extras "$REM_ROOT" "$APP_ID"
  case "$FMT" in
    deb)
      mkdir -p "${REM_ROOT}/etc/apt/sources.list.d" "${REM_ROOT}/etc/apt/keyrings"
      printf 'deb [signed-by=/etc/apt/keyrings/libscript-%s.gpg] %s/deb stable main\n' "$APP_ID" "${BASE_URL_EFF%/}" > "${REM_ROOT}/etc/apt/sources.list.d/libscript-${APP_ID}.list"
      printf 'LibScript-APT-Keyring (%s)\n' "$APP_ID" > "${REM_ROOT}/etc/apt/keyrings/libscript-${APP_ID}.gpg"
      ;;
    rpm)
      mkdir -p "${REM_ROOT}/etc/yum.repos.d" "${REM_ROOT}/etc/pki/rpm-gpg"
      cat << EOF_YREPO > "${REM_ROOT}/etc/yum.repos.d/libscript-${APP_ID}.repo"
[libscript-${APP_ID}]
name=LibScript ${APP_TITLE} Repository
baseurl=${BASE_URL_EFF%/}/rpm
enabled=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-libscript-${APP_ID}
EOF_YREPO
      printf 'LibScript-RPM-GPG-Key (%s)\n' "$APP_ID" > "${REM_ROOT}/etc/pki/rpm-gpg/RPM-GPG-KEY-libscript-${APP_ID}"
      ;;
    apk)
      mkdir -p "${REM_ROOT}/etc/apk/keys" "${REM_ROOT}/etc/libscript/apk-repos.d"
      printf '%s/apk/main\n' "${BASE_URL_EFF%/}" > "${REM_ROOT}/etc/libscript/apk-repos.d/${APP_ID}.list"
      if [ -f "${OUT_DIR}/keys/${APK_KEY_NAME}" ]; then
        cp -f "${OUT_DIR}/keys/${APK_KEY_NAME}" "${REM_ROOT}/etc/apk/keys/${APK_KEY_NAME}"
      else
        printf 'LibScript-APK-RSA-Key (%s)\n' "$APP_ID" > "${REM_ROOT}/etc/apk/keys/${APK_KEY_NAME}"
      fi
      ;;
  esac
  invoke_pack \
    --out "$OUT_PKG" \
    --name "$APP_ID" \
    --version "$CLEAN_VER" \
    --arch 'all' \
    --summary "${APP_TITLE} Remote-Streaming Repository Bootstrap" \
    --recommends "$RECOMMENDS_CSV" \
    --suggests "$SUGGESTS_CSV" \
    --conflicts "$CONFLICTS_CSV" \
    --root-dir "$REM_ROOT" \
    --hooks-dir "${TPL_STAGE}/hooks" \
    --debconf-dir "${TPL_STAGE}/debconf"

elif [ "$VARIANT" = 'offline' ]; then
  # Offline Air-Gapped Mode: 4-way split subpackages (engine, runtimes, databases, codebase) + primary/meta package
  SPLIT_TMP="${WORK_DIR}/split"
  set -- --pkg-split-dir "$SPLIT_TMP"
  [ -n "$HARVEST_SRC" ] && set -- "$@" --source-dir "$HARVEST_SRC"
  [ -d "$CACHE_DIR" ] && set -- "$@" --include-cache "$CACHE_DIR"
  "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/harvest_payload.sh" "$@" >/dev/null

  for _part in engine runtimes databases codebase; do
    _part_pkg="${APP_ID}-${_part}"
    _part_root="${WORK_DIR}/part_${_part}/root"
    _part_hooks="${WORK_DIR}/part_${_part}/hooks"
    mkdir -p "${_part_root}/${REL_ENG}" \
      "${_part_root}/usr/share/doc/${_part_pkg}" \
      "${_part_root}/usr/share/licenses/${_part_pkg}" \
      "$_part_hooks"
    if [ -d "${SPLIT_TMP}/${_part}" ]; then
      cp -Rf "${SPLIT_TMP}/${_part}"/. "${_part_root}/${REL_ENG}/" 2>/dev/null || true
    fi
    printf 'subpackage=%s\nvariant=offline\n' "$_part" > "${_part_root}/${REL_ENG}/.linux_pkg_part_${_part}"
    cp -f "${BRAND_DIR}/copyright" "${_part_root}/usr/share/doc/${_part_pkg}/copyright"
    cp -f "${BRAND_DIR}/LICENSE.txt" "${_part_root}/usr/share/licenses/${_part_pkg}/LICENSE"

    if [ "$_part" = 'engine' ]; then
      populate_app_extras "$_part_root" "$_part_pkg"
      cp -Rf "${TPL_STAGE}/hooks"/. "$_part_hooks"/
    else
      cat << EOF_NOOP > "${_part_hooks}/postinst"
#!/bin/sh
# ## Overview
# Offline air-gapped subpackage ${_part} marker hook.
# ## Usage
# Internal package hook.
set -feu
exit 0
EOF_NOOP
      chmod 0755 "${_part_hooks}/postinst"
    fi

    case "$FMT" in
      deb) _p_out="${OUT_DIR}/${_part_pkg}_${CLEAN_VER}-1_${DEB_ARCH}.deb" ;;
      rpm) _p_out="${OUT_DIR}/${_part_pkg}-${CLEAN_VER}-1.${RPM_ARCH}.rpm" ;;
      apk) _p_out="${OUT_DIR}/${_part_pkg}-${CLEAN_VER}-r1.${APK_ARCH}.apk" ;;
    esac
    invoke_pack \
      --out "$_p_out" \
      --name "$_part_pkg" \
      --version "$CLEAN_VER" \
      --arch "$EFF_ARCH" \
      --summary "${APP_TITLE} Air-Gapped Offline Layer (${_part})" \
      --root-dir "$_part_root" \
      --hooks-dir "$_part_hooks"
    add_meta_dep "$_part_pkg" "$CLEAN_VER"
  done

  # Primary OUT_PKG coordinates all 4 offline subpackages (+ any modular components)
  OFF_MAIN_ROOT="${WORK_DIR}/offline_main_root"
  mkdir -p "$OFF_MAIN_ROOT"
  populate_app_extras "$OFF_MAIN_ROOT" "$APP_ID"
  printf 'variant=offline\nsplit_parts=engine,runtimes,databases,codebase\n' > "${OFF_MAIN_ROOT}/${REL_APP}/offline_manifest.meta"
  invoke_pack \
    --out "$OUT_PKG" \
    --name "$APP_ID" \
    --version "$CLEAN_VER" \
    --arch "$EFF_ARCH" \
    --summary "${APP_TITLE} Air-Gapped Offline Suite" \
    --depends "$META_DEPS" \
    --recommends "$RECOMMENDS_CSV" \
    --suggests "$SUGGESTS_CSV" \
    --conflicts "$CONFLICTS_CSV" \
    --root-dir "$OFF_MAIN_ROOT" \
    --hooks-dir "${TPL_STAGE}/hooks" \
    --debconf-dir "${TPL_STAGE}/debconf"

else
  # Online Mode A (default): self-contained lightweight harvested engine
  ON_ROOT="${WORK_DIR}/online_root"
  mkdir -p "${ON_ROOT}/${REL_ENG}"
  set -- --output-dir "${ON_ROOT}/${REL_ENG}"
  [ -n "$HARVEST_SRC" ] && set -- "$@" --source-dir "$HARVEST_SRC"
  "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/harvest_payload.sh" "$@" >/dev/null
  populate_app_extras "$ON_ROOT" "$APP_ID"

  invoke_pack \
    --out "$OUT_PKG" \
    --name "$APP_ID" \
    --version "$CLEAN_VER" \
    --arch "$EFF_ARCH" \
    --summary "${APP_TITLE} Stack Package (${VARIANT})" \
    --depends "$META_DEPS" \
    --recommends "$RECOMMENDS_CSV" \
    --suggests "$SUGGESTS_CSV" \
    --conflicts "$CONFLICTS_CSV" \
    --root-dir "$ON_ROOT" \
    --hooks-dir "${TPL_STAGE}/hooks" \
    --debconf-dir "${TPL_STAGE}/debconf"
  add_meta_dep "$APP_ID" "$CLEAN_VER"
fi

# 5. Emit explicit <app>-meta coordinating meta-package whenever MULTI_PKG=1 or --offline is active
if [ "$MULTI_PKG" = '1' ] || [ "$VARIANT" = 'offline' ]; then
  META_PKG_NAME="${APP_ID}-meta"
  META_ROOT="${WORK_DIR}/meta_root"
  mkdir -p "${META_ROOT}/usr/share/doc/${META_PKG_NAME}" \
    "${META_ROOT}/usr/share/licenses/${META_PKG_NAME}" \
    "${META_ROOT}/var/lib/libscript"
  cp -f "${BRAND_DIR}/copyright" "${META_ROOT}/usr/share/doc/${META_PKG_NAME}/copyright"
  cp -f "${BRAND_DIR}/LICENSE.txt" "${META_ROOT}/usr/share/licenses/${META_PKG_NAME}/LICENSE"
  printf 'meta_package=%s\nversion=%s\ndepends=%s\n' "$META_PKG_NAME" "$CLEAN_VER" "$META_DEPS" > "${META_ROOT}/var/lib/libscript/${META_PKG_NAME}.manifest"

  case "$FMT" in
    deb) META_OUT="${OUT_DIR}/${META_PKG_NAME}_${CLEAN_VER}-1_all.deb" ;;
    rpm) META_OUT="${OUT_DIR}/${META_PKG_NAME}-${CLEAN_VER}-1.noarch.rpm" ;;
    apk) META_OUT="${OUT_DIR}/${META_PKG_NAME}-${CLEAN_VER}-r1.noarch.apk" ;;
  esac
  if [ "$META_OUT" != "$OUT_PKG" ]; then
    invoke_pack \
      --out "$META_OUT" \
      --name "$META_PKG_NAME" \
      --version "$CLEAN_VER" \
      --arch 'all' \
      --summary "${APP_TITLE} Coordinating Meta-Package" \
      --depends "$META_DEPS" \
      --recommends "$RECOMMENDS_CSV" \
      --suggests "$SUGGESTS_CSV" \
      --root-dir "$META_ROOT" \
      --hooks-dir "${TPL_STAGE}/hooks"
    printf '[OK] Built coordinating meta-package: %s\n' "$META_OUT"
  fi
fi

if [ ! -s "$OUT_PKG" ]; then
  printf '[ERROR] Failed to synthesize Linux .%s package at: %s\n' "$FMT" "$OUT_PKG" >&2
  exit 1
fi

# 6. Optionally generate APT / YUM-DNF / Alpine APK repository metadata (--with-repo)
if [ "$WITH_REPO" -eq 1 ]; then
  case "$FMT" in
    deb) "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/deb_index.sh" "$OUT_DIR" 'stable' "$DEB_ARCH" 'main' ;;
    rpm) "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/rpm_index.sh" "$OUT_DIR" ;;
    apk) "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/apk_index.sh" "$OUT_DIR" "$APK_ARCH" 'main' ;;
  esac
fi

printf '[PASS] Successfully built Linux .%s (%s, remote=%s, multi=%s): %s\n' "$FMT" "$VARIANT" "$ONLINE_REMOTE_REPO" "$MULTI_PKG" "$OUT_PKG"
