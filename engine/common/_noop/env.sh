#!/bin/sh
# ## Overview
# Defines environment variables for the `_noop` component.
# As a stub component, it intentionally exports no variables, serving
# as a structural placeholder.
# ## Usage
# Source this file to apply (no-op) environment variables for `_noop` into the current shell session.

set -feu; _noop_caller_this="${THIS_FILE:-}"; _noop_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_noop_caller_dir:-}" ] && SCRIPT_DIR="${_noop_caller_dir}"; [ -n "${_noop_caller_this:-}" ] && THIS_FILE="${_noop_caller_this}"; unset SCRIPT_NAME _noop_caller_this _noop_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

_EB_CALLER_THIS="${THIS_FILE}"
_EB_CALLER_DIR="${SCRIPT_DIR}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/env_base.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME _EB_CALLER_THIS _EB_CALLER_DIR || true

# No env vars
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_noop_caller_dir:-}" ] && SCRIPT_DIR="${_noop_caller_dir}"; [ -n "${_noop_caller_this:-}" ] && THIS_FILE="${_noop_caller_this}"; unset SCRIPT_NAME _noop_caller_this _noop_caller_dir || true
