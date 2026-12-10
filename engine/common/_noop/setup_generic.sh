#!/bin/sh
# ## Overview
# Provides the generic, fallback installation logic for the `_noop` component.
# Since `_noop` is a stub, this script serves as a structural placeholder
# for generic setup implementations.
# ## Usage
# Typically called internally by `setup.sh` when a platform-specific setup script is not found.
set -feu; _nsg_caller_this="${THIS_FILE:-}"; _nsg_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_nsg_caller_dir:-}" ] && SCRIPT_DIR="${_nsg_caller_dir}"; [ -n "${_nsg_caller_this:-}" ] && THIS_FILE="${_nsg_caller_this}"; unset SCRIPT_NAME _nsg_caller_this _nsg_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_nsg_caller_dir:-}" ] && SCRIPT_DIR="${_nsg_caller_dir}"
[ -n "${_nsg_caller_this:-}" ] && THIS_FILE="${_nsg_caller_this}"
unset SCRIPT_NAME _nsg_caller_this _nsg_caller_dir || true
