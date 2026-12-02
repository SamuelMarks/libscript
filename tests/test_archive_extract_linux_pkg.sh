#!/bin/sh
# ## Overview
# Verifies Tier 0 (`engine/common/extract.sh`) rootless archive extraction (`libscript_extract_archive`)
# across `.deb`, `.rpm`, and `.apk` binary packages via both file extensions and magic-byte headers,
# including automatic executable linking into `<dest>/bin` and `2x` idempotency.
#
# ## Usage
# ./tests/test_archive_extract_linux_pkg.sh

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

TEST_TMP="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_extract_linux_pkg_$$"
mkdir -p "$TEST_TMP"
trap 'rm -rf "${TEST_TMP:?}"' EXIT INT TERM

# Ensure cross-OS packers exist in LIBSCRIPT_HOME so T0 extract.sh discovers them without upward imports
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/ensure_packers.sh" >/dev/null

STAGE="${TEST_TMP}/stage"
mkdir -p "${STAGE}/usr/bin" "${STAGE}/opt/libscript/demo/bin"
cat << 'EOF_BIN1' > "${STAGE}/usr/bin/hello-linux"
#!/bin/sh
printf 'HELLO_LINUX_OK\n'
EOF_BIN1
cat << 'EOF_BIN2' > "${STAGE}/opt/libscript/demo/bin/demo-cli"
#!/bin/sh
printf 'DEMO_CLI_OK\n'
EOF_BIN2
chmod 0755 "${STAGE}/usr/bin/hello-linux" "${STAGE}/opt/libscript/demo/bin/demo-cli"

PKGS="${TEST_TMP}/pkgs"
mkdir -p "$PKGS"
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/_pack_archive.sh" --format 'deb' --out "${PKGS}/demo.deb" --name 'demo-pkg' --version '1.0.0' --root-dir "$STAGE"
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/_pack_archive.sh" --format 'rpm' --out "${PKGS}/demo.rpm" --name 'demo-pkg' --version '1.0.0' --root-dir "$STAGE"
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/_pack_archive.sh" --format 'apk' --out "${PKGS}/demo.apk" --name 'demo-pkg' --version '1.0.0' --root-dir "$STAGE"

EXTRACTOR="${LIBSCRIPT_ROOT_DIR}/engine/common/extract.sh"

for _fmt in deb rpm apk; do
  _dst="${TEST_TMP}/ext_${_fmt}"
  "$EXTRACTOR" "${PKGS}/demo.${_fmt}" "$_dst"
  # Repeat 2x for idempotency
  "$EXTRACTOR" "${PKGS}/demo.${_fmt}" "$_dst"

  if [ ! -x "${_dst}/bin/hello-linux" ] || [ ! -x "${_dst}/bin/demo-cli" ]; then
    printf '[FAIL] T0 extract.sh failed to unpack and link executables for .%s\n' "$_fmt" >&2
    exit 1
  fi
  _out1=$("${_dst}/bin/hello-linux")
  _out2=$("${_dst}/bin/demo-cli")
  [ "$_out1" = 'HELLO_LINUX_OK' ] || { printf '[FAIL] Unexpected hello-linux output on .%s: %s\n' "$_fmt" "$_out1" >&2; exit 1; }
  [ "$_out2" = 'DEMO_CLI_OK' ] || { printf '[FAIL] Unexpected demo-cli output on .%s: %s\n' "$_fmt" "$_out2" >&2; exit 1; }
done

# Also verify extensionless magic-byte detection for .deb (213c6172) and .rpm (edabeedb)
cp -f "${PKGS}/demo.deb" "${PKGS}/raw_deb_blob"
cp -f "${PKGS}/demo.rpm" "${PKGS}/raw_rpm_blob"
"$EXTRACTOR" "${PKGS}/raw_deb_blob" "${TEST_TMP}/magic_deb"
"$EXTRACTOR" "${PKGS}/raw_rpm_blob" "${TEST_TMP}/magic_rpm"
[ -x "${TEST_TMP}/magic_deb/bin/hello-linux" ] || { printf '[FAIL] Magic-byte .deb extraction failed\n' >&2; exit 1; }
[ -x "${TEST_TMP}/magic_rpm/bin/hello-linux" ] || { printf '[FAIL] Magic-byte .rpm extraction failed\n' >&2; exit 1; }

printf '[PASS] Rootless T0 extraction (libscript_extract_archive) verified for .deb, .rpm, and .apk!\n'
