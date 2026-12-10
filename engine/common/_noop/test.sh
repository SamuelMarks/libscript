#!/bin/sh
# ## Overview
# Provides validation and testing logic for the `_noop` component.
# It ensures the environment paths are constructed and verifies if the mock
# executable is found (or reports it skipped).
# ## Usage
# Execute this script to run the tests for the `_noop` component.

set -feu; _ntst_caller_this="${THIS_FILE:-}"; _ntst_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_ntst_caller_dir:-}" ] && SCRIPT_DIR="${_ntst_caller_dir}"; [ -n "${_ntst_caller_this:-}" ] && THIS_FILE="${_ntst_caller_this}"; unset SCRIPT_NAME _ntst_caller_this _ntst_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

export LIBSCRIPT_ROOT_DIR

LIBSCRIPT_BUILD_DIR="${LIBSCRIPT_BUILD_DIR:-${TMPDIR:-/tmp}/libscript_build}"
export LIBSCRIPT_BUILD_DIR

LIBSCRIPT_DATA_DIR="${LIBSCRIPT_DATA_DIR:-${TMPDIR:-/tmp}/libscript_data}"
export LIBSCRIPT_DATA_DIR

for _p in "${LIBSCRIPT_DATA_DIR}/bin" "${HOME:-/root}/.cargo/bin"; do
  case ":${PATH}:" in
    *":${_p}:"*) ;;
    *) PATH="${_p}:${PATH}" ;;
  esac
done
export PATH

[ -d "${LIBSCRIPT_BUILD_DIR}" ] || mkdir -p -- "${LIBSCRIPT_BUILD_DIR}"
[ -d "${LIBSCRIPT_DATA_DIR}" ] || mkdir -p -- "${LIBSCRIPT_DATA_DIR}"

if command -v _noop >/dev/null 2>&1; then
  _noop --version || printf '%s\n' '_noop found'
else
  printf '%s\n' '_noop skipped (not found)'
fi
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_ntst_caller_dir:-}" ] && SCRIPT_DIR="${_ntst_caller_dir}"
[ -n "${_ntst_caller_this:-}" ] && THIS_FILE="${_ntst_caller_this}"
unset SCRIPT_NAME _ntst_caller_this _ntst_caller_dir || true
