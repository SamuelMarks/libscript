#!/bin/sh
# ## Overview
# Logs reader for databases/postgres.
#
# ## Usage
# ./logs.sh [tail|-f]

set -feu
_logs_caller_this="${THIS_FILE:-}"; _logs_caller_dir="${SCRIPT_DIR:-}"; _logs_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _logs_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _logs_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _logs_was_sourced=1
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    [ -n "${_logs_caller_dir:-}" ] && SCRIPT_DIR="${_logs_caller_dir}"; [ -n "${_logs_caller_this:-}" ] && THIS_FILE="${_logs_caller_this}"
    unset SCRIPT_NAME _logs_caller_this _logs_caller_dir _logs_was_sourced || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR
unset SCRIPT_NAME || true

_logs_self_this="${THIS_FILE}"
_logs_self_dir="${SCRIPT_DIR}"
if [ -f "${SCRIPT_DIR}/env.sh" ]; then
  SCRIPT_NAME="${SCRIPT_DIR}/env.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  THIS_FILE="${_logs_self_this}"
  SCRIPT_DIR="${_logs_self_dir}"
fi

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/service.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="${_logs_self_this}"
SCRIPT_DIR="${_logs_self_dir}"
unset _logs_self_this _logs_self_dir || true

_logs_rc=0
libscript_service logs "postgresql-${POSTGRES_VERSION:-15}" "$@" || _logs_rc=$?

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_logs_caller_dir:-}" ] && SCRIPT_DIR="${_logs_caller_dir}"
[ -n "${_logs_caller_this:-}" ] && THIS_FILE="${_logs_caller_this}"
unset SCRIPT_NAME _logs_caller_this _logs_caller_dir || true
if [ "${_logs_was_sourced}" = '1' ]; then
  unset _logs_was_sourced || true
  return "${_logs_rc}"
fi
unset _logs_was_sourced || true
exit "${_logs_rc}"
