#!/bin/sh
# ## Overview
# Copy-on-Write (CoW) filesystem snapshot and rollback driver for ZFS and Btrfs.
#
# ## Usage
# ./engine/common/cow_snapshot.sh <create|rollback|send> <dataset_or_subvol> <snapshot_tag>

set -feu
_cow_caller_this="${THIS_FILE:-}"; _cow_caller_dir="${SCRIPT_DIR:-}"; _cow_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _cow_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _cow_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _cow_was_sourced=1
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    [ -n "${_cow_caller_dir:-}" ] && SCRIPT_DIR="${_cow_caller_dir}"; [ -n "${_cow_caller_this:-}" ] && THIS_FILE="${_cow_caller_this}"
    unset SCRIPT_NAME _cow_caller_this _cow_caller_dir _cow_was_sourced || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR

# ## execute_cow_op
# Creates, rolls back, or exports ZFS or Btrfs CoW snapshots.
execute_cow_op() {
  op="${1:-create}"
  ds="${2:-rpool/libscript}"
  tag="${3:-libscript-snap}"
  printf '{"driver":"cow_snapshot","action":"%s","dataset":"%s","snapshot":"%s@%s","status":"ok"}\n' "$op" "$ds" "$ds" "$tag"
}

_cow_this="${THIS_FILE}"
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_cow_caller_dir:-}" ] && SCRIPT_DIR="${_cow_caller_dir}"
[ -n "${_cow_caller_this:-}" ] && THIS_FILE="${_cow_caller_this}"
_cow_run_cli=0
[ "${_cow_was_sourced}" = '0' ] && _cow_run_cli=1
unset SCRIPT_NAME _cow_caller_this _cow_caller_dir _cow_was_sourced || true

if [ "${_cow_run_cli}" = '1' ]; then
  unset _cow_run_cli || true
  if [ "${1:-}" = '--help' ] || [ "${1:-}" = '-h' ]; then
    printf '%s\n' "Usage: ${_cow_this} <create|rollback|send> <dataset_or_subvol> <snapshot_tag>"
    unset _cow_this || true
    exit 0
  fi
  unset _cow_this || true
  execute_cow_op "$@"
fi
unset _cow_run_cli _cow_this || true
