#!/bin/sh
# ## Overview
# Lifecycle script for semver.sh.
#
# ## Usage
# Refer to the internal functions of semver.sh for implementation details.


set -feu
_sv_caller_this="${THIS_FILE:-}"; _sv_caller_dir="${SCRIPT_DIR:-}"; _sv_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _sv_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _sv_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _sv_was_sourced=1
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    [ -n "${_sv_caller_dir:-}" ] && SCRIPT_DIR="${_sv_caller_dir}"; [ -n "${_sv_caller_this:-}" ] && THIS_FILE="${_sv_caller_this}"; unset SCRIPT_NAME _sv_caller_this _sv_caller_dir _sv_was_sourced || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
_sv_this="${THIS_FILE}"
_sv_dir="${SCRIPT_DIR}"

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/log.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true

STACK="${STACK%"${_sv_this}":}"
export STACK
[ -n "${_sv_caller_dir:-}" ] && SCRIPT_DIR="${_sv_caller_dir}"
[ -n "${_sv_caller_this:-}" ] && THIS_FILE="${_sv_caller_this}"
_sv_run_cli=0
[ "${_sv_was_sourced}" = '0' ] && _sv_run_cli=1
unset _sv_caller_this _sv_caller_dir _sv_was_sourced || true

if [ "${_sv_run_cli}" = '1' ]; then
  unset _sv_run_cli || true
  if [ "${1:-}" = '--help' ] || [ "${1:-}" = '-h' ]; then
    log_info "Usage: ${_sv_this} [OPTIONS]"
    log_info 'See script source or documentation for more details.'
    unset _sv_this _sv_dir || true
    exit 0
  fi

  if [ -z "${1:-}" ] || [ -z "${2:-}" ]; then
    log_info "Usage: ${_sv_this} <version> <constraint>"
    unset _sv_this _sv_dir || true
    exit 2
  fi

  jq -e -L "$_sv_dir" -n --arg v "$1" --arg c "$2" 'include "semver"; semver_satisfies($v; $c)' >/dev/null 2>&1
  exit $?
fi
unset _sv_run_cli _sv_this _sv_dir || true
