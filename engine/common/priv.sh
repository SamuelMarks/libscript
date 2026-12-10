#!/bin/sh
# ## Overview
# Detects and configures privilege escalation tools (sudo, doas, su).
# It exports the `priv` function to transparently execute commands with
# root privileges depending on the available system utility and user identity.
# ## Usage
# Source this file and prefix commands requiring elevated rights with `priv`.
set -feu
_priv_caller_this="${THIS_FILE:-}"; _priv_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "$_priv_caller_this" ] && THIS_FILE="$_priv_caller_this"
    [ -n "$_priv_caller_dir" ] && SCRIPT_DIR="$_priv_caller_dir"
    unset SCRIPT_NAME _priv_caller_this _priv_caller_dir || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR:-$(dirname "$THIS_FILE")/..}/engine/common/os_info.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}" 2>/dev/null || true
unset SCRIPT_NAME || true



if [ "${TARGET_OS}" = "windows" ] || [ "${TARGET_OS}" = "mingw" ] || [ "${TARGET_OS}" = "cygwin" ] || [ "${TARGET_OS}" = "msdos" ] || [ "${IS_MSDOS:-0}" = "1" ]; then
  PRIV=''
elif [ "${PRIV+x}" = 'x' ]; then
  true;
elif [ "$(id -u)" = "0" ]; then
  PRIV='';
elif command -v sudo >/dev/null 2>&1 ; then
  if sudo -n true >/dev/null 2>&1; then
    PRIV='sudo';
  else
    PRIV='';
  fi
elif command -v doas >/dev/null 2>&1 ; then
  PRIV='doas';
else
  >&2 printf "Error: This script must be run as root or with sudo/doas privileges.\n"
  exit 1
fi
export PRIV;

if command -v sudo >/dev/null 2>&1; then
  # ## priv_as
  # Executes command as specified user via sudo.
  priv_as() {
    user="${1}"
    shift
    sudo -u "${user}" "$@"
  }
elif command -v doas >/dev/null 2>&1; then
  # ## priv_as
  # Executes command as specified user via doas.
  priv_as() {
    user="${1}"
    shift
    doas -u "${user}" "$@"
  }
elif command -v su >/dev/null 2>&1; then
  # ## priv_as
  # Executes command as specified user via su.
  priv_as() {
    user="${1}"
    shift
    cmd=""
    for arg; do
      escaped_arg=$(printf "%s" "$arg" | sed "s/'/'\"'\"'/g")
      cmd="${cmd}'${escaped_arg}' "
    done

    su - "${user}" -c "sh -c ${cmd}"
  }
else
  # ## priv_as
  # Executes command as specified user via su fallback.
  priv_as() {
    user="${1}"
    shift
    su "${user}" -- -x -c "$*"
  }
fi


if [ -n "${PRIV}" ]; then
  # ## priv
  # Executes command with root/superuser privileges.
  priv() { if [ "${LIBSCRIPT_SKIP_SYSTEM_DEPS:-0}" = "1" ]; then return 0; fi; "${PRIV}" "$@"; }
else
  # ## priv
  # Executes command without elevated privileges fallback.
  priv() { if [ "${LIBSCRIPT_SKIP_SYSTEM_DEPS:-0}" = "1" ]; then return 0; fi; "$@"; }
fi

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_priv_caller_dir:-}" ] && SCRIPT_DIR="$_priv_caller_dir"
[ -n "${_priv_caller_this:-}" ] && THIS_FILE="$_priv_caller_this"
unset SCRIPT_NAME _priv_caller_this _priv_caller_dir || true
