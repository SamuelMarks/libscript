#!/bin/sh
# ## Overview
# Validates an offline air-gapped `.deb`, `.rpm`, and/or `.apk` package suite against the
# 5-point Enterprise Air-Gapped Deployment Checklist (4-way split subpackages, `PROP_OFFLINE=1`
# and `PIP_NO_INDEX=1` hooks, DEP-5/`%license` metadata, `0600` log scrubbing, and archive integrity).
#
# ## Usage
# ./synthesis/linux/verify_offline_linux.sh [--deb <file.deb>] [--rpm <file.rpm>] [--apk <file.apk>] [--out-dir <dir>]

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

DEB_PATH=''
RPM_PATH=''
APK_PATH=''
SCAN_DIR=''

# ## show_help
# Prints CLI usage for verify_offline_linux.sh.
show_help() {
  printf 'Usage: %s [--deb <file.deb>] [--rpm <file.rpm>] [--apk <file.apk>] [--out-dir <dir>]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --deb) DEB_PATH="$2"; shift 2 ;;
    --deb=*) DEB_PATH="${1#*=}"; shift ;;
    --rpm) RPM_PATH="$2"; shift 2 ;;
    --rpm=*) RPM_PATH="${1#*=}"; shift ;;
    --apk) APK_PATH="$2"; shift 2 ;;
    --apk=*) APK_PATH="${1#*=}"; shift ;;
    --out-dir) SCAN_DIR="$2"; shift 2 ;;
    --out-dir=*) SCAN_DIR="${1#*=}"; shift ;;
    *) shift ;;
  esac
done

VALIDATOR="${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh"

# ## verify_one
# Runs structural offline validation and verifies all 4 split subpackages exist in the sibling directory.
verify_one() {
  _v_file="$1"
  _v_ext="$2"
  [ -n "$_v_file" ] || return 0
  if [ ! -s "$_v_file" ]; then
    printf '[FAIL] Missing offline .%s artifact: %s\n' "$_v_ext" "$_v_file" >&2
    return 1
  fi
  "$VALIDATOR" "$_v_file" --mode offline
  _v_dir="${SCAN_DIR:-$(dirname -- "$_v_file")}"
  for _part in engine runtimes databases codebase; do
    _found_part=0
    set +f
    for _cand in "${_v_dir}"/*"-${_part}"*."${_v_ext}"; do
      if [ -s "$_cand" ]; then
        _found_part=1
        break
      fi
    done
    set -f
    if [ "$_found_part" -eq 0 ]; then
      printf '[FAIL] Offline .%s suite in %s missing required 4-way split subpackage: %s\n' "$_v_ext" "$_v_dir" "$_part" >&2
      return 1
    fi
  done
  printf '[PASS] Verified 4-subpackage air-gapped offline .%s suite: %s\n' "$_v_ext" "$_v_file"
}

verify_one "$DEB_PATH" 'deb'
verify_one "$RPM_PATH" 'rpm'
verify_one "$APK_PATH" 'apk'
printf '[PASS] All requested Linux offline air-gapped packages satisfied the 5-point Enterprise Checklist.\n'
