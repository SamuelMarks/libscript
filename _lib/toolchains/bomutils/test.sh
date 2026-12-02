#!/bin/sh
# ## Overview
# Roundtrip smoke test suite for the bomutils component (mkbom & lsbom).
#
# ## Usage
# ./_lib/toolchains/bomutils/test.sh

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

_bom_td="${TMPDIR:-/tmp}/ls_bom_test_$$"
rm -rf "$_bom_td"
mkdir -p "$_bom_td/root/opt/demo"
printf 'bom-payload-ok\n' > "$_bom_td/root/opt/demo/hello.txt"

mkbom "$_bom_td/root" "$_bom_td/Package.bom"
if [ ! -s "$_bom_td/Package.bom" ]; then
  rm -rf "$_bom_td"
  printf '[FAIL] mkbom did not emit a non-empty Bom file.\n' >&2
  exit 1
fi
if ! lsbom "$_bom_td/Package.bom" | grep -q 'hello.txt'; then
  rm -rf "$_bom_td"
  printf '[FAIL] lsbom output missing expected payload entry hello.txt.\n' >&2
  exit 1
fi
rm -rf "$_bom_td"
printf '[PASS] bomutils roundtrip (mkbom + lsbom) verified.\n'
