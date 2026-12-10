#!/bin/sh
# ## Overview
# Provides the command-line interface logic for the `_noop` component.
# This component acts as a stub or template, meaning this script intentionally
# executes a no-operation and exits successfully.
# ## Usage
# Execute this script to trigger the no-op CLI behavior.
set -feu; _ncli_caller_this="${THIS_FILE:-}"; _ncli_caller_dir="${SCRIPT_DIR:-}"; _ncli_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _ncli_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _ncli_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _ncli_was_sourced=1
else
  THIS_FILE="${0}"
fi

case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    [ -n "${_ncli_caller_dir:-}" ] && SCRIPT_DIR="${_ncli_caller_dir}"; [ -n "${_ncli_caller_this:-}" ] && THIS_FILE="${_ncli_caller_this}"; unset SCRIPT_NAME _ncli_caller_this _ncli_caller_dir _ncli_was_sourced || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

# No-op cli
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_ncli_caller_dir:-}" ] && SCRIPT_DIR="${_ncli_caller_dir}"
[ -n "${_ncli_caller_this:-}" ] && THIS_FILE="${_ncli_caller_this}"
_ncli_src="${_ncli_was_sourced}"
unset SCRIPT_NAME _ncli_caller_this _ncli_caller_dir _ncli_was_sourced || true
if [ "${_ncli_src}" = '0' ]; then unset _ncli_src || true; exit 0; fi
unset _ncli_src || true
