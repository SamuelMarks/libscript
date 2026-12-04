#!/bin/sh
# ## Overview
# Format driver for `libscript.sh package-as pkg`, routing full-stack `packaging.json` targets and
# ad-hoc `<component> [version]` lists through the unified `synthesis/macos/build_pkg.sh` pipeline
# (supporting `--online`, `--online-remote-pkgs`, `--offline`, cross-OS `bomutils`+`xar`, and native `productbuild`).
#
# ## Usage
# ./libscript.sh package-as pkg [TARGET_OR_OPTIONS] [COMPONENT VERSION ...]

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

# ## show_pkg_format_help
# Prints CLI usage options for the macOS .pkg format driver.
show_pkg_format_help() {
  printf '%s\n' 'Usage: libscript.sh package-as pkg [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]'
  printf '%s\n' 'Options: --online | --offline | --online-remote-pkgs --pkg-base-url <url> | --out <file.pkg> | --app-name <name> | --app-version <ver> | --bundle-id <id>'
}

case "${1:-}" in
  --help|-h|'/?'|'-?')
    show_pkg_format_help
    if (return 0 2>/dev/null); then return 0; else exit 0; fi
    ;;
esac

ORIG_ARGS_FILE=$(mktemp "${TMPDIR:-/tmp}/ls_pkg_fmt_args.XXXXXX")
for _a in "$@"; do
  printf '%s\n' "$_a" >> "$ORIG_ARGS_FILE"
done

_ls_src_this="${THIS_FILE:-}"
_ls_src_dir="${SCRIPT_DIR:-}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/synthesis/formats/_common_installer_args.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
[ -n "${_ls_src_this:-}" ] && THIS_FILE="$_ls_src_this"
[ -n "${_ls_src_dir:-}" ] && SCRIPT_DIR="$_ls_src_dir"

# Check if first positional argument or --profile points to an existing stack/packaging.json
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
  "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "$@"
  if (return 0 2>/dev/null); then return 0; else exit 0; fi
fi
rm -f "$ORIG_ARGS_FILE"

# Synthesize declarative packaging.json for ad-hoc component/version pairs
FINAL_PKG="$OUT_FILE"
case "$FINAL_PKG" in
  *.pkg) ;;
  *) FINAL_PKG="${FINAL_PKG}.pkg" ;;
esac

DEPS_PAIRS=''
if [ $# -gt 0 ]; then
  while [ $# -gt 0 ]; do
    _c="$1"
    _v='latest'
    if [ $# -ge 2 ]; then
      case "$2" in
        --*) shift ;;
        *) _v="$2"; shift 2 ;;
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

ADHOC_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_adhoc_pkg.XXXXXX")
APP_SLUG=$(printf '%s' "$APP_NAME" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9._-]/-/g')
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
  CHAINED_JSON="${CHAINED_JSON}{\"id\":\"${_comp}\",\"component\":\"${_comp}\",\"version\":\"${_ver}\",\"title\":\"${_comp} (${_ver})\",\"required\":false}"
done
FEATURES_JSON="${FEATURES_JSON}]"
CHAINED_JSON="${CHAINED_JSON}]"

if [ -n "${LICENSE_PATH:-}" ] && [ -f "$LICENSE_PATH" ]; then
  cp -f "$LICENSE_PATH" "${ADHOC_DIR}/LICENSE.txt"
fi

jq -n \
  --arg app_id "$APP_SLUG" \
  --arg app_title "$APP_NAME" \
  --arg version "$APP_VERSION" \
  --arg manufacturer "$APP_PUBLISHER" \
  --arg website "$APP_URL" \
  --arg bundle_id "$BUNDLE_ID" \
  --arg welcome "${WELCOME_TEXT:-Welcome to ${APP_NAME}}" \
  --argjson features "$FEATURES_JSON" \
  --argjson chained "$CHAINED_JSON" \
  '{
    app_id: $app_id,
    app_title: $app_title,
    version: $version,
    manufacturer: $manufacturer,
    website: $website,
    macos_bundle_id: $bundle_id,
    welcome_text: $welcome,
    install_dir_default: ("/Library/LibScript/" + $app_id),
    features: $features,
    chained_packages: $chained
  }' > "${ADHOC_DIR}/packaging.json"

set -- "${ADHOC_DIR}/packaging.json" --out "$FINAL_PKG" --bundle-id "$BUNDLE_ID"
if [ "${OFFLINE:-0}" = '1' ]; then
  set -- "$@" --offline
  if [ -n "${CACHE_DIR:-}" ]; then
    set -- "$@" --cache-dir "$CACHE_DIR"
  fi
elif [ "${ONLINE_REMOTE_PKGS:-0}" = '1' ]; then
  set -- "$@" --online-remote-pkgs --pkg-base-url "$PKG_BASE_URL"
else
  set -- "$@" --online
fi
[ -n "${LIBSCRIPT_CLI_VARIANT:-${LIBSCRIPT_VARIANT:-}}" ] && set -- "$@" --variant "${LIBSCRIPT_CLI_VARIANT:-${LIBSCRIPT_VARIANT}}"
[ -n "${LIBSCRIPT_PKG_MGR:-}" ] && set -- "$@" --pkg-mgr "${LIBSCRIPT_PKG_MGR}"
[ -n "${SIGN_IDENTITY:-}" ] && set -- "$@" --sign-identity "$SIGN_IDENTITY"
[ -n "${NOTARIZE_PROFILE:-}" ] && set -- "$@" --notarize-profile "$NOTARIZE_PROFILE"
[ "${USE_REMOTE_MACOS:-0}" = '1' ] && set -- "$@" --use-remote-macos
[ "${LIBSCRIPT_FAST_SMOKE_PAYLOAD:-0}" = '1' ] && set -- "$@" --fast-smoke

"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "$@"
rm -rf "$ADHOC_DIR"
printf 'Created %s\n' "$FINAL_PKG"
if (return 0 2>/dev/null); then return 0; else exit 0; fi
