#!/bin/sh
# ## Overview
# Automated dual-platform test suite verifying `package-as {deb,rpm,apk,pkg,dmg,msi,txz,p5p} --variant=distro`
# and `--variant=distro-backing` emit native OS dependency headers (`Depends:`, `Requires:`, `depend =`,
# `Brewfile`, `.winget` DSC, FreeBSD `+MANIFEST` `deps`, OmniOS `depend fmri=`) without redundant `libscript-<comp>` packages.
#
# ## Usage
# ./tests/test_native_pkg_distro_depends.sh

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

TEST_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/ls_test_native_pkg_deps.XXXXXX")
trap 'rm -rf "${TEST_ROOT:?}"' EXIT INT TERM

# ## fail_test
# Prints an assertion failure diagnostic and exits with code 1.
fail_test() {
  printf '[FAIL] %s\n' "$*" >&2
  exit 1
}

# ## assert_file_contains
# Asserts that file ($1) exists and contains literal substring ($2), failing with message ($3) otherwise.
assert_file_contains() {
  _afc_f="$1"
  _afc_pat="$2"
  _afc_msg="$3"
  [ -f "$_afc_f" ] || fail_test "${_afc_msg}: file missing (${_afc_f})"
  grep -Fq "$_afc_pat" "$_afc_f" || fail_test "${_afc_msg}: expected '${_afc_pat}' in ${_afc_f}"
}

# ## assert_no_glob_match
# Asserts that directory ($1) contains zero files matching glob pattern ($2).
assert_no_glob_match() {
  _ang_dir="$1"
  _ang_pat="$2"
  _ang_msg="$3"
  _found=$(find "$_ang_dir" -maxdepth 1 -name "$_ang_pat" 2>/dev/null | head -n 1 || true)
  if [ -n "$_found" ]; then
    fail_test "${_ang_msg}: unexpected redundant package ${_found}"
  fi
}

