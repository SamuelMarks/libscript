#!/bin/sh
# ## Overview
# Verifies 3-OS component registry parity, standalone component builds, multi-tenant reuse
# (`refcount: 1 -> 2`), LIFO rollback preserving `PREEXISTING=1`, and `--purge-data` semantics.
#
# ## Usage
# ./tests/test_modular_linux_pkg_reuse.sh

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

TEST_TMP="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_mod_linux_reuse_$$"
mkdir -p "$TEST_TMP"
trap 'rm -rf "${TEST_TMP:?}"' EXIT INT TERM

export LIBSCRIPT_FAST_SMOKE_PAYLOAD='1'

LINUX_REG="${LIBSCRIPT_ROOT_DIR}/synthesis/linux/linux_receipt_registry.json"
MSI_REG="${LIBSCRIPT_ROOT_DIR}/synthesis/msi/guid_registry.json"
MACOS_REG="${LIBSCRIPT_ROOT_DIR}/synthesis/macos/pkg_receipt_registry.json"
CHAINER="${LIBSCRIPT_ROOT_DIR}/synthesis/linux/pkg_chainer.sh"
VALIDATOR="${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh"

printf '=== [1/4] Verifying 3-OS Cross-Linked Component Identity Registry ===\n'
for _comp in mysql redis mongodb python nodejs meilisearch caddy gunicorn exim nodeenv postgres nginx openedx-core openedx; do
  _l_guid=$(jq -r --arg c "$_comp" '.components[$c].msi_upgrade_code // empty' "$LINUX_REG")
  _m_guid=$(jq -r --arg c "$_comp" '.components[$c].upgrade_code // empty' "$MSI_REG")
  _l_mac=$(jq -r --arg c "$_comp" '.components[$c].macos_pkg_identifier // empty' "$LINUX_REG")
  _m_mac=$(jq -r --arg c "$_comp" '.components[$c].pkg_identifier // empty' "$MACOS_REG")

  if [ -z "$_l_guid" ] || [ "$_l_guid" != "$_m_guid" ]; then
    printf '[FAIL] MSI UpgradeCode mismatch for %s (%s != %s)\n' "$_comp" "$_l_guid" "$_m_guid" >&2
    exit 1
  fi
  if [ -z "$_l_mac" ] || [ "$_l_mac" != "$_m_mac" ]; then
    printf '[FAIL] macOS pkg_identifier mismatch for %s (%s != %s)\n' "$_comp" "$_l_mac" "$_m_mac" >&2
    exit 1
  fi
done

printf '=== [2/4] Building Standalone Reusable Component Packages (.deb, .rpm, .apk) ===\n'
COMP_OUT="${TEST_TMP}/components"
mkdir -p "$COMP_OUT"
for _comp in postgres redis nginx; do
  for _fmt in deb rpm apk; do
    "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_component_linux_pkg.sh" \
      --component "$_comp" --version '1.0.0' --format "$_fmt" --variant 'all' \
      --out-dir "${COMP_OUT}/${_fmt}" --fast-smoke >/dev/null
    set +f
    _cnt=0
    for _built in "${COMP_OUT}/${_fmt}/libscript-${_comp}"*."${_fmt}"; do
      if [ -f "$_built" ]; then
        "$VALIDATOR" "$_built" >/dev/null
        _cnt=$((_cnt + 1))
      fi
    done
    set -f
    if [ "$_cnt" -lt 2 ]; then
      printf '[FAIL] Expected online+offline %s component packages for %s, got %s\n' "$_fmt" "$_comp" "$_cnt" >&2
      exit 1
    fi
  done
done

printf '=== [3/4] Exercising Multi-Tenant Refcount (1 -> 2) & LIFO Mid-Chain Rollback ===\n'
STATE_ROOT="${TEST_TMP}/var_lib_libscript"
mkdir -p "${STATE_ROOT}/data/postgres"
printf 'CRITICAL_PRODUCTION_DATABASE_ROWS\n' > "${STATE_ROOT}/data/postgres/pg_sentinel"

# ## get_refcount
# Queries the active tenant reference count for component $1 from pkg_chainer.sh.
get_refcount() {
  _gr_c="$1"
  _gr_out=$("$CHAINER" --action status --state-root "$STATE_ROOT" | awk -v c="$_gr_c" -F'[ \t=]+' '$1 == c {print $3}')
  printf '%s\n' "${_gr_out:-0}"
}

