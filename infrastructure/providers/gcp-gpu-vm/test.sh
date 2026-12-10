#!/bin/sh
# ## Overview
# Test suite for the gpu-vm component.
#
# ## Usage
# Execute this script to perform a component-specific test.

set -feu; _ggpu_tst_caller_this="${THIS_FILE:-}"; _ggpu_tst_caller_dir="${SCRIPT_DIR:-}"; _ggpu_tst_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _ggpu_tst_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _ggpu_tst_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _ggpu_tst_was_sourced=1
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    [ -n "${_ggpu_tst_caller_dir:-}" ] && SCRIPT_DIR="${_ggpu_tst_caller_dir}"; [ -n "${_ggpu_tst_caller_this:-}" ] && THIS_FILE="${_ggpu_tst_caller_this}"
    unset SCRIPT_NAME _ggpu_tst_caller_this _ggpu_tst_caller_dir _ggpu_tst_was_sourced || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
unset SCRIPT_NAME || true
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

if [ -f "$SCRIPT_DIR/env.sh" ]; then
  _ggpu_tst_self_this="${THIS_FILE}"; _ggpu_tst_self_dir="${SCRIPT_DIR}"
  SCRIPT_NAME="$SCRIPT_DIR/env.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  THIS_FILE="${_ggpu_tst_self_this}"; SCRIPT_DIR="${_ggpu_tst_self_dir}"
  unset _ggpu_tst_self_this _ggpu_tst_self_dir || true
fi

_ggpu_tst_rc=0
if [ -f "$SCRIPT_DIR/cli.sh" ]; then
  STACK='' sh "$SCRIPT_DIR/cli.sh" --help >/dev/null || _ggpu_tst_rc=$?
fi

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_ggpu_tst_caller_dir:-}" ] && SCRIPT_DIR="${_ggpu_tst_caller_dir}"
[ -n "${_ggpu_tst_caller_this:-}" ] && THIS_FILE="${_ggpu_tst_caller_this}"
unset SCRIPT_NAME _ggpu_tst_caller_this _ggpu_tst_caller_dir || true
if [ "${_ggpu_tst_rc}" -ne 0 ]; then
  if [ "${_ggpu_tst_was_sourced}" = '1' ]; then
    unset _ggpu_tst_was_sourced || true
    return "${_ggpu_tst_rc}"
  fi
  unset _ggpu_tst_was_sourced || true
  exit "${_ggpu_tst_rc}"
fi
unset _ggpu_tst_rc _ggpu_tst_was_sourced || true
