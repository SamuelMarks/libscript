#!/bin/sh
# ## Overview
# Serves as the primary uninstall entry point for the `_noop` component.
# It delegates execution to the common `uninstall_base.sh` to provide
# consistent teardown management for this stub component.
# ## Usage
# Execute this script to trigger the standard uninstallation process for `_noop`.

set -feu; _nun_caller_this="${THIS_FILE:-}"; _nun_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_nun_caller_dir:-}" ] && SCRIPT_DIR="${_nun_caller_dir}"; [ -n "${_nun_caller_this:-}" ] && THIS_FILE="${_nun_caller_this}"; unset SCRIPT_NAME _nun_caller_this _nun_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
_nun_this="${THIS_FILE}"

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/uninstall_base.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
STACK="${STACK%"${_nun_this}":}"
export STACK
[ -n "${_nun_caller_dir:-}" ] && SCRIPT_DIR="${_nun_caller_dir}"
[ -n "${_nun_caller_this:-}" ] && THIS_FILE="${_nun_caller_this}"
unset _nun_caller_this _nun_caller_dir _nun_this || true
