#!/bin/sh
# ## Overview
# Unified Linux packaging dispatcher building `.deb`, `.rpm`, and `.apk` stack suites
# (and optional APT/DNF/APK repositories) in a single invocation.
#
# ## Usage
# ./synthesis/linux/build.sh <TARGET_DIR_OR_PACKAGING_JSON> [--format deb|rpm|apk|all] [--out-dir <dir>] [OPTIONS]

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

FMT_SEL='all'
OUT_BASE="${LIBSCRIPT_ROOT_DIR}/dist/linux"
HAS_EXPLICIT_OUT=0

# ## show_help
# Displays CLI options for synthesis/linux/build.sh.
show_help() {
  printf 'Usage: %s <TARGET_DIR_OR_PACKAGING_JSON> [--format deb|rpm|apk|all] [--out-dir <dir>] [--online|--offline]\n' "$(basename "$THIS_FILE")"
  exit 0
}

ARGS_TMP=$(mktemp "${TMPDIR:-/tmp}/ls_lnx_bld_args.XXXXXX")
trap 'rm -f "$ARGS_TMP"' EXIT INT TERM

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --format) FMT_SEL="$2"; shift 2 ;;
    --format=*) FMT_SEL="${1#*=}"; shift ;;
    --out-dir) OUT_BASE="$2"; shift 2 ;;
    --out-dir=*) OUT_BASE="${1#*=}"; shift ;;
    --out|--output|--out-file)
      HAS_EXPLICIT_OUT=1
      printf '%s\n%s\n' "$1" "$2" >> "$ARGS_TMP"
      shift 2
      ;;
    --out=*|--output=*|--out-file=*)
      HAS_EXPLICIT_OUT=1
      printf '%s\n' "$1" >> "$ARGS_TMP"
      shift
      ;;
    *)
      printf '%s\n' "$1" >> "$ARGS_TMP"
      shift
      ;;
  esac
done

set --
while IFS= read -r _ln || [ -n "$_ln" ]; do
  set -- "$@" "$_ln"
done < "$ARGS_TMP"

FMTS="$FMT_SEL"
[ "$FMT_SEL" = 'all' ] && FMTS='deb rpm apk'

for _f in $FMTS; do
  if [ "$HAS_EXPLICIT_OUT" -eq 1 ] && [ "$FMT_SEL" != 'all' ]; then
    "${SCRIPT_DIR}/build_${_f}.sh" "$@"
  else
    "${SCRIPT_DIR}/build_${_f}.sh" "$@" --out-dir "${OUT_BASE}/${_f}"
  fi
done