# Tenant 1: openedx installs postgres, redis, nginx
"$CHAINER" --action install --app-id 'openedx' --packages 'postgres,redis,nginx' --pkg-dir "$COMP_OUT" --state-root "$STATE_ROOT" >/dev/null
for _c in postgres redis nginx; do
  _rc=$(get_refcount "$_c")
  [ "$_rc" = '1' ] || { printf '[FAIL] Expected refcount 1 for %s after Tenant 1, got %s\n' "$_c" "$_rc" >&2; exit 1; }
done

# Tenant 2: my-server-api reuses postgres, redis, nginx and adds python
"$CHAINER" --action install --app-id 'my-server-api' --packages 'postgres,redis,nginx,python' --pkg-dir "$COMP_OUT" --state-root "$STATE_ROOT" >/dev/null
for _c in postgres redis nginx; do
  _rc=$(get_refcount "$_c")
  [ "$_rc" = '2' ] || { printf '[FAIL] Expected refcount 2 for %s after Tenant 2, got %s\n' "$_c" "$_rc" >&2; exit 1; }
done

# Tenant 3: broken-stack reuses postgres (PREEXISTING=1), installs caddy (PREEXISTING=0), then fails on broken-worker
if "$CHAINER" --action install --app-id 'broken-stack' --packages 'postgres,caddy,broken-worker' --simulate-fail-on 'broken-worker' --pkg-dir "$COMP_OUT" --state-root "$STATE_ROOT" >/dev/null 2>&1; then
  printf '[FAIL] Expected broken-stack chain to fail on broken-worker\n' >&2
  exit 1
fi

# Verify LIFO rollback: postgres refcount MUST still be 2 (broken-stack.ref removed), caddy refcount MUST be 0!
_pg_rc=$(get_refcount 'postgres')
_cd_rc=$(get_refcount 'caddy')
[ "$_pg_rc" = '2' ] || { printf '[FAIL] LIFO rollback corrupted pre-existing postgres refcount (expected 2, got %s)\n' "$_pg_rc" >&2; exit 1; }
[ "$_cd_rc" = '0' ] || { printf '[FAIL] LIFO rollback failed to unwind newly installed caddy (got %s)\n' "$_cd_rc" >&2; exit 1; }
[ -f "${STATE_ROOT}/data/postgres/pg_sentinel" ] || { printf '[FAIL] postgres data lost during rollback!\n' >&2; exit 1; }

printf '=== [4/4] Verifying Safe Uninstall (2 -> 1 -> 0) Preserving Data vs --purge-data ===\n'
"$CHAINER" --action uninstall --app-id 'openedx' --packages 'postgres' --state-root "$STATE_ROOT" >/dev/null
_pg_rc=$(get_refcount 'postgres')
[ "$_pg_rc" = '1' ] || { printf '[FAIL] Expected refcount 1 after Tenant 1 uninstall, got %s\n' "$_pg_rc" >&2; exit 1; }

"$CHAINER" --action uninstall --app-id 'my-server-api' --packages 'postgres' --state-root "$STATE_ROOT" >/dev/null
_pg_rc=$(get_refcount 'postgres')
[ "$_pg_rc" = '0' ] || { printf '[FAIL] Expected refcount 0 after Tenant 2 uninstall, got %s\n' "$_pg_rc" >&2; exit 1; }
if [ ! -f "${STATE_ROOT}/data/postgres/pg_sentinel" ]; then
  printf '[FAIL] Standard uninstall deleted postgres data directory without --purge-data!\n' >&2
  exit 1
fi

# Explicit --purge-data removes data directory when refcount reaches 0
"$CHAINER" --action install --app-id 'ephemeral-app' --packages 'postgres' --pkg-dir "$COMP_OUT" --state-root "$STATE_ROOT" >/dev/null
"$CHAINER" --action uninstall --app-id 'ephemeral-app' --packages 'postgres' --state-root "$STATE_ROOT" --purge-data >/dev/null
if [ -d "${STATE_ROOT}/data/postgres" ]; then
  printf '[FAIL] --purge-data did not purge postgres data directory at refcount == 0!\n' >&2
  exit 1
fi

printf '[PASS] Modular Linux component reuse, LIFO rollback, and data preservation tests passed!\n'
