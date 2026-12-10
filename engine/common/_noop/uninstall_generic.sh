#!/bin/sh
# ## Overview
# Provides the generic, fallback uninstallation logic for the `_noop` component.
# It delegates to the common `uninstall_generic.sh` script to perform
# standard cleanup for this stub.
# ## Usage
# Typically called internally by `uninstall.sh` when a platform-specific uninstaller is not found.

set -feu; _nug_caller_this="${THIS_FILE:-}"; _nug_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_nug_caller_dir:-}" ] && SCRIPT_DIR="${_nug_caller_dir}"; [ -n "${_nug_caller_this:-}" ] && THIS_FILE="${_nug_caller_this}"; unset SCRIPT_NAME _nug_caller_this _nug_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export DIR="${SCRIPT_DIR}"
_nug_this="${THIS_FILE}"

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/uninstall_generic.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
STACK="${STACK%"${_nug_this}":}"
export STACK
[ -n "${_nug_caller_dir:-}" ] && SCRIPT_DIR="${_nug_caller_dir}"
[ -n "${_nug_caller_this:-}" ] && THIS_FILE="${_nug_caller_this}"
unset _nug_caller_this _nug_caller_dir _nug_this || true
