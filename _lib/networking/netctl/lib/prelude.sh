#!/bin/sh
# ## Overview
# Common preamble and initialization logic shared across scripts.
# 
# ## Usage
# This script is intended to be sourced by other scripts, not executed directly.
set -feu; _ncp_caller_this="${THIS_FILE:-}"; _ncp_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_ncp_caller_dir:-}" ] && SCRIPT_DIR="${_ncp_caller_dir}"; [ -n "${_ncp_caller_this:-}" ] && THIS_FILE="${_ncp_caller_this}"; unset SCRIPT_NAME _ncp_caller_this _ncp_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
unset SCRIPT_NAME || true
_RAW_DIR="$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)"
# If THIS_FILE resolves to netctl.sh, its dirname is the root. If it resolves to lib/prelude.sh, its dirname is lib.
case "$_RAW_DIR" in
  */LIB|*/lib) NETCTL_DIR="${NETCTL_DIR:-${_RAW_DIR%/*}}" ;;
  *) NETCTL_DIR="${NETCTL_DIR:-$_RAW_DIR}" ;;
esac

export NETCTL_DIR
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_ncp_caller_dir:-}" ] && SCRIPT_DIR="${_ncp_caller_dir}"
[ -n "${_ncp_caller_this:-}" ] && THIS_FILE="${_ncp_caller_this}"
unset SCRIPT_NAME _ncp_caller_this _ncp_caller_dir || true
