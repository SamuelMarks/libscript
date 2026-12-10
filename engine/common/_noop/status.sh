#!/bin/sh
# ## Overview
# Status check for _common/_noop.
#
# ## Usage
# ./status.sh

set -feu; _nst_caller_this="${THIS_FILE:-}"; _nst_caller_dir="${SCRIPT_DIR:-}"; _nst_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _nst_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _nst_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _nst_was_sourced=1
else
  THIS_FILE="${0}"
fi

case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    [ -n "${_nst_caller_dir:-}" ] && SCRIPT_DIR="${_nst_caller_dir}"; [ -n "${_nst_caller_this:-}" ] && THIS_FILE="${_nst_caller_this}"; unset SCRIPT_NAME _nst_caller_this _nst_caller_dir _nst_was_sourced || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR
_nst_dir="${SCRIPT_DIR}"
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_nst_caller_dir:-}" ] && SCRIPT_DIR="${_nst_caller_dir}"
[ -n "${_nst_caller_this:-}" ] && THIS_FILE="${_nst_caller_this}"
_nst_src="${_nst_was_sourced}"
unset SCRIPT_NAME _nst_caller_this _nst_caller_dir _nst_was_sourced || true

if [ -f "${_nst_dir}/test.sh" ]; then
  if [ "${_nst_src}" = '0' ]; then
    _nst_test="${_nst_dir}/test.sh"
    unset _nst_dir _nst_src || true
    exec "${_nst_test}" "$@"
  fi
  SCRIPT_NAME="${_nst_dir}/test.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
fi
unset _nst_dir || true
if [ "${_nst_src}" = '0' ]; then unset _nst_src || true; exit 0; fi
unset _nst_src || true
