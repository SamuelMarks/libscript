#!/bin/sh
# ## Overview
# Creates and configures an IIS site and FastCGI handler.
# ## Usage
# ./create_server_block.sh [options]
# When running on Windows environments (or under Cygwin/MSYS2), delegates
# execution to create_server_block.ps1 via PowerShell.
set -feu; _csb_caller_this="${THIS_FILE:-}"; _csb_caller_dir="${SCRIPT_DIR:-}"; _csb_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _csb_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _csb_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _csb_was_sourced=1
else
  THIS_FILE="${0}"
fi
unset SCRIPT_NAME || true
case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    [ -n "${_csb_caller_this:-}" ] && THIS_FILE="${_csb_caller_this}"; [ -n "${_csb_caller_dir:-}" ] && SCRIPT_DIR="${_csb_caller_dir}"; unset SCRIPT_NAME _csb_caller_this _csb_caller_dir _csb_was_sourced || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

if [ -z "${ENV_SCRIPT_FILE+x}" ]; then
  >&2 printf 'ENV_SCRIPT_FILE must be set\n'
  STACK="${STACK%"${THIS_FILE}":}"
  export STACK
  [ -n "${_csb_caller_this:-}" ] && THIS_FILE="${_csb_caller_this}"
  [ -n "${_csb_caller_dir:-}" ] && SCRIPT_DIR="${_csb_caller_dir}"
  unset SCRIPT_NAME _csb_caller_this _csb_caller_dir || true
  if [ "${_csb_was_sourced}" = '1' ]; then
    unset _csb_was_sourced || true
    return 3
  fi
  unset _csb_was_sourced || true
  exit 3
fi

PS1_SCRIPT="${SCRIPT_DIR}/create_server_block.ps1"
_csb_rc=0
if command -v powershell.exe >/dev/null 2>&1; then
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "${PS1_SCRIPT}" 2>/dev/null || printf '%s' "${PS1_SCRIPT}")" "$@" || _csb_rc=$?
elif command -v pwsh >/dev/null 2>&1; then
  pwsh -NoProfile -File "${PS1_SCRIPT}" "$@" || _csb_rc=$?
else
  printf '%s\n' 'IIS server block creation requires PowerShell on Windows.' >&2
  _csb_rc=1
fi

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_csb_caller_this:-}" ] && THIS_FILE="${_csb_caller_this}"
[ -n "${_csb_caller_dir:-}" ] && SCRIPT_DIR="${_csb_caller_dir}"
unset SCRIPT_NAME _csb_caller_this _csb_caller_dir || true
if [ "${_csb_was_sourced}" = '1' ]; then
  unset _csb_was_sourced || true
  return "${_csb_rc}"
fi
unset _csb_was_sourced || true
exit "${_csb_rc}"
