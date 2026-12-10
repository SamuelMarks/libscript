#!/bin/sh
# ## Overview
# Serves as the primary setup entry point for the `_noop` component.
# It delegates execution to the common `setup_base.sh` to provide
# consistent lifecycle management for this stub component.
# ## Usage
# Execute this script to trigger the standard setup process for `_noop`.

set -feu; _nset_caller_this="${THIS_FILE:-}"; _nset_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_nset_caller_dir:-}" ] && SCRIPT_DIR="${_nset_caller_dir}"; [ -n "${_nset_caller_this:-}" ] && THIS_FILE="${_nset_caller_this}"; unset SCRIPT_NAME _nset_caller_this _nset_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
_nset_this="${THIS_FILE}"

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/setup_base.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
STACK="${STACK%"${_nset_this}":}"
export STACK
[ -n "${_nset_caller_dir:-}" ] && SCRIPT_DIR="${_nset_caller_dir}"
[ -n "${_nset_caller_this:-}" ] && THIS_FILE="${_nset_caller_this}"
unset _nset_caller_this _nset_caller_dir _nset_this || true
