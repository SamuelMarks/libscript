#!/bin/sh
# ## Overview
# End-to-end guest verification script executed inside the 7-platform Vagrant fleet when `LIBSCRIPT_TEST_TARGET=official-variants` is set.
# ## Usage
# ./vagrant/_common/verify_official_variants.sh

set -feu; _vov_caller_this="${THIS_FILE:-}"; _vov_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_vov_caller_this:-}" ] && THIS_FILE="${_vov_caller_this}"; [ -n "${_vov_caller_dir:-}" ] && SCRIPT_DIR="${_vov_caller_dir}"; unset SCRIPT_NAME _vov_caller_this _vov_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

_vov_this="$THIS_FILE"; _vov_dir="$SCRIPT_DIR"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/os_info.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "$SCRIPT_NAME"
unset SCRIPT_NAME || true
THIS_FILE="$_vov_this"; SCRIPT_DIR="$_vov_dir"

printf '=== [Vagrant E2E] Running Variant Resolver & Official Mappings Tests ===\n'
"${LIBSCRIPT_ROOT_DIR}/tests/test_variant_resolver.sh"
"${LIBSCRIPT_ROOT_DIR}/tests/test_platform_official_mappings.sh"
"${LIBSCRIPT_ROOT_DIR}/tests/test_docker_official_base_reuse.sh"

printf '=== [Vagrant E2E] Running Live 2x Idempotent --variant=distro Install & Package Synthesis ===\n'
for _pass in 1 2; do
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install sqlite latest --variant=distro
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install nodejs 22 --variant=distro
done

WORK_OUT=$(mktemp -d "${TMPDIR:-/tmp}/ls_vagrant_distro_pkg.XXXXXX")
case "${TARGET_OS:-}" in
  darwin)
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as pkg --variant=distro --fast-smoke --out "${WORK_OUT}/guest.pkg" nodejs 22 postgres 16
    "${LIBSCRIPT_ROOT_DIR}/devtools/audit/pkg_dmg_validation.sh" "${WORK_OUT}/guest.pkg" --mode distro --expect-brew-deps 'node@22,postgresql@16'
    ;;
  alpine)
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as apk --variant=distro --fast-smoke --out-dir "${WORK_OUT}" nodejs 22 postgres 16
    "${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh" "${WORK_OUT}/libscript-deployment-meta-1.0.0.0-r1.noarch.apk" --mode distro --expect-distro-deps 'nodejs,postgresql16'
    ;;
  debian|ubuntu)
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as deb --variant=distro --fast-smoke --out-dir "${WORK_OUT}" nodejs 22 postgres 16
    "${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh" "${WORK_OUT}/libscript-deployment-meta_1.0.0.0-1_all.deb" --mode distro --expect-distro-deps 'nodejs,postgresql'
    ;;
  rhel|fedora|centos|rocky|almalinux)
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as rpm --variant=distro --fast-smoke --out-dir "${WORK_OUT}" nodejs 22 postgres 16
    "${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh" "${WORK_OUT}/libscript-deployment-meta-1.0.0.0-1.noarch.rpm" --mode distro --expect-distro-deps 'nodejs,postgresql'
    ;;
  freebsd)
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as txz --variant=distro --ocijail --out "${WORK_OUT}/guest.txz" nodejs 22 postgres 16
    ;;
  sunos)
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as p5p --variant=distro --out "${WORK_OUT}/guest.p5p" nodejs 22 postgres 16
    ;;
esac
rm -rf "$WORK_OUT"
printf '[PASS] Vagrant guest official-variants end-to-end verification succeeded.\n'
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_vov_caller_dir:-}" ] && SCRIPT_DIR="${_vov_caller_dir}"; [ -n "${_vov_caller_this:-}" ] && THIS_FILE="${_vov_caller_this}"; unset SCRIPT_NAME _vov_caller_this _vov_caller_dir || true
if (return 0 2>/dev/null); then return 0; else exit 0; fi
