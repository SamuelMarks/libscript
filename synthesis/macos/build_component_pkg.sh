#!/bin/sh
# ## Overview
# Builds standalone modular macOS Flat Package (.pkg) installers for individual LibScript components
# (online, offline, or both) via native pkgbuild/productbuild or cross-OS bomutils + xar.
#
# ## Usage
# ./synthesis/macos/build_component_pkg.sh --component <name> [--version <ver>] [--variant <online|offline|all>] [--out <path>] [--hydrate]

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
VERSION=''
VARIANT='all'
OUT_FILE=''
OUT_DIR="${LIBSCRIPT_ROOT_DIR}/dist/pkg"
OFFLINE_SOURCE=''
HYDRATE=0
SIGN_IDENTITY="${MACOS_INSTALLER_IDENTITY:-}"

# ## show_help
# Displays CLI options for building standalone component .pkg artifacts.
show_help() {
  cat << EOF_HELP
LibScript Standalone Component macOS .pkg Builder

Usage:
  ./synthesis/macos/build_component_pkg.sh [OPTIONS]

Options:
  --component <name>       Component identifier (mysql, redis, mongodb, python, nodejs, meilisearch, caddy, postgres, nginx)
  --version <ver>          Release version (defaults to version from offline_bundle.macos.json)
  --variant <var>          Installer variant (online, offline, or all; default: all)
  --online                 Build lightweight online component .pkg
  --offline                Build air-gapped offline component .pkg
  --out <path>             Explicit output .pkg path (when building a single variant)
  --out-dir <dir>          Output directory (default: dist/pkg)
  --offline-source <dir>   Offline cache directory containing macOS archives
  --hydrate                Hydrate component into macOS offline cache before building
  --sign-identity <id>     Optional Developer ID Installer identity for productsign
  --help, -h               Show this help text
EOF_HELP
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
    --online) VARIANT='online'; shift ;;
    --offline) VARIANT='offline'; shift ;;
    --out) OUT_FILE="$2"; shift 2 ;;
    --out=*) OUT_FILE="${1#*=}"; shift ;;
    --out-dir) OUT_DIR="$2"; shift 2 ;;
    --out-dir=*) OUT_DIR="${1#*=}"; shift ;;
    --offline-source) OFFLINE_SOURCE="$2"; shift 2 ;;
    --offline-source=*) OFFLINE_SOURCE="${1#*=}"; shift ;;
    --hydrate) HYDRATE=1; shift ;;
    --sign-identity) SIGN_IDENTITY="$2"; shift 2 ;;
    --sign-identity=*) SIGN_IDENTITY="${1#*=}"; shift ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

if [ -z "$COMPONENT" ]; then
  printf '[ERROR] --component <name> is required.\n' >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install jq latest >/dev/null 2>&1 || true
fi

BUNDLE_MAC="${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/offline_bundle.macos.json"
if [ -z "$VERSION" ] && [ -f "$BUNDLE_MAC" ]; then
  VERSION=$(jq -r --arg c "$COMPONENT" '(.runtimes[$c].version) // (.databases[$c].version) // (.webservers[$c].version) // (.wheels.packages[]? | select(.name == $c) | .version) // "1.0.0"' "$BUNDLE_MAC" | head -n 1)
fi
[ -z "$VERSION" ] && VERSION='1.0.0'

_bcp_this="$THIS_FILE"
_bcp_dir="$SCRIPT_DIR"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/os_info.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="$_bcp_this"
SCRIPT_DIR="$_bcp_dir"
unset _bcp_this _bcp_dir || true

case "${ARCH:-arm64}" in
  x86_64|amd64) _arch_short='x64' ;;
  *) _arch_short='arm64' ;;
esac
if [ -z "$OFFLINE_SOURCE" ]; then
  OFFLINE_SOURCE="${LIBSCRIPT_CACHE_DIR:-${LIBSCRIPT_ROOT_DIR}/cache/macos-${_arch_short}}"
fi

mkdir -p "$OUT_DIR"
REGISTRY_PATH="${SCRIPT_DIR}/pkg_receipt_registry.json"
PKG_ID=$(jq -r --arg c "$COMPONENT" '.components[$c].pkg_identifier // ("org.libscript.component." + $c)' "$REGISTRY_PATH")

# ## ensure_cross_pkg_tools
# Ensures mkbom and xar are available on PATH via _lib/toolchains/{bomutils,xar}.
ensure_cross_pkg_tools() {
  if ! command -v mkbom >/dev/null 2>&1; then
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install bomutils latest >/dev/null 2>&1 || true
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/bomutils/env.sh" ]; then
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/bomutils/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "${SCRIPT_NAME}"
    fi
  fi
  if ! command -v xar >/dev/null 2>&1; then
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install xar latest >/dev/null 2>&1 || true
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/xar/env.sh" ]; then
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/xar/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "${SCRIPT_NAME}"
    fi
  fi
}

