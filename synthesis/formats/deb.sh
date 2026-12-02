#!/bin/sh
# ## Overview
# Format driver for `libscript.sh package-as deb`, compiling native Debian `.deb` component
# and `<app>-meta` binary packages via `synthesis/linux/build_deb.sh` (plus `--emit-script` opt-in).
#
# ## Usage
# ./libscript.sh package-as deb [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]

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

# ## show_deb_format_help
# Prints CLI usage options for the Debian .deb format driver.
show_deb_format_help() {
  printf '%s\n' 'Usage: libscript.sh package-as deb [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]'
  printf '%s\n' 'Options: --online | --offline | --online-remote-repo --repo-base-url <url> | --out <file.deb> | --out-dir <dir> | --with-repo | --multi-package | --monolithic | --emit-script'
}

# ## emit_legacy_deb_script
# Emits a standalone POSIX shell dpkg-deb build script to stdout when --emit-script is passed.
# shellcheck disable=SC2016
emit_legacy_deb_script() {
  _eld_deps="$1"
  printf '%s\n' '#!/bin/sh'
  printf '%s\n' 'set -eu'
  printf 'OUT_DIR="%s"\n' "${OUT_DIR:-.}"
  printf '%s\n' 'mkdir -p "$OUT_DIR"'
  printf '%s\n' 'OUT_DIR=$(cd "$OUT_DIR" && pwd)'
  _meta_deps=''
  _safe_app=$(printf '%s\n' "$APP_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9+.-' '-' | sed 's/^-*//;s/-*$//')
  [ -z "$_safe_app" ] && _safe_app='libscript-deployment'
  # shellcheck disable=SC2086
  set -- $_eld_deps
  while [ $# -gt 0 ]; do
    _p="$1"
    _v="${2:-latest}"
    if [ $# -ge 2 ]; then shift 2; else shift; fi
    _sp=$(printf '%s\n' "$_p" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9+.-' '-' | sed 's/^-*//;s/-*$//')
    _pn="${_safe_app}-${_sp}"
    [ -n "$_meta_deps" ] && _meta_deps="${_meta_deps}, "
    _meta_deps="${_meta_deps}${_pn} (= ${APP_VERSION})"
    printf 'printf "Building %s ...\\n"\n' "$_pn"
    printf 'BUILD_DIR="${TMPDIR:-/var/tmp}/%s_build"\n' "$_pn"
    printf '%s\n' 'rm -rf "$BUILD_DIR" && mkdir -p "$BUILD_DIR/DEBIAN" "$BUILD_DIR/opt/libscript"'
    printf '%s\n' 'cat << '\''EOF'\'' > "$BUILD_DIR/DEBIAN/control"'
    printf 'Package: %s\nVersion: %s\nArchitecture: all\nMaintainer: %s\nDescription: %s - %s\nEOF\n' "$_pn" "$APP_VERSION" "$APP_PUBLISHER" "$APP_NAME" "$_p"
    printf 'dpkg-deb --root-owner-group --build "$BUILD_DIR" "$OUT_DIR/%s_%s_all.deb"\n' "$_pn" "$APP_VERSION"
    printf '%s\n' 'rm -rf "$BUILD_DIR"'
  done
  _mp="${_safe_app}-meta"
  printf 'BUILD_DIR="${TMPDIR:-/var/tmp}/%s_build"\n' "$_mp"
  printf '%s\n' 'rm -rf "$BUILD_DIR" && mkdir -p "$BUILD_DIR/DEBIAN"'
  printf '%s\n' 'cat << '\''EOF'\'' > "$BUILD_DIR/DEBIAN/control"'
  printf 'Package: %s\nVersion: %s\nArchitecture: all\nMaintainer: %s\n' "$_mp" "$APP_VERSION" "$APP_PUBLISHER"
  [ -n "$_meta_deps" ] && printf 'Depends: %s\n' "$_meta_deps"
  printf 'Description: %s deployment metapackage\nEOF\n' "$APP_NAME"
  printf 'dpkg-deb --root-owner-group --build "$BUILD_DIR" "$OUT_DIR/%s_%s_all.deb"\n' "$_mp" "$APP_VERSION"
  printf '%s\n' 'rm -rf "$BUILD_DIR"'
}

case "${1:-}" in
  --help|-h|'/?'|'-?')
    show_deb_format_help
    if (return 0 2>/dev/null); then return 0; else exit 0; fi
    ;;
esac

ORIG_ARGS_FILE=$(mktemp "${TMPDIR:-/tmp}/ls_deb_fmt_args.XXXXXX")
for _a in "$@"; do
  printf '%s\n' "$_a" >> "$ORIG_ARGS_FILE"
done

export pkg_type='deb'
_ls_src_this="${THIS_FILE:-}"
_ls_src_dir="${SCRIPT_DIR:-}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/synthesis/formats/_common_installer_args.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
[ -n "${_ls_src_this:-}" ] && THIS_FILE="$_ls_src_this"
[ -n "${_ls_src_dir:-}" ] && SCRIPT_DIR="$_ls_src_dir"

if [ "${EMIT_SCRIPT:-0}" = '1' ]; then
  rm -f "$ORIG_ARGS_FILE"
  _legacy_list=''
  if [ $# -gt 0 ]; then
    while [ $# -gt 0 ]; do
      _legacy_list="${_legacy_list} $1 ${2:-latest}"
      if [ $# -ge 2 ]; then shift 2; else shift; fi
    done
  else
    _legacy_list='sqlite latest'
  fi
  emit_legacy_deb_script "$_legacy_list"
  if (return 0 2>/dev/null); then return 0; else exit 0; fi
fi

STACK_TARGET=''
if [ -n "${INSTALLER_PROFILE:-}" ]; then
  STACK_TARGET="$INSTALLER_PROFILE"
elif [ -n "${PROFILE_PATH:-}" ]; then
  STACK_TARGET="$PROFILE_PATH"
elif [ $# -eq 1 ]; then
  case "$1" in
    openedx|workloads/apps/*|*.json) STACK_TARGET="$1" ;;
    *)
      if [ -d "$1" ] && [ -f "${1%/}/packaging.json" ]; then
        STACK_TARGET="$1"
      fi
      ;;
  esac
fi

if [ -n "$STACK_TARGET" ]; then
  set --
  while IFS= read -r _line || [ -n "$_line" ]; do
    set -- "$@" "$_line"
  done < "$ORIG_ARGS_FILE"
  rm -f "$ORIG_ARGS_FILE"
  "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_deb.sh" "$@"
  if (return 0 2>/dev/null); then return 0; else exit 0; fi
fi
rm -f "$ORIG_ARGS_FILE"

DEPS_PAIRS=''
if [ $# -gt 0 ]; then
  while [ $# -gt 0 ]; do
    _c="$1"
    _v='latest'
    if [ $# -ge 2 ]; then
      case "$2" in
        --*) shift ;;
        [0-9]*|latest|lts|stable|nightly|main|master|v[0-9]*) _v="$2"; shift 2 ;;
        *) shift ;;
      esac
    else
      shift
    fi
    DEPS_PAIRS="${DEPS_PAIRS}${_c}:${_v} "
  done
elif [ -f 'libscript.json' ] && command -v jq >/dev/null 2>&1; then
  DEPS_PAIRS=$("${LIBSCRIPT_ROOT_DIR}/engine/solver/resolve_stack.sh" 'libscript.json' 2>/dev/null | jq -r '.selected[] | "\(.name):\(.version // "latest")"' 2>/dev/null | tr '\n' ' ')
else
  DEPS_PAIRS='sqlite:latest '
fi

ADHOC_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_adhoc_deb.XXXXXX")
APP_SLUG=$(printf '%s' "$APP_NAME" | tr '[:upper:]_' '[:lower:]-' | sed 's/[^a-z0-9.-]/-/g; s/-\{2,\}/-/g; s/^-//; s/-$//')
[ -z "$APP_SLUG" ] && APP_SLUG='libscript-deployment'

FEATURES_JSON='['
CHAINED_JSON='['
_first=1
for _pair in $DEPS_PAIRS; do
  _comp="${_pair%%:*}"
  _ver="${_pair#*:}"
  [ -z "$_comp" ] && continue
  if [ "$_first" -eq 0 ]; then
    FEATURES_JSON="${FEATURES_JSON},"
    CHAINED_JSON="${CHAINED_JSON},"
  fi
  _first=0
  FEATURES_JSON="${FEATURES_JSON}{\"id\":\"feat_${_comp}\",\"title\":\"Install ${_comp} (${_ver})\",\"description\":\"LibScript managed ${_comp} component (${_ver})\",\"default_enabled\":true}"
  CHAINED_JSON="${CHAINED_JSON}{\"id\":\"${_comp}\",\"component\":\"${_comp}\",\"version\":\"${_ver}\",\"title\":\"${_comp} (${_ver})\",\"required\":true}"
done
FEATURES_JSON="${FEATURES_JSON}]"
CHAINED_JSON="${CHAINED_JSON}]"

if [ -n "${LICENSE_PATH:-}" ] && [ -f "$LICENSE_PATH" ]; then
  cp -f "$LICENSE_PATH" "${ADHOC_DIR}/LICENSE.txt"
fi

_topo='suite_orchestrator'
[ "${MULTI_PACKAGE:-1}" = '0' ] && _topo='monolithic'

jq -n \
  --arg app_id "$APP_SLUG" \
  --arg app_title "$APP_NAME" \
  --arg version "$APP_VERSION" \
  --arg manufacturer "$APP_PUBLISHER" \
  --arg website "${APP_URL:-https://github.com/SamuelMarks/libscript}" \
  --arg welcome "${WELCOME_TEXT:-Welcome to ${APP_NAME}}" \
  --arg topo "$_topo" \
  --argjson features "$FEATURES_JSON" \
  --argjson chained "$CHAINED_JSON" \
  '{
    app_id: $app_id,
    app_title: $app_title,
    version: $version,
    manufacturer: $manufacturer,
    website: $website,
    welcome_text: $welcome,
    linux_package_topology: $topo,
    install_dir_default: ("/opt/libscript/" + $app_id),
    features: $features,
    chained_packages: $chained
  }' > "${ADHOC_DIR}/packaging.json"

set -- "${ADHOC_DIR}/packaging.json"
if [ -n "${OUT_DIR:-}" ] && [ "$(basename -- "${OUT_FILE:-}")" = 'LibScriptInstaller' ]; then
  set -- "$@" --out-dir "$OUT_DIR"
else
  FINAL_DEB="$OUT_FILE"
  case "$FINAL_DEB" in *.deb) ;; *) FINAL_DEB="${FINAL_DEB}.deb" ;; esac
  set -- "$@" --out "$FINAL_DEB"
fi

if [ "${MULTI_PACKAGE:-1}" = '1' ]; then
  set -- "$@" --multi-package
else
  set -- "$@" --monolithic
fi

if [ "${OFFLINE:-0}" = '1' ]; then
  set -- "$@" --offline
  [ -n "${CACHE_DIR:-}" ] && set -- "$@" --cache-dir "$CACHE_DIR"
elif [ "${ONLINE_REMOTE_REPO:-0}" = '1' ]; then
  set -- "$@" --online-remote-repo
  [ -n "${REPO_BASE_URL:-}" ] && set -- "$@" --repo-base-url "$REPO_BASE_URL"
else
  set -- "$@" --online
fi

[ -n "${TARGET_ARCH:-}" ] && set -- "$@" --arch "$TARGET_ARCH"
[ -n "${APP_PAYLOAD_DIR:-}" ] && set -- "$@" --app-payload-dir "$APP_PAYLOAD_DIR"
[ -n "${GPG_KEY:-}" ] && set -- "$@" --gpg-key "$GPG_KEY"
[ "${WITH_REPO:-0}" = '1' ] && set -- "$@" --with-repo
[ "${USE_REMOTE_LINUX:-0}" = '1' ] && set -- "$@" --use-remote-linux
[ "${FORCE_CROSS:-0}" = '1' ] && set -- "$@" --force-cross
[ "${LIBSCRIPT_FAST_SMOKE_PAYLOAD:-0}" = '1' ] && set -- "$@" --fast-smoke
[ "${install_scope:-perMachine}" = 'perUser' ] && set -- "$@" --user-mode

"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_deb.sh" "$@"
rm -rf "$ADHOC_DIR"
if (return 0 2>/dev/null); then return 0; else exit 0; fi
