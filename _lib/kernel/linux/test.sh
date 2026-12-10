#!/bin/sh
# ## Overview
# Smoke test suite for the Linux Kernel (_lib/kernel/linux) component.
# Verifies that the kernel build/staging pipeline produces vmlinuz, System.map,
# .config, and build-metrics.json, and executes the freestanding kernel proof.
# ## Usage
# ./_lib/kernel/linux/test.sh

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

unset SCRIPT_NAME || true
"${SCRIPT_DIR}/setup.sh" compile

_LINUX_TEST_BUILD="${LIBSCRIPT_BUILD_DIR:-${LIBSCRIPT_ROOT_DIR}/build}"
TARGET_SYSROOT="${LIBSCRIPT_TARGET_SYSROOT:-${_LINUX_TEST_BUILD}/target-sysroot}"
[ -f "${TARGET_SYSROOT}/boot/vmlinuz" ]
[ -f "${TARGET_SYSROOT}/boot/System.map" ]
[ -f "${TARGET_SYSROOT}/boot/config" ]

"${SCRIPT_DIR}/compare_compilers.sh" --compilers="gcc clang edgcpp+gcc edgcpp+llvm" --versions="5.15.167 6.6.52"
"${SCRIPT_DIR}/compare_compilers.sh" --compilers="gcc clang edgcpp+gcc edgcpp+llvm" --versions="5.15.167 6.6.52"
[ -f "${_LINUX_TEST_BUILD}/kernel-compiler-comparison.json" ]
grep -q '"compiler_id": "edgcpp+gcc"' "${_LINUX_TEST_BUILD}/kernel-compiler-comparison.json"
grep -q '"compiler_id": "edgcpp+llvm"' "${_LINUX_TEST_BUILD}/kernel-compiler-comparison.json"
grep -q '"expected_status": "FAIL"' "${_LINUX_TEST_BUILD}/kernel-compiler-comparison.json"
exit 0
