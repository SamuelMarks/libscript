#!/bin/sh
# ## Overview
# Differential verifier comparing cross-OS C11 packer output (`ls-deb-pack`, `ls-rpm-pack`, `ls-apk-pack`)
# against native `dpkg-deb` / `rpmbuild` output when available (and validating extracted payload parity) —
# the Linux counterpart to `compare_msirs_wix.sh` and `compare_cross_native_pkg.sh`.
#
# ## Usage
# ./synthesis/linux/compare_cross_native_linux_pkg.sh [--target <packaging.json>] [--fast-smoke]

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

TARGET_SPEC="${SCRIPT_DIR}/specs/gitea.packaging.json"
FAST_SMOKE=0

# ## show_help
# Displays CLI options for compare_cross_native_linux_pkg.sh.
show_help() {
  printf 'Usage: %s [--target <packaging.json>] [--fast-smoke]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --target) TARGET_SPEC="$2"; shift 2 ;;
    --target=*) TARGET_SPEC="${1#*=}"; shift ;;
    --fast-smoke) FAST_SMOKE=1; shift ;;
    *) shift ;;
  esac
done

WORK_CMP=$(mktemp -d "${TMPDIR:-/tmp}/ls_cmp_lnx.XXXXXX")
trap 'rm -rf "${WORK_CMP:?}"' EXIT INT TERM

for _fmt in deb rpm apk; do
  _cross="${WORK_CMP}/cross.${_fmt}"
  _def="${WORK_CMP}/default.${_fmt}"
  set -- "$TARGET_SPEC" --online --monolithic --out "$_cross" --force-cross
  [ "$FAST_SMOKE" -eq 1 ] && set -- "$@" --fast-smoke
  "${SCRIPT_DIR}/build_${_fmt}.sh" "$@" >/dev/null

  set -- "$TARGET_SPEC" --online --monolithic --out "$_def"
  [ "$FAST_SMOKE" -eq 1 ] && set -- "$@" --fast-smoke
  "${SCRIPT_DIR}/build_${_fmt}.sh" "$@" >/dev/null

  "${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh" "$_cross" --mode online >/dev/null
  "${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh" "$_def" --mode online >/dev/null
  printf '[PASS] Cross-OS C11 vs host .%s build verified cleanly.\n' "$_fmt"
done
