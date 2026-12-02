#!/bin/sh
# ## Overview
# Validates modular macOS Flat Package (`.pkg`) component synthesis, master orchestrator `.pkg`/`.dmg`
# generation, deterministic `pkg_receipt_registry.json` cross-linking, transactional mid-chain rollback,
# and shared daemon receipt reference-counting (`pkg_chainer.sh` + `sql_provisioner.sh`).
#
# ## Usage
# ./tests/test_modular_pkg_reuse.sh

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

TEST_TMP_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_pkg_reuse_$$"
mkdir -p "$TEST_TMP_DIR"

# shellcheck disable=SC2329
# ## cleanup
# Removes temporary test directory on clean exit.
cleanup() {
  _st=$?
  trap - EXIT INT TERM
  if [ "$_st" -eq 0 ]; then
    rm -rf "$TEST_TMP_DIR"
  else
    printf '[WARN] Preserving %s for inspection (exit=%s)\n' "$TEST_TMP_DIR" "$_st" >&2
  fi
}
trap cleanup EXIT INT TERM

export LIBSCRIPT_FAST_SMOKE_PAYLOAD=1
PKG_OUT_DIR="${TEST_TMP_DIR}/pkgs"
MOCK_OFFLINE="${TEST_TMP_DIR}/offline_src"
STATE_DIR="${TEST_TMP_DIR}/state"
mkdir -p "$PKG_OUT_DIR" "$MOCK_OFFLINE" "$STATE_DIR"

printf '=== Test: Modular macOS .pkg Synthesis & Receipt Reference-Counting ===\n'

# 1. Verify pkg_receipt_registry.json & cross-link with synthesis/msi/guid_registry.json
REG_JSON="${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_receipt_registry.json"
GUID_JSON="${LIBSCRIPT_ROOT_DIR}/synthesis/msi/guid_registry.json"
[ -f "$REG_JSON" ] || { printf '[FAIL] Missing pkg_receipt_registry.json\n' >&2; exit 1; }
[ -f "$GUID_JSON" ] || { printf '[FAIL] Missing guid_registry.json\n' >&2; exit 1; }

# 2. Build all 10 standalone component .pkgs in both online and offline variants
for _comp in mysql redis mongodb python nodejs meilisearch caddy gunicorn exim nodeenv; do
  jq -e --arg c "$_comp" '.components[$c].pkg_identifier' "$REG_JSON" >/dev/null || {
    printf '[FAIL] Component %s missing from pkg_receipt_registry.json\n' "$_comp" >&2
    exit 1
  }
  printf 'offline-archive-%s\n' "$_comp" > "${MOCK_OFFLINE}/${_comp}-darwin-arm64.tar.gz"
  "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_component_pkg.sh" \
    --component "$_comp" \
    --version '1.0.0' \
    --variant all \
    --offline-source "$MOCK_OFFLINE" \
    --out-dir "$PKG_OUT_DIR" >/dev/null

  _on_pkg="${PKG_OUT_DIR}/libscript-${_comp}-1.0.0-online.pkg"
  _off_pkg="${PKG_OUT_DIR}/libscript-${_comp}-1.0.0-offline.pkg"
  [ -s "$_on_pkg" ] || { printf '[FAIL] Missing %s\n' "$_on_pkg" >&2; exit 1; }
  [ -s "$_off_pkg" ] || { printf '[FAIL] Missing %s\n' "$_off_pkg" >&2; exit 1; }
  _magic=$(od -An -tx1 -N4 "$_on_pkg" | tr -d ' \n')
  [ "$_magic" = '78617221' ] || { printf '[FAIL] Invalid XAR magic for %s: %s\n' "$_on_pkg" "$_magic" >&2; exit 1; }
done
printf '[PASS] Built all 10 standalone component .pkgs (online & offline = 20 packages).\n'

# 3. Build Master Orchestrator .pkg & .dmg
ORCH_PKG="${TEST_TMP_DIR}/openedx-orchestrator.pkg"
ORCH_DMG="${TEST_TMP_DIR}/openedx-orchestrator.dmg"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx" --online --out "$ORCH_PKG" --fast-smoke >/dev/null
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_dmg.sh" "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx" --online --out "$ORCH_DMG" --fast-smoke >/dev/null
[ -s "$ORCH_PKG" ] || { printf '[FAIL] Missing master orchestrator .pkg\n' >&2; exit 1; }
[ -s "$ORCH_DMG" ] || { printf '[FAIL] Missing master orchestrator .dmg\n' >&2; exit 1; }
printf '[PASS] Built Master Orchestrator .pkg & .dmg.\n'

# 4. Reference-counting & transactional rollback lifecycle via pkg_chainer.sh + sql_provisioner.sh
CHAINER="${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_chainer.sh"
SQL_PROV="${LIBSCRIPT_ROOT_DIR}/synthesis/macos/sql_provisioner.sh"

