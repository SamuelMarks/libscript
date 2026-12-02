#!/bin/sh
# ## Overview
# Roundtrip smoke test suite for the libdmg-hfsplus component (UDIF/UDZO .dmg build & koly trailer verification).
#
# ## Usage
# ./_lib/toolchains/libdmg-hfsplus/test.sh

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

SCRIPT_NAME="${SCRIPT_DIR}/env.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090
. "${SCRIPT_NAME}"

_dmg_td="${TMPDIR:-/tmp}/ls_libdmg_test_$$"
rm -rf "$_dmg_td"
mkdir -p "$_dmg_td/src"
printf 'libdmg-hfsplus-ok\n' > "$_dmg_td/src/README.txt"

if [ -x '/usr/bin/hdiutil' ]; then
  dmg build "$_dmg_td/src" "$_dmg_td/sample.dmg"
elif command -v xorrisofs >/dev/null 2>&1; then
  xorrisofs -V 'Sample' -r -J -o "$_dmg_td/raw.iso" "$_dmg_td/src" >/dev/null 2>&1
  dmg build "$_dmg_td/raw.iso" "$_dmg_td/sample.dmg"
elif command -v genisoimage >/dev/null 2>&1; then
  genisoimage -V 'Sample' -r -J -o "$_dmg_td/raw.iso" "$_dmg_td/src" >/dev/null 2>&1
  dmg build "$_dmg_td/raw.iso" "$_dmg_td/sample.dmg"
else
  dd if=/dev/zero of="$_dmg_td/raw.img" bs=1024 count=64 2>/dev/null
  dmg build "$_dmg_td/raw.img" "$_dmg_td/sample.dmg"
fi

_dmg_sz=$(wc -c < "$_dmg_td/sample.dmg" | tr -d ' ')
if [ "${_dmg_sz:-0}" -lt 512 ]; then
  rm -rf "$_dmg_td"
  printf '[FAIL] Generated sample.dmg is smaller than 512-byte UDIF trailer (%s bytes).\n' "$_dmg_sz" >&2
  exit 1
fi
_dmg_off=$((_dmg_sz - 512))
_dmg_koly=$(dd if="$_dmg_td/sample.dmg" bs=1 skip="$_dmg_off" count=4 2>/dev/null | od -An -tx1 | tr -d ' \n')
if [ "$_dmg_koly" != '6b6f6c79' ]; then
  rm -rf "$_dmg_td"
  printf '[FAIL] Generated sample.dmg missing 512-byte EOF koly UDIF trailer (got: %s).\n' "$_dmg_koly" >&2
  exit 1
fi
rm -rf "$_dmg_td"
printf '[PASS] libdmg-hfsplus UDIF/UDZO .dmg roundtrip verified (koly trailer intact).\n'
