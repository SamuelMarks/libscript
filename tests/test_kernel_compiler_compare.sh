#!/bin/sh
# ## Overview
# Integration test suite for the Linux kernel multi-compiler Kbuild engine,
# declarative OS profile resolution (`resolve_stack.jq`), ELF/System.map diff,
# and boot verification (`_lib/kernel/linux/compare_compilers.sh`).
# ## Usage
# ./tests/test_kernel_compiler_compare.sh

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
export LIBSCRIPT_ROOT_DIR

# ## verify_kernel_profiles_resolution
# Verifies that all declarative Linux kernel compiler profiles resolve cleanly via resolve_stack.jq.
verify_kernel_profiles_resolution() {
  if ! command -v jq >/dev/null 2>&1; then
    return 0
  fi
  for _prof in linux-kernel-gcc-tiny.json linux-kernel-clang-tiny.json linux-kernel-tcc-tiny.json linux-kernel-edgcpp-tiny.json linux-kernel-edgcpp-4.19-tiny.json linux-kernel-edgcpp-5.15-tiny.json linux-kernel-edgcpp-6.1-tiny.json linux-kernel-edgcpp-6.12-tiny.json linux-kernel-custom-cc-tiny.json linux-kernel-gcc-defconfig.json linux-kernel-edgcpp-defconfig.json linux-kernel-custom-cc-defconfig.json; do
    _prof_path="${LIBSCRIPT_ROOT_DIR}/synthesis/profiles/linux/${_prof}"
    [ -f "${_prof_path}" ]
    _plan="$(jq -L "${LIBSCRIPT_ROOT_DIR}/engine/common" -L "${LIBSCRIPT_ROOT_DIR}/engine/solver" --arg target_os linux -f "${LIBSCRIPT_ROOT_DIR}/engine/solver/resolve_stack.jq" "${_prof_path}")"
    printf '%s\n' "${_plan}" | grep -q '"LINUX_BUILD_TOOLCHAIN"'
  done
}

# ## verify_kernel_compiler_matrix
# Runs _lib/kernel/linux/compare_compilers.sh twice consecutively in an isolated workspace and verifies the comparison JSON report.
verify_kernel_compiler_matrix() {
  _kcc_tmp="$(mktemp -d "${TMPDIR:-/tmp}/libscript-kcc-test.XXXXXX")"
  unset SCRIPT_NAME || true
  LIBSCRIPT_TARGET_SYSROOT="${_kcc_tmp}/sysroot" LIBSCRIPT_BUILD_DIR="${_kcc_tmp}/build" "${LIBSCRIPT_ROOT_DIR}/_lib/kernel/linux/compare_compilers.sh"
  LIBSCRIPT_TARGET_SYSROOT="${_kcc_tmp}/sysroot" LIBSCRIPT_BUILD_DIR="${_kcc_tmp}/build" "${LIBSCRIPT_ROOT_DIR}/_lib/kernel/linux/compare_compilers.sh"

  _kreport="${_kcc_tmp}/build/kernel-compiler-comparison.json"
  [ -f "${_kreport}" ]
  grep -q '"LIBSCRIPT_KERNEL_BOOT_OK"' "${_kreport}"
  grep -q '"compiler_id": "edgcpp"' "${_kreport}"
  grep -q '"compiler_id": "custom-cc"' "${_kreport}"
  rm -rf "${_kcc_tmp}" 2>/dev/null || true
}

verify_kernel_profiles_resolution
verify_kernel_compiler_matrix

printf '[PASS] Linux kernel multi-compiler comparison and profile resolution tests succeeded!
'
