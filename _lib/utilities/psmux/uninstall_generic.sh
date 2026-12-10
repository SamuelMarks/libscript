#!/bin/sh
# ## Overview
# Generic uninstall implementation for psmux.
#
# ## Usage
# Dispatches to `uninstall_generic.sh`.

set -feu; _psmux_ug_caller_this="${THIS_FILE:-}"; _psmux_ug_caller_dir="${SCRIPT_DIR:-}"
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
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    [ -n "${_psmux_ug_caller_dir:-}" ] && SCRIPT_DIR="${_psmux_ug_caller_dir}"; [ -n "${_psmux_ug_caller_this:-}" ] && THIS_FILE="${_psmux_ug_caller_this}"
    unset SCRIPT_NAME _psmux_ug_caller_this _psmux_ug_caller_dir || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
unset SCRIPT_NAME || true
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export DIR="${SCRIPT_DIR}"

_psmux_self_this="${THIS_FILE}"
_psmux_self_dir="${SCRIPT_DIR}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/uninstall_generic.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="${_psmux_self_this}"
SCRIPT_DIR="${_psmux_self_dir}"
unset _psmux_self_this _psmux_self_dir || true

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_psmux_ug_caller_dir:-}" ] && SCRIPT_DIR="${_psmux_ug_caller_dir}"
[ -n "${_psmux_ug_caller_this:-}" ] && THIS_FILE="${_psmux_ug_caller_this}"
unset SCRIPT_NAME _psmux_ug_caller_this _psmux_ug_caller_dir || true
