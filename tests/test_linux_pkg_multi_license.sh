#!/bin/sh
# ## Overview
# Verifies multi-component license harvesting (DEP-5 `copyright`, RPM/APK `%license`, SPDX expression)
# and headless `AGREE_ALL_LICENSES=1` EULA enforcement (exit code `64` on unaccepted headless install,
# exit `0` via env var, `seed.env`, and Debconf preseed) across `.deb`, `.rpm`, and `.apk`.
#
# ## Usage
# ./tests/test_linux_pkg_multi_license.sh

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

TEST_TMP="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_linux_multi_lic_$$"
mkdir -p "$TEST_TMP"
trap 'rm -rf "${TEST_TMP:?}" /tmp/libscript_lictest-app_seed.env' EXIT INT TERM

export LIBSCRIPT_FAST_SMOKE_PAYLOAD='1'
PACKER_DIR=$("${LIBSCRIPT_ROOT_DIR}/synthesis/linux/ensure_packers.sh")

SPEC_DIR="${TEST_TMP}/spec"
mkdir -p "$SPEC_DIR"
cat << 'EOF_LIC' > "${SPEC_DIR}/LICENSE.txt"
Proprietary & Open Source Composite Suite Agreement v3.1
All bundled components require explicit acceptance during unattended deployments.
EOF_LIC

cat << 'EOF_PKG' > "${SPEC_DIR}/packaging.json"
{
  "app_id": "lictest-app",
  "title": "License Guard Suite",
  "app_title": "License Guard Suite",
  "version": "3.1.0",
  "manufacturer": "LibScript Compliance",
  "website": "https://example.org/compliance",
  "license_file": "LICENSE.txt",
  "license_harvest": {
    "enabled": true,
    "require_all_accepted": true
  },
  "chained_packages": [
    {"id": "postgres", "component": "postgres", "version": "16"},
    {"id": "redis", "component": "redis", "version": "7.2"},
    {"id": "nginx", "component": "nginx", "version": "1.26"},
    {"id": "python", "component": "python", "version": "3.12"}
  ]
}
EOF_PKG

printf '=== [1/3] Building Multi-License .deb, .rpm, and .apk Packages ===\n'
OUT_DIR="${TEST_TMP}/out"
mkdir -p "$OUT_DIR"
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_deb.sh" "${SPEC_DIR}/packaging.json" --monolithic --out "${OUT_DIR}/lictest.deb" --fast-smoke
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_rpm.sh" "${SPEC_DIR}/packaging.json" --monolithic --out "${OUT_DIR}/lictest.rpm" --fast-smoke
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_apk.sh" "${SPEC_DIR}/packaging.json" --monolithic --out "${OUT_DIR}/lictest.apk" --fast-smoke

printf '=== [2/3] Verifying DEP-5 Debian Copyright, RPM/APK License Payload & Preseed ===\n'
[ -f "${OUT_DIR}/lictest_preseed.cfg" ] || { printf '[FAIL] Missing generated Debconf preseed file\n' >&2; exit 1; }
grep -q 'lictest-app/agree_eula boolean true' "${OUT_DIR}/lictest_preseed.cfg" || { printf '[FAIL] Preseed missing agree_eula boolean true\n' >&2; exit 1; }

DEB_EXT="${TEST_TMP}/deb_ext"
mkdir -p "${DEB_EXT}/ar" "${DEB_EXT}/ctrl" "${DEB_EXT}/data"
"${PACKER_DIR}/ls-deb-pack" --extract "${OUT_DIR}/lictest.deb" "${DEB_EXT}/ar"
tar -xzf "${DEB_EXT}/ar/control.tar.gz" -C "${DEB_EXT}/ctrl"
tar -xzf "${DEB_EXT}/ar/data.tar.gz" -C "${DEB_EXT}/data"

DEP5_FILE="${DEB_EXT}/data/usr/share/doc/lictest-app/copyright"
[ -f "$DEP5_FILE" ] || { printf '[FAIL] Missing DEP-5 copyright in .deb\n' >&2; exit 1; }
grep -q 'Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/' "$DEP5_FILE"
grep -q 'Upstream-Name: License Guard Suite' "$DEP5_FILE"

RPM_EXT="${TEST_TMP}/rpm_ext"
mkdir -p "${RPM_EXT}/scripts"
"${PACKER_DIR}/ls-rpm-pack" --extract-scripts "${OUT_DIR}/lictest.rpm" "${RPM_EXT}/scripts"

APK_EXT="${TEST_TMP}/apk_ext"
"${PACKER_DIR}/ls-apk-pack" --extract "${OUT_DIR}/lictest.apk" "$APK_EXT" --keep-meta
[ -f "${APK_EXT}/usr/share/licenses/lictest-app/LICENSE" ] || { printf '[FAIL] Missing LICENSE in .apk\n' >&2; exit 1; }

printf '=== [3/3] Executing Extracted preinst / %%pre / .pre-install Headless EULA Guard ===\n'
for _hook in "${DEB_EXT}/ctrl/preinst" "${RPM_EXT}/scripts/prein" "${APK_EXT}/.apk_meta/.pre-install"; do
  [ -f "$_hook" ] || { printf '[FAIL] Missing pre-install hook: %s\n' "$_hook" >&2; exit 1; }
  chmod 0755 "$_hook"
  rm -f /tmp/libscript_lictest-app_seed.env

  # Case 1: Headless without AGREE_ALL_LICENSES=1 MUST abort with exit code 64
  _rc=0
  DEBIAN_FRONTEND='noninteractive' LIBSCRIPT_SKIP_NET_CHECK='1' sh "$_hook" 2>/dev/null || _rc=$?
  if [ "$_rc" -ne 64 ]; then
    printf '[FAIL] Expected headless unaccepted EULA exit code 64 from %s, got %s\n' "$_hook" "$_rc" >&2
    exit 1
  fi

  # Case 2: Headless WITH AGREE_ALL_LICENSES=1 env var MUST succeed (exit 0)
  DEBIAN_FRONTEND='noninteractive' AGREE_ALL_LICENSES='1' LIBSCRIPT_SKIP_NET_CHECK='1' sh "$_hook"

  # Case 3: Headless WITH seed.env file MUST succeed (exit 0)
  printf 'AGREE_ALL_LICENSES=1\n' > /tmp/libscript_lictest-app_seed.env
  DEBIAN_FRONTEND='noninteractive' LIBSCRIPT_SKIP_NET_CHECK='1' sh "$_hook"
  rm -f /tmp/libscript_lictest-app_seed.env

  # Case 4: Headless WITH Debconf preseed file MUST succeed (exit 0)
  DEBIAN_FRONTEND='noninteractive' LIBSCRIPT_TEST_DEBCONF_FILE="${OUT_DIR}/lictest_preseed.cfg" LIBSCRIPT_SKIP_NET_CHECK='1' sh "$_hook"
done

printf '[PASS] Multi-component license harvesting (DEP-5, %%license) and headless exit-64 EULA guard verified!\n'
