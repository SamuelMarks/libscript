#!/bin/sh
# ## Overview
# Primary setup script for the GCP Cloud TPU VM component.
#
# ## Usage
# Sources `setup_base.sh` to route to generic or OS-specific implementations.

set -feu; _gtpu_stp_caller_this="${THIS_FILE:-}"; _gtpu_stp_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_gtpu_stp_caller_dir:-}" ] && SCRIPT_DIR="${_gtpu_stp_caller_dir}"; [ -n "${_gtpu_stp_caller_this:-}" ] && THIS_FILE="${_gtpu_stp_caller_this}"
    unset SCRIPT_NAME _gtpu_stp_caller_this _gtpu_stp_caller_dir || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
unset SCRIPT_NAME || true
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

if [ "${1:-}" = '--help' ] || [ "${1:-}" = '-h' ]; then
  printf '%s\n' "Usage: ${THIS_FILE}"
  printf '%s\n' 'See README.md for details.'
  STACK="${STACK%"${THIS_FILE}":}"
  export STACK
  [ -n "${_gtpu_stp_caller_dir:-}" ] && SCRIPT_DIR="${_gtpu_stp_caller_dir}"
  [ -n "${_gtpu_stp_caller_this:-}" ] && THIS_FILE="${_gtpu_stp_caller_this}"
  unset SCRIPT_NAME _gtpu_stp_caller_this _gtpu_stp_caller_dir || true
  if (return 0 2>/dev/null); then return 0; else exit 0; fi
fi

_gtpu_stp_self_this="${THIS_FILE}"; _gtpu_stp_self_dir="${SCRIPT_DIR}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/setup_base.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="${_gtpu_stp_self_this}"; SCRIPT_DIR="${_gtpu_stp_self_dir}"
unset _gtpu_stp_self_this _gtpu_stp_self_dir || true

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_gtpu_stp_caller_dir:-}" ] && SCRIPT_DIR="${_gtpu_stp_caller_dir}"
[ -n "${_gtpu_stp_caller_this:-}" ] && THIS_FILE="${_gtpu_stp_caller_this}"
unset SCRIPT_NAME _gtpu_stp_caller_this _gtpu_stp_caller_dir || true
