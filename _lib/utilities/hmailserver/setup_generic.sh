#!/bin/sh
# ## Overview
# Generic setup module for hMailServer (Windows-native mail transfer agent).
#
# ## Usage
# Execute this script to install and configure hmailserver on the local system.

set -feu; _hm_sg_caller_this="${THIS_FILE:-}"; _hm_sg_caller_dir="${SCRIPT_DIR:-}"; _hm_sg_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _hm_sg_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _hm_sg_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _hm_sg_was_sourced=1
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    [ -n "${_hm_sg_caller_dir:-}" ] && SCRIPT_DIR="${_hm_sg_caller_dir}"; [ -n "${_hm_sg_caller_this:-}" ] && THIS_FILE="${_hm_sg_caller_this}"
    unset SCRIPT_NAME _hm_sg_caller_this _hm_sg_caller_dir _hm_sg_was_sourced || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
unset SCRIPT_NAME || true
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

_hm_self_this="${THIS_FILE}"
_hm_self_dir="${SCRIPT_DIR}"
for _hm_lib in 'engine/common/log.sh' 'engine/common/os_info.sh'; do
  if [ -f "${LIBSCRIPT_ROOT_DIR}/${_hm_lib}" ]; then
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_hm_lib}"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}"
    unset SCRIPT_NAME || true
  fi
done
THIS_FILE="${_hm_self_this}"
SCRIPT_DIR="${_hm_self_dir}"
unset _hm_self_this _hm_self_dir _hm_lib || true

_hm_rc=0
log_info 'hMailServer is the native mail transfer agent for Microsoft Windows.'
if [ "${UNAME:-}" != 'CYGWIN_NT' ] && [ "${UNAME:-}" != 'MINGW64_NT' ]; then
  if command -v exim >/dev/null 2>&1 || command -v exim4 >/dev/null 2>&1; then
    log_info 'Mail transfer agent (exim) is already installed.'
  else
    log_info 'On POSIX platforms, Exim is recommended. Invoking Exim setup...'
    STACK='' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install exim latest "$@" || _hm_rc=$?
  fi
fi

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_hm_sg_caller_dir:-}" ] && SCRIPT_DIR="${_hm_sg_caller_dir}"
[ -n "${_hm_sg_caller_this:-}" ] && THIS_FILE="${_hm_sg_caller_this}"
unset SCRIPT_NAME _hm_sg_caller_this _hm_sg_caller_dir || true
if [ "${_hm_rc}" -ne 0 ]; then
  if [ "${_hm_sg_was_sourced}" = '1' ]; then
    unset _hm_sg_was_sourced || true
    return "${_hm_rc}"
  fi
  unset _hm_sg_was_sourced || true
  exit "${_hm_rc}"
fi
unset _hm_rc _hm_sg_was_sourced || true
