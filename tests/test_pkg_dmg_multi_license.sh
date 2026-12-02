#!/bin/sh
# ## Overview
# Validates macOS `.pkg` and `.dmg` multi-license harvesting (`consolidated_eula` & `chained_dialogs`),
# UDIF SLA attachment, and unattended `COMMAND_LINE_INSTALL=1` `AGREE_ALL_LICENSES=1` CLI guard.
# ## Usage
# ./tests/test_pkg_dmg_multi_license.sh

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

TEST_TMP_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_pkg_multi_lic_$$"
mkdir -p "$TEST_TMP_DIR"

# ## cleanup
# Removes temporary license test directory on exit.
cleanup() {
  trap - EXIT INT TERM
  rm -rf "$TEST_TMP_DIR"
}
trap cleanup EXIT INT TERM

export LIBSCRIPT_FAST_SMOKE_PAYLOAD=1
printf '=== Testing macOS .pkg & .dmg Multi-License EULA, UDIF SLA & Headless Guard ===\n'

# 1. Harvest HTML, RTF, TXT, and UDIF SLA licenses for Open edX
LIC_DIR="${TEST_TMP_DIR}/licenses"
"${LIBSCRIPT_ROOT_DIR}/synthesis/msi/harvest_licenses.sh" \
  --manifest "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/packaging.json" \
  --output-dir "$LIC_DIR" \
  --format all >/dev/null

for _expected in \
  consolidated_license.html \
  consolidated_license.rtf \
  sla_license.plist \
  sla.r \
  mysql_license.html \
  redis_license.html \
  python_license.html; do
  if [ ! -s "${LIC_DIR}/${_expected}" ]; then
    printf '[FAIL] Missing harvested multi-license artifact: %s\n' "$_expected" >&2
    exit 1
  fi
done
if command -v plutil >/dev/null 2>&1; then
  plutil -lint "${LIC_DIR}/sla_license.plist" >/dev/null
elif command -v xmllint >/dev/null 2>&1; then
  xmllint --noout "${LIC_DIR}/sla_license.plist"
fi
printf '[PASS] Verified consolidated HTML/RTF, per-component HTML, and UDIF SLA plist/Rez artifacts.\n'

# 2. Test chained_dialogs / multi-component license mode in custom packaging.json
cat << 'EOF_CHAIN' > "${TEST_TMP_DIR}/chained_lic.packaging.json"
{
  "name": "lictest",
  "title": "LibScript Multi-License Suite",
  "version": "1.2.0",
  "license_mode": "chained_dialogs",
  "require_all_licenses_accepted": true,
  "chained_packages": [
    { "id": "mysql", "component": "mysql" },
    { "id": "redis", "component": "redis" }
  ]
}
EOF_CHAIN

TEST_PKG="${TEST_TMP_DIR}/lictest.pkg"
TEST_DMG="${TEST_TMP_DIR}/lictest.dmg"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "${TEST_TMP_DIR}/chained_lic.packaging.json" --online --out "$TEST_PKG" --fast-smoke >/dev/null
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_dmg.sh" "${TEST_TMP_DIR}/chained_lic.packaging.json" --online --out "$TEST_DMG" --fast-smoke >/dev/null
[ -s "$TEST_PKG" ] || { printf '[FAIL] Missing lictest.pkg\n' >&2; exit 1; }
[ -s "$TEST_DMG" ] || { printf '[FAIL] Missing lictest.dmg\n' >&2; exit 1; }

# 3. Expand .pkg, inspect Distribution <license>, and execute preinstall guard directly
EXP_DIR="${TEST_TMP_DIR}/expanded"
if command -v pkgutil >/dev/null 2>&1; then
  pkgutil --expand-full "$TEST_PKG" "$EXP_DIR"
else
  mkdir -p "$EXP_DIR"
  (cd "$EXP_DIR" && xar -xf "$TEST_PKG")
fi

grep -Fq '<license file="license.html"' "${EXP_DIR}/Distribution" || {
  printf '[FAIL] Distribution XML missing <license file="license.html">\n' >&2
  exit 1
}

if [ -d "${EXP_DIR}/engine.pkg/Scripts" ]; then
  SCR_DIR="${EXP_DIR}/engine.pkg/Scripts"
else
  SCR_DIR="${TEST_TMP_DIR}/scripts"
  mkdir -p "$SCR_DIR"
  if gzip -t "${EXP_DIR}/engine.pkg/Scripts" >/dev/null 2>&1; then
    (cd "$SCR_DIR" && gzip -dc "${EXP_DIR}/engine.pkg/Scripts" | cpio -idm >/dev/null 2>&1)
  else
    (cd "$SCR_DIR" && cpio -idm < "${EXP_DIR}/engine.pkg/Scripts" >/dev/null 2>&1)
  fi
fi

PREINSTALL="${SCR_DIR}/preinstall"
[ -x "$PREINSTALL" ] || chmod 0755 "$PREINSTALL"
MOCK_VOL="${TEST_TMP_DIR}/mock_vol"
mkdir -p "$MOCK_VOL"

# 3a. Must ABORT when COMMAND_LINE_INSTALL=1 and AGREE_ALL_LICENSES is omitted
rm -f '/tmp/libscript_lictest_seed.env'
_abort_rc=0
COMMAND_LINE_INSTALL=1 LIBSCRIPT_SKIP_NET_CHECK=1 "$PREINSTALL" "$TEST_PKG" "$MOCK_VOL" "$MOCK_VOL" >/dev/null 2>&1 || _abort_rc=$?
if [ "$_abort_rc" -eq 0 ]; then
  printf '[FAIL] preinstall did NOT abort when COMMAND_LINE_INSTALL=1 lacked AGREE_ALL_LICENSES=1!\n' >&2
  exit 1
fi
printf '[PASS] Verified COMMAND_LINE_INSTALL=1 aborts (exit=%s) without AGREE_ALL_LICENSES=1.\n' "$_abort_rc"

# 3b. Must PASS cleanly when AGREE_ALL_LICENSES=1 is supplied via env
COMMAND_LINE_INSTALL=1 AGREE_ALL_LICENSES=1 LIBSCRIPT_SKIP_NET_CHECK=1 "$PREINSTALL" "$TEST_PKG" "$MOCK_VOL" "$MOCK_VOL"
printf '[PASS] Verified COMMAND_LINE_INSTALL=1 succeeds cleanly with AGREE_ALL_LICENSES=1.\n'

# 3c. Must PASS cleanly when AGREE_ALL_LICENSES=1 is supplied via seed file
printf 'AGREE_ALL_LICENSES=1\n' > '/tmp/libscript_lictest_seed.env'
COMMAND_LINE_INSTALL=1 LIBSCRIPT_SKIP_NET_CHECK=1 "$PREINSTALL" "$TEST_PKG" "$MOCK_VOL" "$MOCK_VOL"
rm -f '/tmp/libscript_lictest_seed.env'
printf '[PASS] Verified COMMAND_LINE_INSTALL=1 succeeds cleanly via /tmp/libscript_<app>_seed.env.\n'

printf '=== All macOS .pkg & .dmg Multi-License Tests Passed! ===\n'
cleanup
exit 0