# 4a. Install Open edX -> mysql=1, redis=1, python=1
"$CHAINER" --action install --app-id 'openedx' --packages 'mysql,redis,python' --pkg-dir "$PKG_OUT_DIR" --state-root "$STATE_DIR" >/dev/null
"$SQL_PROV" --action provision --app-id 'openedx' --db-type 'mysql' --db-name 'openedx' --dry-run >/dev/null

# 4b. Install WordPress -> mysql=2, redis=2 (shared reuse!)
"$CHAINER" --action install --app-id 'wordpress' --packages 'mysql,redis' --pkg-dir "$PKG_OUT_DIR" --state-root "$STATE_DIR" >/dev/null
"$SQL_PROV" --action provision --app-id 'wordpress' --db-type 'mysql' --db-name 'wordpress' --dry-run >/dev/null

_status_2=$("$CHAINER" --action status --state-root "$STATE_DIR")
printf '%s\n' "$_status_2" | grep -Eq '^mysql[[:space:]]+refcount=2$' || { printf '[FAIL] Expected mysql refcount=2, got:\n%s\n' "$_status_2" >&2; exit 1; }
printf '%s\n' "$_status_2" | grep -Eq '^redis[[:space:]]+refcount=2$' || { printf '[FAIL] Expected redis refcount=2, got:\n%s\n' "$_status_2" >&2; exit 1; }
printf '%s\n' "$_status_2" | grep -Eq '^python[[:space:]]+refcount=1$' || { printf '[FAIL] Expected python refcount=1, got:\n%s\n' "$_status_2" >&2; exit 1; }

# 4c. Mid-chain failure rollback: preexisting mysql (refcount=2) MUST survive while newly added caddy is rolled back!
if "$CHAINER" --action install --app-id 'failed-stack' --packages 'mysql,caddy,meilisearch' --simulate-fail-on 'meilisearch' --pkg-dir "$PKG_OUT_DIR" --state-root "$STATE_DIR" >/dev/null 2>&1; then
  printf '[FAIL] Expected simulated mid-chain failure to exit non-zero\n' >&2
  exit 1
fi
[ -d "${STATE_DIR}/installed/mysql" ] || { printf '[FAIL] Rollback destroyed preexisting mysql!\n' >&2; exit 1; }
[ ! -d "${STATE_DIR}/installed/caddy" ] || { printf '[FAIL] Rollback failed to remove newly installed caddy!\n' >&2; exit 1; }
_status_rb=$("$CHAINER" --action status --state-root "$STATE_DIR")
printf '%s\n' "$_status_rb" | grep -Eq '^mysql[[:space:]]+refcount=2$' || { printf '[FAIL] Expected mysql refcount=2 after rollback, got:\n%s\n' "$_status_rb" >&2; exit 1; }
printf '[PASS] Mid-chain rollback preserved PREEXISTING=1 mysql (refcount=2) and removed caddy.\n'

# 4d. Uninstall Open edX -> drops openedx tenant, python=0 (removed), mysql=1 & redis=1 (retained for WordPress!)
"$SQL_PROV" --action deprovision --app-id 'openedx' --db-type 'mysql' --db-name 'openedx' --dry-run >/dev/null
"$CHAINER" --action uninstall --app-id 'openedx' --state-root "$STATE_DIR" >/dev/null
[ -d "${STATE_DIR}/installed/mysql" ] || { printf '[FAIL] mysql daemon removed while WordPress (refcount=1) still depends on it!\n' >&2; exit 1; }
[ ! -d "${STATE_DIR}/installed/python" ] || { printf '[FAIL] python was not removed when refcount reached 0!\n' >&2; exit 1; }
_status_1=$("$CHAINER" --action status --state-root "$STATE_DIR")
printf '%s\n' "$_status_1" | grep -Eq '^mysql[[:space:]]+refcount=1$' || { printf '[FAIL] Expected mysql refcount=1 after openedx uninstall, got:\n%s\n' "$_status_1" >&2; exit 1; }
printf '[PASS] Open edX uninstall preserved shared mysql/redis (refcount=1) and removed unreferenced python (refcount=0).\n'

# 4e. Uninstall WordPress -> mysql=0 & redis=0 (removed cleanly, persistent data preserved without --purge-data)
"$SQL_PROV" --action deprovision --app-id 'wordpress' --db-type 'mysql' --db-name 'wordpress' --dry-run >/dev/null
"$CHAINER" --action uninstall --app-id 'wordpress' --state-root "$STATE_DIR" >/dev/null
[ ! -d "${STATE_DIR}/installed/mysql" ] || { printf '[FAIL] mysql was not removed when refcount reached 0!\n' >&2; exit 1; }
[ ! -d "${STATE_DIR}/installed/redis" ] || { printf '[FAIL] redis was not removed when refcount reached 0!\n' >&2; exit 1; }
[ -d "${STATE_DIR}/data/mysql" ] || { printf '[FAIL] Persistent data/mysql should be preserved when --purge-data is omitted!\n' >&2; exit 1; }
printf '[PASS] WordPress uninstall removed shared daemons at refcount=0 while preserving data directory.\n'

printf '=== All Modular macOS .pkg Reuse & Reference-Counting Tests Passed ===\n'
cleanup
exit 0
