#!/bin/sh
# ## Overview
# Logs reader for _common/_noop.
#
# ## Usage
# ./logs.sh [tail|-f]

set -feu; _nlog_caller_this="${THIS_FILE:-}"; _nlog_caller_dir="${SCRIPT_DIR:-}"; _nlog_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _nlog_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _nlog_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _nlog_was_sourced=1
else
  THIS_FILE="${0}"
fi

case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    [ -n "${_nlog_caller_dir:-}" ] && SCRIPT_DIR="${_nlog_caller_dir}"; [ -n "${_nlog_caller_this:-}" ] && THIS_FILE="${_nlog_caller_this}"; unset SCRIPT_NAME _nlog_caller_this _nlog_caller_dir _nlog_was_sourced || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR

printf '%s\n' 'No logging implemented for this component.'
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_nlog_caller_dir:-}" ] && SCRIPT_DIR="${_nlog_caller_dir}"
[ -n "${_nlog_caller_this:-}" ] && THIS_FILE="${_nlog_caller_this}"
_nlog_src="${_nlog_was_sourced}"
unset SCRIPT_NAME _nlog_caller_this _nlog_caller_dir _nlog_was_sourced || true
if [ "${_nlog_src}" = '0' ]; then unset _nlog_src || true; exit 0; fi
unset _nlog_src || true
