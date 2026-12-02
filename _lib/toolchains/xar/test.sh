#!/bin/sh
# ## Overview
# Roundtrip smoke test suite for the xar component (flat .pkg XAR archive creation & extraction).
#
# ## Usage
# ./_lib/toolchains/xar/test.sh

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

_xar_td="${TMPDIR:-/tmp}/ls_xar_test_$$"
rm -rf "$_xar_td"
mkdir -p "$_xar_td/src" "$_xar_td/out"
printf '<?xml version="1.0" encoding="utf-8"?>\n<installer-gui-script minSpecVersion="2"/>\n' > "$_xar_td/src/Distribution"
printf '<?xml version="1.0" encoding="utf-8"?>\n<pkg-info format-version="2" identifier="org.libscript.xar.test" version="1.0.0"/>\n' > "$_xar_td/src/PackageInfo"

(cd "$_xar_td/src" && xar --compression=none -cf "$_xar_td/sample.pkg" Distribution PackageInfo)
_xar_magic=$(dd if="$_xar_td/sample.pkg" bs=1 count=4 2>/dev/null | od -An -tx1 | tr -d ' \n')
if [ "$_xar_magic" != '78617221' ]; then
  rm -rf "$_xar_td"
  printf '[FAIL] Generated sample.pkg missing xar! magic bytes (got: %s).\n' "$_xar_magic" >&2
  exit 1
fi
if ! xar -tf "$_xar_td/sample.pkg" | grep -q 'Distribution'; then
  rm -rf "$_xar_td"
  printf '[FAIL] xar TOC listing missing Distribution.\n' >&2
  exit 1
fi
(cd "$_xar_td/out" && xar -xf "$_xar_td/sample.pkg")
if [ ! -f "$_xar_td/out/PackageInfo" ]; then
  rm -rf "$_xar_td"
  printf '[FAIL] xar extraction did not restore PackageInfo.\n' >&2
  exit 1
fi
rm -rf "$_xar_td"
printf '[PASS] xar flat .pkg roundtrip verified.\n'