# ## run_packaging_pass
# Executes one complete pass across deb, rpm, apk, pkg, dmg, msi, txz, and p5p under distro and distro-backing variants.
run_packaging_pass() {
  _pass="$1"

  # 1. Debian .deb (--variant=distro)
  mkdir -p "${TEST_ROOT}/deb"
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as deb --variant=distro --fast-smoke --out-dir "${TEST_ROOT}/deb" nodejs 22 postgres 16 valkey 8 >/dev/null
  assert_no_glob_match "${TEST_ROOT}/deb" 'libscript-nodejs*' 'Debian distro mode must not emit libscript-nodejs.deb'
  assert_no_glob_match "${TEST_ROOT}/deb" 'libscript-postgres*' 'Debian distro mode must not emit libscript-postgres.deb'
  "${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh" "${TEST_ROOT}/deb/libscript-deployment-meta_1.0.0.0-1_all.deb" \
    --mode distro --expect-distro-deps 'nodejs,npm,postgresql,valkey-server' --forbid-libscript-comps 'nodejs,postgres' >/dev/null

  # 2. Rocky .rpm (--variant=distro)
  mkdir -p "${TEST_ROOT}/rpm"
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as rpm --variant=distro --fast-smoke --out-dir "${TEST_ROOT}/rpm" nodejs 22 postgres 16 redis 7 >/dev/null
  assert_no_glob_match "${TEST_ROOT}/rpm" 'libscript-nodejs*' 'Rocky distro mode must not emit libscript-nodejs.rpm'
  assert_no_glob_match "${TEST_ROOT}/rpm" 'libscript-postgres*' 'Rocky distro mode must not emit libscript-postgres.rpm'
  "${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh" "${TEST_ROOT}/rpm/libscript-deployment-meta-1.0.0.0-1.noarch.rpm" \
    --mode distro --expect-distro-deps 'nodejs,npm,postgresql' --forbid-libscript-comps 'nodejs,postgres' >/dev/null

  # 3. Alpine .apk (--variant=distro)
  mkdir -p "${TEST_ROOT}/apk"
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as apk --variant=distro --fast-smoke --out-dir "${TEST_ROOT}/apk" nodejs 22 postgres 16 redis 7 >/dev/null
  assert_no_glob_match "${TEST_ROOT}/apk" 'libscript-nodejs*' 'Alpine distro mode must not emit libscript-nodejs.apk'
  assert_no_glob_match "${TEST_ROOT}/apk" 'libscript-postgres*' 'Alpine distro mode must not emit libscript-postgres.apk'
  "${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh" "${TEST_ROOT}/apk/libscript-deployment-meta-1.0.0.0-r1.noarch.apk" \
    --mode distro --expect-distro-deps 'nodejs,npm,postgresql16,redis' --forbid-libscript-comps 'nodejs,postgres' >/dev/null

  # 4. macOS .pkg & .dmg (--variant=distro)
  mkdir -p "${TEST_ROOT}/pkg" "${TEST_ROOT}/dmg"
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as pkg --variant=distro --fast-smoke --out "${TEST_ROOT}/pkg/Stack.pkg" nodejs 22 postgres 16 >/dev/null
  "${LIBSCRIPT_ROOT_DIR}/devtools/audit/pkg_dmg_validation.sh" "${TEST_ROOT}/pkg/Stack.pkg" \
    --mode distro --expect-brew-deps 'node@22,postgresql@16' --forbid-libscript-comps 'nodejs,postgres' >/dev/null
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as dmg --variant=distro --fast-smoke --dmg-layout app-dragdrop --out "${TEST_ROOT}/dmg/Stack.dmg" nodejs 22 postgres 16 >/dev/null
  assert_file_contains "${TEST_ROOT}/dmg/Stack.Brewfile" 'brew "node@22"' 'DMG companion Brewfile node@22'
  assert_file_contains "${TEST_ROOT}/dmg/Stack.Brewfile" 'brew "postgresql@16"' 'DMG companion Brewfile postgresql@16'

  # 5. Windows .msi WinGet Configuration DSC (--variant=distro)
  mkdir -p "${TEST_ROOT}/msi"
  LIBSCRIPT_CLI_VARIANT='distro' "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/emit_winget_dsc.sh" \
    --out "${TEST_ROOT}/msi/Stack.msi" --app-name 'Stack' --app-version '1.0.0' nodejs 22 postgres 16 redis 7
  assert_file_contains "${TEST_ROOT}/msi/Stack.configuration.dsc.yaml" 'OpenJS.NodeJS.22' 'WinGet DSC Node.js 22'
  assert_file_contains "${TEST_ROOT}/msi/Stack.configuration.dsc.yaml" 'PostgreSQL.PostgreSQL.16' 'WinGet DSC PostgreSQL 16'
  assert_file_contains "${TEST_ROOT}/msi/Stack.winget" 'Microsoft.WinGet.DSC/WinGetPackage' 'WinGet .winget resource schema'

  # 6. FreeBSD .txz + ocijail (--variant=distro)
  mkdir -p "${TEST_ROOT}/txz"
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as txz --variant=distro --ocijail --out "${TEST_ROOT}/txz/stack.txz" nodejs 22 postgres 16 >/dev/null
  assert_no_glob_match "${TEST_ROOT}/txz" 'libscript-deployment-nodejs*' 'FreeBSD distro mode must not emit nodejs .txz'
  assert_file_contains "${TEST_ROOT}/txz/+MANIFEST" '"www/node22"' 'FreeBSD +MANIFEST www/node22 origin'
  assert_file_contains "${TEST_ROOT}/txz/+MANIFEST" '"databases/postgresql16-server"' 'FreeBSD +MANIFEST databases/postgresql16-server origin'
  assert_file_contains "${TEST_ROOT}/txz/Containerfile.freebsd" 'pkg install -y node22 npm-node22 postgresql16-server' 'FreeBSD ocijail Containerfile'

  # 7. OmniOS IPS .p5p (--variant=distro)
  mkdir -p "${TEST_ROOT}/p5p"
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as p5p --variant=distro --out "${TEST_ROOT}/p5p/stack.p5p" nodejs 22 postgres 16 >/dev/null
  assert_no_glob_match "${TEST_ROOT}/p5p" 'libscript-deployment-nodejs*' 'OmniOS distro mode must not emit nodejs .p5m'
  assert_file_contains "${TEST_ROOT}/p5p/libscript-deployment-meta.p5m" 'depend type=require fmri=pkg:/ooce/runtime/node-22' 'OmniOS IPS node-22 FMRI'
  assert_file_contains "${TEST_ROOT}/p5p/libscript-deployment-meta.p5m" 'depend type=require fmri=pkg:/ooce/database/postgresql-16' 'OmniOS IPS postgresql-16 FMRI'

  # 8. Hybrid --variant=distro-backing (postgres -> distro FMRI, nodejs -> libscript subpackage!)
  mkdir -p "${TEST_ROOT}/hybrid_p5p"
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as p5p --variant=distro-backing --out "${TEST_ROOT}/hybrid_p5p/hybrid.p5p" nodejs 22 postgres 16 >/dev/null
  assert_file_contains "${TEST_ROOT}/hybrid_p5p/libscript-deployment-meta.p5m" 'depend type=require fmri=pkg:/ooce/database/postgresql-16' 'Hybrid p5p backing postgres -> distro'
  assert_file_contains "${TEST_ROOT}/hybrid_p5p/libscript-deployment-meta.p5m" 'depend type=require fmri=pkg://libscript/libscript-deployment-nodejs@22' 'Hybrid p5p runtime nodejs -> libscript'

  if [ "$_pass" -eq 1 ]; then
    cp -f "${TEST_ROOT}/txz/stack.txz" "${TEST_ROOT}/stack_txz_pass1.bin"
    cp -f "${TEST_ROOT}/p5p/stack.p5p" "${TEST_ROOT}/stack_p5p_pass1.bin"
    cp -f "${TEST_ROOT}/msi/Stack.configuration.dsc.yaml" "${TEST_ROOT}/dsc_pass1.yaml"
  else
    cmp -s "${TEST_ROOT}/stack_txz_pass1.bin" "${TEST_ROOT}/txz/stack.txz" || fail_test 'FreeBSD .txz archive differed on pass 2'
    cmp -s "${TEST_ROOT}/stack_p5p_pass1.bin" "${TEST_ROOT}/p5p/stack.p5p" || fail_test 'OmniOS .p5p archive differed on pass 2'
    cmp -s "${TEST_ROOT}/dsc_pass1.yaml" "${TEST_ROOT}/msi/Stack.configuration.dsc.yaml" || fail_test 'WinGet DSC YAML differed on pass 2'
  fi
}

printf '=== Running Native Package Distro Dependency Suite (Pass 1/2) ===\n'
run_packaging_pass 1
printf '=== Running Native Package Distro Dependency Suite (Pass 2/2 - Idempotency) ===\n'
run_packaging_pass 2
printf '[PASS] All 8 native package formats (.deb, .rpm, .apk, .pkg, .dmg, .msi, .txz, .p5p) verified under distro & distro-backing (2x idempotent).\n'
exit 0
