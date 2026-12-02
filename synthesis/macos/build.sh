#!/bin/sh
# ## Overview
# Unified batch builder for macOS .pkg and .dmg installers mirroring synthesis/msi/build.sh,
# supporting --online-only, --offline-only, --format pkg|dmg|both, and --out-dir.
#
# ## Usage
# ./synthesis/macos/build.sh [--target <dir_or_json>] [--online-only|--offline-only] [--format <pkg|dmg|both>] [--out-dir <dir>]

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

TARGET_SPEC="${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx"
BUILD_ONLINE=1
BUILD_OFFLINE=1
FORMAT='both'
OUT_DIR="${LIBSCRIPT_ROOT_DIR}/dist/macos"
FAST_SMOKE="${LIBSCRIPT_FAST_SMOKE_PAYLOAD:-0}"

# ## show_help
# Displays CLI options for batch macOS .pkg and .dmg synthesis.
show_help() {
  printf 'Usage: %s [--target <dir_or_json>] [--online-only|--offline-only] [--format <pkg|dmg|both>] [--out-dir <dir>] [--fast-smoke]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --target) TARGET_SPEC="$2"; shift 2 ;;
    --target=*) TARGET_SPEC="${1#*=}"; shift ;;
    --online-only) BUILD_ONLINE=1; BUILD_OFFLINE=0; shift ;;
    --offline-only) BUILD_ONLINE=0; BUILD_OFFLINE=1; shift ;;
    --format) FORMAT="$2"; shift 2 ;;
    --format=*) FORMAT="${1#*=}"; shift ;;
    --out-dir) OUT_DIR="$2"; shift 2 ;;
    --out-dir=*) OUT_DIR="${1#*=}"; shift ;;
    --fast-smoke) FAST_SMOKE=1; shift ;;
    -*)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
    *)
      TARGET_SPEC="$1"
      shift
      ;;
  esac
done

mkdir -p "$OUT_DIR"

# ## build_for_variant
# Builds requested .pkg and/or .dmg artifacts for variant $1 (online or offline).
build_for_variant() {
  _v="$1"
  _extra=''
  [ "$FAST_SMOKE" = '1' ] && _extra='--fast-smoke'
  if [ "$FORMAT" = 'pkg' ] || [ "$FORMAT" = 'both' ]; then
    # shellcheck disable=SC2086
    "${SCRIPT_DIR}/build_pkg.sh" "$TARGET_SPEC" --variant "$_v" --out-dir "$OUT_DIR" $_extra
  fi
  if [ "$FORMAT" = 'dmg' ] || [ "$FORMAT" = 'both' ]; then
    # shellcheck disable=SC2086
    "${SCRIPT_DIR}/build_dmg.sh" "$TARGET_SPEC" --variant "$_v" --out-dir "$OUT_DIR" $_extra
  fi
}

if [ "$BUILD_ONLINE" -eq 1 ]; then
  build_for_variant 'online'
fi
if [ "$BUILD_OFFLINE" -eq 1 ]; then
  build_for_variant 'offline'
fi

printf '[PASS] Unified macOS build completed in %s\n' "$OUT_DIR"
exit 0