# ## compile_single_variant
# Stages and compiles a single online or offline standalone component .pkg artifact.
compile_single_variant() {
  _var="$1"
  _dest_pkg="$2"

  if [ "$_var" = 'offline' ] && [ "$HYDRATE" -eq 1 ]; then
    "${SCRIPT_DIR}/hydrate_offline_cache.sh" --cache-dir "$OFFLINE_SOURCE" --component "$COMPONENT"
  fi

  _work="${TMPDIR:-/tmp}/ls_comp_pkg_${COMPONENT}_${_var}_$$"
  rm -rf "$_work"
  mkdir -p "$_work"

  "${SCRIPT_DIR}/template_component_pkg.sh" \
    --component "$COMPONENT" \
    --version "$VERSION" \
    --variant "$_var" \
    --stage-dir "${_work}/stage" \
    --offline-source "$OFFLINE_SOURCE"

  mkdir -p "$(dirname "$_dest_pkg")"
  rm -f "$_dest_pkg"

  if [ "${LIBSCRIPT_FORCE_CROSS_PKG:-0}" != '1' ] && command -v pkgbuild >/dev/null 2>&1 && command -v productbuild >/dev/null 2>&1; then
    mkdir -p "${_work}/pkgs"
    pkgbuild \
      --root "${_work}/stage/root" \
      --scripts "${_work}/stage/scripts" \
      --identifier "$PKG_ID" \
      --version "$VERSION" \
      --install-location '/' \
      "${_work}/pkgs/${COMPONENT}-inner.pkg" >/dev/null
    _unsigned="${_dest_pkg}"
    [ -n "$SIGN_IDENTITY" ] && _unsigned="${_work}/unsigned.pkg"
    productbuild \
      --distribution "${_work}/stage/Distribution.xml" \
      --package-path "${_work}/pkgs" \
      "$_unsigned" >/dev/null
    if [ -n "$SIGN_IDENTITY" ] && command -v productsign >/dev/null 2>&1; then
      productsign --sign "$SIGN_IDENTITY" "$_unsigned" "$_dest_pkg" >/dev/null
    elif [ "$_unsigned" != "$_dest_pkg" ]; then
      mv -f "$_unsigned" "$_dest_pkg"
    fi
  else
    ensure_cross_pkg_tools
    _flat="${_work}/flat"
    _sub="${_flat}/${COMPONENT}-inner.pkg"
    mkdir -p "$_sub"
    cp -f "${_work}/stage/Distribution.xml" "${_flat}/Distribution"
    cp -f "${_work}/stage/PackageInfo" "${_sub}/PackageInfo"
    mkbom "${_work}/stage/root" "${_sub}/Bom"
    (cd "${_work}/stage/root" && find . | cpio -o -H odc 2>/dev/null | gzip -c) > "${_sub}/Payload"
    (cd "${_work}/stage/scripts" && find . | cpio -o -H odc 2>/dev/null | gzip -c) > "${_sub}/Scripts"
    _abs_dest="$(cd -- "$(dirname -- "$_dest_pkg")" && pwd)/$(basename -- "$_dest_pkg")"
    (cd "$_flat" && xar --compression=none -cf "$_abs_dest" Distribution "${COMPONENT}-inner.pkg")
  fi

  rm -rf "$_work"
  if [ ! -s "$_dest_pkg" ]; then
    printf '[ERROR] Failed to compile standalone component package: %s\n' "$_dest_pkg" >&2
    exit 1
  fi
  printf '[PASS] Built standalone component .pkg: %s\n' "$_dest_pkg"
}

case "$VARIANT" in
  online|offline)
    _target="$OUT_FILE"
    if [ -z "$_target" ]; then
      _target="${OUT_DIR}/libscript-${COMPONENT}-${VERSION}-${VARIANT}.pkg"
    else
      case "$_target" in *.pkg) ;; *) _target="${_target}.pkg" ;; esac
    fi
    compile_single_variant "$VARIANT" "$_target"
    ;;
  all)
    compile_single_variant 'online' "${OUT_DIR}/libscript-${COMPONENT}-${VERSION}-online.pkg"
    compile_single_variant 'offline' "${OUT_DIR}/libscript-${COMPONENT}-${VERSION}-offline.pkg"
    ;;
  *)
    printf '[ERROR] Invalid --variant "%s" (expected online, offline, or all)\n' "$VARIANT" >&2
    exit 1
    ;;
esac
