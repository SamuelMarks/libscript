#!/bin/sh
# ## Overview
# Executable wrapper for the `find_replace` utility function. This script exposes the `awk`-based literal string replacement logic so it can be called directly as a shell command rather than sourced as a library function.
# ## Usage
# `./find_replace_exec.sh "search_string" "replacement_string" "filename"` It prints the replaced file content to stdout.
set -feu
_find_replace_exec_caller_this="${THIS_FILE:-}"; _find_replace_exec_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "$_find_replace_exec_caller_this" ] && THIS_FILE="$_find_replace_exec_caller_this"
    [ -n "$_find_replace_exec_caller_dir" ] && SCRIPT_DIR="$_find_replace_exec_caller_dir"
    unset SCRIPT_NAME || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

# Usage: ./find_replace_exec.sh "search_string" "replacement_string" filename

DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)

SCRIPT_NAME="${DIR}"'/find_replace.sh'
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_find_replace_exec_caller_dir:-}" ] && SCRIPT_DIR="$_find_replace_exec_caller_dir"
[ -n "${_find_replace_exec_caller_this:-}" ] && THIS_FILE="$_find_replace_exec_caller_this"
unset SCRIPT_NAME _find_replace_exec_caller_this _find_replace_exec_caller_dir || true
find_replace "$@"
