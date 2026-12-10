#!/bin/sh
# ## Overview
# Defines environment variables and configurations for the component '.' stack.
# 
# ## Usage
# Source or call this script to configure the environment for ..


set -feu; _nfe_caller_this="${THIS_FILE:-}"; _nfe_caller_dir="${SCRIPT_DIR:-}"; _nfe_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _nfe_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _nfe_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _nfe_was_sourced=1
else
  THIS_FILE="${0}"
fi

case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    [ -n "${_nfe_caller_dir:-}" ] && SCRIPT_DIR="${_nfe_caller_dir}"; [ -n "${_nfe_caller_this:-}" ] && THIS_FILE="${_nfe_caller_this}"; unset SCRIPT_NAME _nfe_caller_this _nfe_caller_dir _nfe_was_sourced || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
_nfe_this="${THIS_FILE}"
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_nfe_caller_dir:-}" ] && SCRIPT_DIR="${_nfe_caller_dir}"
[ -n "${_nfe_caller_this:-}" ] && THIS_FILE="${_nfe_caller_this}"
if [ "${_nfe_was_sourced}" = '0' ] && { [ "${1:-}" = '--help' ] || [ "${1:-}" = '-h' ] || [ "${1:-}" = '/?' ] || [ "${1:-}" = '-?' ]; }; then
  printf '%s\n' "Usage: ${_nfe_this} [OPTIONS]"
  printf '%s\n' 'See script source or documentation for more details.'
  unset SCRIPT_NAME _nfe_caller_this _nfe_caller_dir _nfe_was_sourced _nfe_this || true
  exit 0
fi
unset SCRIPT_NAME _nfe_caller_this _nfe_caller_dir _nfe_was_sourced _nfe_this || true
:


