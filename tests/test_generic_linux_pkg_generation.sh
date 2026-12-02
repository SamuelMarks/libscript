#!/bin/sh
# ## Overview
# Integration test proving multi-package + `<app>-meta` coordination and APT/DNF/APK repository
# indexing for a multi-service project depending on `{redis, nginx, python, my_server_api, postgres}`
# across `.deb`, `.rpm`, and `.apk` via both declarative `packaging.json` and CLI `package-as`.
#
# ## Usage
# ./tests/test_generic_linux_pkg_generation.sh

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

TEST_TMP="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_generic_linux_pkg_$$"
mkdir -p "$TEST_TMP"
trap 'rm -rf "${TEST_TMP:?}"' EXIT INT TERM

export LIBSCRIPT_FAST_SMOKE_PAYLOAD='1'

STACK_JSON="${LIBSCRIPT_ROOT_DIR}/synthesis/linux/specs/my_server_api_stack.packaging.json"
VALIDATOR="${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh"
PACKER_DIR=$("${LIBSCRIPT_ROOT_DIR}/synthesis/linux/ensure_packers.sh")
DEB_PACK="${PACKER_DIR}/ls-deb-pack"
RPM_PACK="${PACKER_DIR}/ls-rpm-pack"
APK_PACK="${PACKER_DIR}/ls-apk-pack"

