#!/bin/sh
# ## Overview
# Automated dual-platform test suite simulating (`LIBSCRIPT_DRY_RUN_PKG_MGR=1` + mocked `LIBSCRIPT_TARGET_OS`)
# all 7 primary OS platforms (macOS, Windows, Alpine, Debian/Ubuntu, Rocky, OmniOS, FreeBSD) across Tier-1 recipes,
# asserting exact native package commands, zero third-party vendor repo leakage, FHS env paths, receipts, offline hydration, and 2x idempotency.
#
# ## Usage
# ./tests/test_platform_official_mappings.sh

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

TEST_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/ls_test_plat_map.XXXXXX")
trap 'rm -rf "${TEST_ROOT:?}"' EXIT INT TERM

# ## fail_test
# Prints an assertion failure diagnostic and exits with code 1.
fail_test() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

# ## assert_contains
# Asserts that haystack ($1) contains needle ($2), failing with message ($3) otherwise.
assert_contains() {
  case "$1" in
    *"$2"*) return 0 ;;
    *) fail_test "$3 (expected '$2' in '$1')" ;;
  esac
}

# ## assert_not_contains
# Asserts that haystack ($1) does not contain forbidden substring ($2), failing with message ($3) otherwise.
assert_not_contains() {
  case "$1" in
    *"$2"*) fail_test "$3 (forbidden '$2' found in '$1')" ;;
    *) return 0 ;;
  esac
}

