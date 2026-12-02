#!/bin/sh
# ## Overview
# End-to-end verification test suite for macOS `.pkg` and `.dmg` generation (`--online`,
# `--online-remote-pkgs`, `--offline`), `pkg_dmg_validation`, and 2x build idempotency.
# ## Usage
# ./tests/test_pkg_dmg_generation.sh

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

TEST_TMP_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_pkg_dmg_gen_$$"
mkdir -p "$TEST_TMP_DIR"

# ## cleanup
# Removes temporary build and extraction directories on exit.
cleanup() {
  trap - EXIT INT TERM
  rm -rf "$TEST_TMP_DIR"
}
trap cleanup EXIT INT TERM

export LIBSCRIPT_FAST_SMOKE_PAYLOAD=1
SPEC_JSON="${LIBSCRIPT_ROOT_DIR}/synthesis/macos/specs/gitea.packaging.json"
VALIDATOR="${LIBSCRIPT_ROOT_DIR}/devtools/audit/pkg_dmg_validation.sh"

printf '=== Test: macOS .pkg & .dmg End-to-End Generation & Validation ===\n'

# 1. Online Mode A (.pkg)
ONLINE_PKG="${TEST_TMP_DIR}/gitea-online.pkg"
ONLINE_CHOICES="${TEST_TMP_DIR}/gitea-online_choices.xml"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "$SPEC_JSON" --online --out "$ONLINE_PKG" --fast-smoke
[ -s "$ONLINE_PKG" ] || { printf '[FAIL] Missing gitea-online.pkg\n' >&2; exit 1; }
[ -s "$ONLINE_CHOICES" ] || { printf '[FAIL] Missing ChoiceChangesXML %s\n' "$ONLINE_CHOICES" >&2; exit 1; }
if command -v xmllint >/dev/null 2>&1; then
  xmllint --noout "$ONLINE_CHOICES"
fi
"$VALIDATOR" "$ONLINE_PKG" --mode online

# Inspect embedded libscript engine inside Online .pkg
EXT_ONLINE="${TEST_TMP_DIR}/ext_online"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/extract.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "$SCRIPT_NAME"
unset SCRIPT_NAME || true
libscript_extract_archive "$ONLINE_PKG" "$EXT_ONLINE"
if ! find "$EXT_ONLINE" -name 'libscript.sh' | grep -q 'libscript.sh'; then
  printf '[FAIL] Extracted online .pkg payload does not contain embedded libscript/libscript.sh\n' >&2
  exit 1
fi
printf '[PASS] Online Mode A .pkg + ChoiceChangesXML + embedded engine verified.\n'

# 2. Online Mode B — Remote <pkg-ref> Streaming (.pkg)
REMOTE_PKG="${TEST_TMP_DIR}/gitea-remote.pkg"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "$SPEC_JSON" \
  --online-remote-pkgs \
  --pkg-base-url 'https://releases.libscript.org/macos/pkg' \
  --out "$REMOTE_PKG" \
  --fast-smoke
[ -s "$REMOTE_PKG" ] || { printf '[FAIL] Missing gitea-remote.pkg\n' >&2; exit 1; }
"$VALIDATOR" "$REMOTE_PKG" --mode remote
printf '[PASS] Online Mode B remote-streaming .pkg verified.\n'

# 3. Offline Air-Gapped Mode (.pkg) with 4-way subpackage partitioning
MOCK_CACHE="${TEST_TMP_DIR}/mock_cache"
mkdir -p "${MOCK_CACHE}/runtimes" "${MOCK_CACHE}/databases" "${MOCK_CACHE}/codebase"
printf 'mock-runtime-payload\n' > "${MOCK_CACHE}/runtimes/gitea-darwin-arm64.tar.gz"
printf 'mock-db-payload\n' > "${MOCK_CACHE}/databases/postgres-darwin-arm64.tar.gz"
printf 'mock-codebase-payload\n' > "${MOCK_CACHE}/codebase/app-bundle.tar.gz"
printf '{"platform":"darwin-arm64","verified":true}\n' > "${MOCK_CACHE}/manifest.json"

OFFLINE_PKG="${TEST_TMP_DIR}/gitea-offline.pkg"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "$SPEC_JSON" \
  --offline \
  --cache-dir "$MOCK_CACHE" \
  --out "$OFFLINE_PKG" \
  --fast-smoke
[ -s "$OFFLINE_PKG" ] || { printf '[FAIL] Missing gitea-offline.pkg\n' >&2; exit 1; }
"$VALIDATOR" "$OFFLINE_PKG" --mode offline
printf '[PASS] Offline 4-subpackage air-gapped .pkg verified.\n'

# 4. Native .dmg generation (pkg-suite & app-dragdrop) + .app / Uninstall.command / .webloc inspection
ONLINE_DMG="${TEST_TMP_DIR}/gitea-online.dmg"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_dmg.sh" "$SPEC_JSON" \
  --online \
  --dmg-layout pkg-suite \
  --out "$ONLINE_DMG" \
  --fast-smoke
[ -s "$ONLINE_DMG" ] || { printf '[FAIL] Missing gitea-online.dmg\n' >&2; exit 1; }
"$VALIDATOR" "$ONLINE_DMG" --mode online --dmg-layout pkg-suite

EXT_DMG="${TEST_TMP_DIR}/ext_dmg"
libscript_extract_archive "$ONLINE_DMG" "$EXT_DMG"
if ! find "$EXT_DMG" -name 'Info.plist' | grep -q 'Info.plist'; then
  printf '[FAIL] Extracted .dmg missing <App>.app/Contents/Info.plist\n' >&2
  exit 1
fi
if ! find "$EXT_DMG" -name 'Uninstall*.command' | grep -q 'Uninstall'; then
  printf '[FAIL] Extracted .dmg missing Uninstall*.command\n' >&2
  exit 1
fi
if ! find "$EXT_DMG" -name '*.webloc' | grep -q '\.webloc'; then
  printf '[FAIL] Extracted .dmg missing resilient .webloc portal shortcut\n' >&2
  exit 1
fi

DRAGDROP_DMG="${TEST_TMP_DIR}/gitea-dragdrop.dmg"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_dmg.sh" "$SPEC_JSON" \
  --online \
  --dmg-layout app-dragdrop \
  --out "$DRAGDROP_DMG" \
  --fast-smoke
[ -s "$DRAGDROP_DMG" ] || { printf '[FAIL] Missing gitea-dragdrop.dmg\n' >&2; exit 1; }
"$VALIDATOR" "$DRAGDROP_DMG" --mode online --dmg-layout app-dragdrop
printf '[PASS] Native .dmg (pkg-suite & app-dragdrop), .app, Uninstall.command, and .webloc verified.\n'

# 5. 2x Build Idempotency
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "$SPEC_JSON" --online --out "$ONLINE_PKG" --fast-smoke
"$VALIDATOR" "$ONLINE_PKG" --mode online
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_dmg.sh" "$SPEC_JSON" --online --dmg-layout pkg-suite --out "$ONLINE_DMG" --fast-smoke
"$VALIDATOR" "$ONLINE_DMG" --mode online --dmg-layout pkg-suite
printf '[PASS] 2x consecutive build idempotency verified for both .pkg and .dmg.\n'

printf '=== All macOS .pkg & .dmg Generation Tests Passed! ===\n'
cleanup
exit 0
