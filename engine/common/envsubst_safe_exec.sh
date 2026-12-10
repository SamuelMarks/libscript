#!/bin/sh
# ## Overview
# Executable wrapper for the `envsubst_safe` utility function. This script exposes the `envsubst_safe` POSIX/awk logic so it can be called directly as a shell command (e.g. within pipes or as a standalone script) rather than sourced as a library function.
# ## Usage
# `./envsubst_safe_exec.sh [file_path]` or `echo "..." | ./envsubst_safe_exec.sh`
set -feu
_envsubst_safe_exec_caller_this="${THIS_FILE:-}"; _envsubst_safe_exec_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "$_envsubst_safe_exec_caller_this" ] && THIS_FILE="$_envsubst_safe_exec_caller_this"
    [ -n "$_envsubst_safe_exec_caller_dir" ] && SCRIPT_DIR="$_envsubst_safe_exec_caller_dir"
    unset SCRIPT_NAME || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)

SCRIPT_NAME="${DIR}"'/envsubst_safe.sh'
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_envsubst_safe_exec_caller_dir:-}" ] && SCRIPT_DIR="$_envsubst_safe_exec_caller_dir"
[ -n "${_envsubst_safe_exec_caller_this:-}" ] && THIS_FILE="$_envsubst_safe_exec_caller_this"
unset SCRIPT_NAME _envsubst_safe_exec_caller_this _envsubst_safe_exec_caller_dir || true
envsubst_safe "$@"
