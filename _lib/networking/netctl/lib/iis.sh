#!/bin/sh
# ## Overview
# Network control library module for iis.
#
# ## Usage
# This script provides internal functions and should not be executed directly.

set -feu; _nci_caller_this="${THIS_FILE:-}"; _nci_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_nci_caller_dir:-}" ] && SCRIPT_DIR="${_nci_caller_dir}"; [ -n "${_nci_caller_this:-}" ] && THIS_FILE="${_nci_caller_this}"; unset SCRIPT_NAME _nci_caller_this _nci_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
unset SCRIPT_NAME || true
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

printf 'IIS is a Windows-only feature.\n' >&2
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_nci_caller_dir:-}" ] && SCRIPT_DIR="${_nci_caller_dir}"
[ -n "${_nci_caller_this:-}" ] && THIS_FILE="${_nci_caller_this}"
unset SCRIPT_NAME _nci_caller_this _nci_caller_dir || true
if (return 0 2>/dev/null); then return 1; else exit 1; fi