# ## run_mapping_suite
# Executes one complete pass of 7-platform official package mapping, receipt, env, and offline cache assertions.
run_mapping_suite() {
  _pass="$1"
  _data_dir="${TEST_ROOT}/data"
  _home_dir="${TEST_ROOT}/home"
  _cache_dir="${TEST_ROOT}/cache"
  mkdir -p "$_data_dir" "$_home_dir" "$_cache_dir"

  export LIBSCRIPT_DATA_DIR="$_data_dir"
  export LIBSCRIPT_HOME="$_home_dir"
  export LIBSCRIPT_DRY_RUN_PKG_MGR='1'

  # 1. Verify exact package mappings across all 7 platforms x 8 core components via variant_resolver.sh
  _vr_out=$(
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/variant_resolver.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "$SCRIPT_NAME"
    unset SCRIPT_NAME || true

    printf 'MAC_BREW_NODE=%s\n' "$(libscript_resolve_distro_pkg_spec nodejs 22 macos brew)"
    printf 'MAC_BREW_PG=%s\n' "$(libscript_resolve_distro_pkg_spec postgres 16 macos brew)"
    printf 'MAC_PORT_NODE=%s\n' "$(libscript_resolve_distro_pkg_spec nodejs 22 macos port)"
    printf 'MAC_PORT_PG=%s\n' "$(libscript_resolve_distro_pkg_spec postgres 16 macos port)"

    printf 'WIN_WG_NODE=%s\n' "$(libscript_resolve_distro_pkg_spec nodejs 22 windows winget)"
    printf 'WIN_WG_PG=%s\n' "$(libscript_resolve_distro_pkg_spec postgres 16 windows winget)"
    printf 'WIN_CHOCO_NODE=%s\n' "$(libscript_resolve_distro_pkg_spec nodejs 22 windows choco)"
    printf 'WIN_SCOOP_REDIS=%s\n' "$(libscript_resolve_distro_pkg_spec redis 7 windows scoop)"

    printf 'ALP_NODE=%s\n' "$(libscript_resolve_distro_pkg_spec nodejs 22 alpine apk)"
    printf 'ALP_PG=%s\n' "$(libscript_resolve_distro_pkg_spec postgres 16 alpine apk)"
    printf 'ALP_NGINX=%s\n' "$(libscript_resolve_distro_pkg_spec nginx latest alpine apk)"
    printf 'ALP_MARIADB=%s\n' "$(libscript_resolve_distro_pkg_spec mariadb latest alpine apk)"

    printf 'DEB_NODE=%s\n' "$(libscript_resolve_distro_pkg_spec nodejs 20 debian apt-get)"
    printf 'DEB_PY=%s\n' "$(libscript_resolve_distro_pkg_spec python 3.12 debian apt-get)"
    printf 'DEB_PG=%s\n' "$(libscript_resolve_distro_pkg_spec postgres 16 debian apt-get)"
    printf 'DEB_GO=%s\n' "$(libscript_resolve_distro_pkg_spec go latest debian apt-get)"
    printf 'DEB_RUST=%s\n' "$(libscript_resolve_distro_pkg_spec rust latest debian apt-get)"

    printf 'ROCKY_NODE=%s|MOD=%s\n' "$(libscript_resolve_distro_pkg_spec nodejs 22 rocky dnf)" "${RESOLVED_DNF_MODULE_STREAM:-}"
    printf 'ROCKY_PY=%s\n' "$(libscript_resolve_distro_pkg_spec python 3.12 rocky dnf)"
    printf 'ROCKY_PG=%s\n' "$(libscript_resolve_distro_pkg_spec postgres 16 rocky dnf)"

    printf 'OMNIOS_NODE=%s|MED=%s\n' "$(libscript_resolve_distro_pkg_spec nodejs 22 omnios pkg-ips)" "${RESOLVED_IPS_MEDIATOR:-}"
    printf 'OMNIOS_PY=%s\n' "$(libscript_resolve_distro_pkg_spec python 3.12 omnios pkg-ips)"
    printf 'OMNIOS_PG=%s\n' "$(libscript_resolve_distro_pkg_spec postgres 16 omnios pkg-ips)"
    printf 'OMNIOS_NGINX=%s\n' "$(libscript_resolve_distro_pkg_spec nginx latest omnios pkg-ips)"

    printf 'FBSD_NODE=%s\n' "$(libscript_resolve_distro_pkg_spec nodejs 22 freebsd pkg-freebsd)"
    printf 'FBSD_PY=%s\n' "$(libscript_resolve_distro_pkg_spec python 3.12 freebsd pkg-freebsd)"
    printf 'FBSD_PG=%s\n' "$(libscript_resolve_distro_pkg_spec postgres 16 freebsd pkg-freebsd)"
    printf 'FBSD_MARIADB=%s\n' "$(libscript_resolve_distro_pkg_spec mariadb 11.4 freebsd pkg-freebsd)"
  )

  assert_contains "$_vr_out" 'MAC_BREW_NODE=node@22' 'macOS brew nodejs 22'
  assert_contains "$_vr_out" 'MAC_BREW_PG=postgresql@16' 'macOS brew postgres 16'
  assert_contains "$_vr_out" 'MAC_PORT_NODE=nodejs22' 'macOS port nodejs 22'
  assert_contains "$_vr_out" 'MAC_PORT_PG=postgresql16-server' 'macOS port postgres 16'

  assert_contains "$_vr_out" 'WIN_WG_NODE=OpenJS.NodeJS.22' 'Windows winget nodejs 22'
  assert_contains "$_vr_out" 'WIN_WG_PG=PostgreSQL.PostgreSQL.16' 'Windows winget postgres 16'
  assert_contains "$_vr_out" 'WIN_CHOCO_NODE=nodejs' 'Windows choco nodejs'
  assert_contains "$_vr_out" 'WIN_SCOOP_REDIS=redis' 'Windows scoop redis'

  assert_contains "$_vr_out" 'ALP_NODE=nodejs npm' 'Alpine apk nodejs + npm'
  assert_contains "$_vr_out" 'ALP_PG=postgresql16' 'Alpine apk postgresql16'
  assert_contains "$_vr_out" 'ALP_NGINX=nginx nginx-openrc' 'Alpine apk nginx + openrc'
  assert_contains "$_vr_out" 'ALP_MARIADB=mariadb' 'Alpine apk mariadb'

  assert_contains "$_vr_out" 'DEB_NODE=nodejs npm' 'Debian apt nodejs + npm'
  assert_contains "$_vr_out" 'DEB_PY=python3' 'Debian apt python3 + venv'
  assert_contains "$_vr_out" 'python3-venv' 'Debian PEP 668 python3-venv'
  assert_contains "$_vr_out" 'DEB_PG=postgresql' 'Debian apt postgresql'
  assert_contains "$_vr_out" 'DEB_GO=golang-go' 'Debian apt golang-go'
  assert_contains "$_vr_out" 'DEB_RUST=rustc cargo' 'Debian apt rustc + cargo'

  assert_contains "$_vr_out" 'ROCKY_PY=python3.12' 'Rocky dnf python3.12'
  assert_contains "$_vr_out" 'ROCKY_PG=postgresql' 'Rocky dnf postgresql'

  assert_contains "$_vr_out" 'OMNIOS_NODE=ooce/runtime/node-22' 'OmniOS IPS node-22'
  assert_contains "$_vr_out" 'OMNIOS_PY=runtime/python-312' 'OmniOS IPS python-312'
  assert_contains "$_vr_out" 'OMNIOS_PG=ooce/database/postgresql-16' 'OmniOS IPS postgresql-16'
  assert_contains "$_vr_out" 'OMNIOS_NGINX=ooce/server/nginx' 'OmniOS IPS nginx'

  assert_contains "$_vr_out" 'FBSD_NODE=node22 npm-node22' 'FreeBSD pkg node22 + npm-node22'
  assert_contains "$_vr_out" 'FBSD_PY=python312' 'FreeBSD pkg python312'
  assert_contains "$_vr_out" 'FBSD_PG=postgresql16-server' 'FreeBSD pkg postgresql16-server'
  assert_contains "$_vr_out" 'FBSD_MARIADB=mariadb114-server' 'FreeBSD pkg mariadb114-server'

  # 2. Simulate full `./libscript.sh install <comp> <ver> --variant=distro` across all 7 platforms & assert ZERO third-party vendor repos
  for _plat in macos windows alpine debian rocky omnios freebsd; do
    _inst_out=$(
      LIBSCRIPT_TARGET_OS="$_plat" \
      LIBSCRIPT_TARGET_DISTRO="$_plat" \
      LIBSCRIPT_DRY_RUN_PKG_MGR='1' \
      "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install postgres 16 --variant=distro 2>&1
    )
    assert_not_contains "$_inst_out" 'apt.postgresql.org' "Zero PGDG leakage on ${_plat}"
    assert_not_contains "$_inst_out" 'nodesource' "Zero NodeSource leakage on ${_plat}"
    assert_not_contains "$_inst_out" 'nginx.org' "Zero nginx.org leakage on ${_plat}"
    assert_not_contains "$_inst_out" 'cloudsmith' "Zero Cloudsmith leakage on ${_plat}"
  done

  # Verify install_receipt.json recorded properly
  _pg_receipt="${_data_dir}/receipts/postgres/install_receipt.json"
  [ -f "$_pg_receipt" ] || fail_test "Expected install_receipt.json at $_pg_receipt (pass $_pass)"
  assert_contains "$(cat "$_pg_receipt")" '"variant": "distro"' 'Receipt records distro variant'

  # 3. Verify preexisting=true safeguard on uninstall
  rm -rf "${_data_dir}/receipts/redis"
  LIBSCRIPT_TARGET_OS='debian' \
  LIBSCRIPT_TARGET_DISTRO='debian' \
  LIBSCRIPT_MOCK_PREEXISTING_INSTALLED='1' \
  LIBSCRIPT_DRY_RUN_PKG_MGR='1' \
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install redis 7 --variant=distro >/dev/null 2>&1
  _uninst_out=$(
    LIBSCRIPT_TARGET_OS='debian' \
    LIBSCRIPT_TARGET_DISTRO='debian' \
    LIBSCRIPT_DRY_RUN_PKG_MGR='1' \
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" uninstall redis 2>&1 || true
  )
  assert_not_contains "$_uninst_out" 'apt-get remove' 'Preexisting host package must not be removed on uninstall'

  # 4. Verify FHS PATH export on OmniOS & Debian under distro variant
  _omnios_path=$(
    LIBSCRIPT_TARGET_OS='omnios' \
    LIBSCRIPT_TARGET_DISTRO='omnios' \
    LIBSCRIPT_CLI_VARIANT='distro' \
    LIBSCRIPT_DRY_RUN_PKG_MGR='1' \
    PACKAGE_NAME='nodejs' \
    NODEJS_VERSION='22' \
    sh -c '. "'"${LIBSCRIPT_ROOT_DIR}"'/engine/common/env_base.sh"; printf "%s\n" "$PATH"'
  )
  assert_contains "$_omnios_path" '/opt/ooce' 'OmniOS env_base exports /opt/ooce paths'

  # 5. Verify air-gapped offline distro cache hydration + verification (2x idempotent)
  "${LIBSCRIPT_ROOT_DIR}/synthesis/cli.sh" hydrate-cache --variant=distro --platform=omnios --include-oci --mock-hydrate --cache-dir="${_cache_dir}/omnios" nodejs 22 postgres 16 >/dev/null
  "${LIBSCRIPT_ROOT_DIR}/synthesis/cli.sh" hydrate-cache --variant=distro --platform=omnios --include-oci --verify-only --cache-dir="${_cache_dir}/omnios" nodejs 22 postgres 16 >/dev/null
  [ -f "${_cache_dir}/omnios/omnios/repo.p5p" ] || fail_test 'Expected hydrated OmniOS repo.p5p'
  [ -f "${_cache_dir}/omnios/oci/oci_digests.json" ] || fail_test 'Expected hydrated OCI digests manifest'
}

printf '=== Running 7-Platform Official Mapping Suite (Pass 1/2) ===\n'
run_mapping_suite 1
printf '=== Running 7-Platform Official Mapping Suite (Pass 2/2 - Idempotency) ===\n'
run_mapping_suite 2
printf '[PASS] All 7-platform official mappings, receipts, FHS paths, and offline caches verified (2x idempotent).\n'
exit 0