# ## assert_suite_complete
# Verifies that all 5 component/service packages + meta-package + repository index were emitted for $1 ($2 dir).
assert_suite_complete() {
  _asc_fmt="$1"
  _asc_dir="$2"
  _asc_label="$3"
  _asc_cust="$4"
  _asc_meta="$5"

  printf '[VERIFY:%s] Checking multi-package suite + meta-package in %s\n' "$_asc_label" "$_asc_dir"

  case "$_asc_fmt" in
    deb)
      _pool="${_asc_dir}/pool/main"
      [ -d "$_pool" ] || _pool="$_asc_dir"
      for _req in libscript-redis libscript-nginx libscript-python libscript-postgres "$_asc_cust" "$_asc_meta"; do
        set +f
        _match=''
        for _f in "${_pool}/${_req}_"*.deb; do
          [ -f "$_f" ] && _match="$_f"
        done
        set -f
        if [ -z "$_match" ]; then
          printf '[FAIL] Missing expected .deb package %s in %s\n' "$_req" "$_pool" >&2
          return 1
        fi
        "$VALIDATOR" "$_match"
        if [ "$_req" = "$_asc_meta" ]; then
          _ext="${TEST_TMP}/meta_deb_check"
          rm -rf "$_ext"
          mkdir -p "${_ext}/ar" "${_ext}/ctrl"
          "$DEB_PACK" --extract "$_match" "${_ext}/ar"
          tar -xzf "${_ext}/ar/control.tar.gz" -C "${_ext}/ctrl"
          for _dep in libscript-redis libscript-nginx libscript-python libscript-postgres "$_asc_cust"; do
            if ! grep '^Depends:' "${_ext}/ctrl/control" | grep -q "$_dep"; then
              printf '[FAIL] %s .deb Depends missing %s (got: %s)\n' "$_asc_meta" "$_dep" "$(grep '^Depends:' "${_ext}/ctrl/control" || true)" >&2
              return 1
            fi
          done
        fi
      done
      # Check APT Packages index
      set +f
      _apt_pkgs=''
      for _pf in "${_asc_dir}"/dists/stable/main/binary-*/Packages; do
        [ -f "$_pf" ] && _apt_pkgs="$_pf"
      done
      set -f
      [ -n "$_apt_pkgs" ] || { printf '[FAIL] APT Packages index not generated\n' >&2; return 1; }
      grep -q "Package: ${_asc_meta}" "$_apt_pkgs" || { printf '[FAIL] APT Packages missing %s\n' "$_asc_meta" >&2; return 1; }
      grep -q 'Depends:.*libscript-postgres' "$_apt_pkgs" || { printf '[FAIL] APT Packages missing real Depends for meta-package\n' >&2; return 1; }
      ;;

    rpm)
      _pool="${_asc_dir}/Packages"
      [ -d "$_pool" ] || _pool="$_asc_dir"
      for _req in libscript-redis libscript-nginx libscript-python libscript-postgres "$_asc_cust" "$_asc_meta"; do
        set +f
        _match=''
        for _f in "${_pool}/${_req}-"[0-9]*.rpm; do
          [ -f "$_f" ] && _match="$_f"
        done
        set -f
        if [ -z "$_match" ]; then
          printf '[FAIL] Missing expected .rpm package %s in %s\n' "$_req" "$_pool" >&2
          return 1
        fi
        "$VALIDATOR" "$_match"
        if [ "$_req" = "$_asc_meta" ]; then
          _rinsp=$("$RPM_PACK" --inspect "$_match")
          for _dep in libscript-redis libscript-nginx libscript-python libscript-postgres "$_asc_cust"; do
            if ! printf '%s\n' "$_rinsp" | grep '^REQUIRES=' | grep -q "$_dep"; then
              printf '[FAIL] %s .rpm REQUIRES missing %s\n' "$_asc_meta" "$_dep" >&2
              return 1
            fi
          done
        fi
      done
      _prim="${_asc_dir}/repodata/primary.xml"
      [ -f "$_prim" ] || { printf '[FAIL] RPM repodata/primary.xml not generated\n' >&2; return 1; }
      grep -q "<name>${_asc_meta}</name>" "$_prim" || { printf '[FAIL] primary.xml missing %s\n' "$_asc_meta" >&2; return 1; }
      if grep -q 'pkgid="dummy"' "${_asc_dir}/repodata/filelists.xml" 2>/dev/null; then
        printf '[FAIL] filelists.xml still contains pkgid="dummy"\n' >&2
        return 1
      fi
      ;;

    apk)
      set +f
      _pool="$_asc_dir"
      for _d in "${_asc_dir}"/main/*; do
        [ -d "$_d" ] && _pool="$_d"
      done
      set -f
      for _req in libscript-redis libscript-nginx libscript-python libscript-postgres "$_asc_cust" "$_asc_meta"; do
        set +f
        _match=''
        for _f in "${_pool}/${_req}-"[0-9]*.apk; do
          [ -f "$_f" ] && _match="$_f"
        done
        set -f
        if [ -z "$_match" ]; then
          printf '[FAIL] Missing expected .apk package %s in %s\n' "$_req" "$_pool" >&2
          return 1
        fi
        "$VALIDATOR" "$_match"
        if [ "$_req" = "$_asc_meta" ]; then
          _ainsp=$("$APK_PACK" --inspect "$_match")
          for _dep in libscript-redis libscript-nginx libscript-python libscript-postgres "$_asc_cust"; do
            if ! printf '%s\n' "$_ainsp" | grep '^depend = ' | grep -q "$_dep"; then
              printf '[FAIL] %s .apk depend missing %s\n' "$_asc_meta" "$_dep" >&2
              return 1
            fi
          done
        fi
      done
      [ -f "${_pool}/APKINDEX" ] || { printf '[FAIL] APKINDEX missing in %s\n' "$_pool" >&2; return 1; }
      grep -q "^P:${_asc_meta}$" "${_pool}/APKINDEX" || { printf '[FAIL] APKINDEX missing P:%s\n' "$_asc_meta" >&2; return 1; }
      grep -q '^D:.*libscript-postgres' "${_pool}/APKINDEX" || { printf '[FAIL] APKINDEX missing D: dependency list\n' >&2; return 1; }
      ;;
  esac
}

printf '=== Part A: Declarative my_server_api_stack.packaging.json ({redis, nginx, python, my_server_api, postgres}) ===\n'
for _fmt in deb rpm apk; do
  _out_a="${TEST_TMP}/decl_${_fmt}"
  mkdir -p "$_out_a"
  STACK='' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as "$_fmt" "$STACK_JSON" \
    --out-dir "$_out_a" --multi-package --with-repo --fast-smoke
  assert_suite_complete "$_fmt" "$_out_a" "declarative-${_fmt}" 'my-server-api-stack-my-server-api' 'my-server-api-stack-meta'
done

printf '=== Part B: Ad-Hoc CLI package-as {deb,rpm,apk} ({redis, nginx, python, my_server_api, postgres}) ===\n'
MOCK_APP_SRC="${TEST_TMP}/my_server_api_src"
mkdir -p "${MOCK_APP_SRC}/bin"
printf '#!/bin/sh\nprintf "my_server_api ok\\n"\n' > "${MOCK_APP_SRC}/bin/serve.sh"
chmod 0755 "${MOCK_APP_SRC}/bin/serve.sh"

for _fmt in deb rpm apk; do
  _out_b="${TEST_TMP}/cli_${_fmt}"
  mkdir -p "$_out_b"
  STACK='' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as "$_fmt" \
    --app-name 'My Server API' \
    --app-version '1.2.0' \
    --app-publisher 'Example Platform Team' \
    --app-payload-dir "$MOCK_APP_SRC" \
    --out-dir "$_out_b" \
    --multi-package \
    --with-repo \
    --fast-smoke \
    redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16
  assert_suite_complete "$_fmt" "$_out_b" "cli-${_fmt}" 'my-server-api-core' 'my-server-api-meta'
done

printf '[PASS] Multi-package + meta-package coordination for {redis, nginx, python, my_server_api, postgres} verified across .deb, .rpm, and .apk!\n'
