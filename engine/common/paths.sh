#!/bin/sh
# ## Overview
# Filesystem path resolution and canonicalization utilities for LibScript.
# ## Usage
# Sourced to locate libscript root, cache, and prefix directories.

set -feu
_paths_caller_this="${THIS_FILE:-}"; _paths_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "$_paths_caller_this" ] && THIS_FILE="$_paths_caller_this"
    [ -n "$_paths_caller_dir" ] && SCRIPT_DIR="$_paths_caller_dir"
    unset SCRIPT_NAME || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
# # LibScript Path Resolution Module
#
#
# ```sh
# . "$LIBSCRIPT_ROOT_DIR/engine/common/paths.sh"
# resolve_component_paths
# ```

# ## resolve_component_paths
# Computes standard installation, binary, configuration, and data paths for a component.
resolve_component_paths() {
  # Requirement: PACKAGE_NAME and LIBSCRIPT_ROOT_DIR must be set.
  if [ -z "${PACKAGE_NAME:-}" ]; then
    if [ -n "${_SCRIPT_DIR_NAME:-}" ]; then
      PACKAGE_NAME=$(basename "${_SCRIPT_DIR_NAME}")
    else
      PACKAGE_NAME=$(basename "$(pwd)")
    fi
  fi

  _pkg_dir_seg="$PACKAGE_NAME"
  if [ "${LIBSCRIPT_DOS_83:-0}" = '1' ] || [ "${IS_MSDOS:-0}" = '1' ] || [ "${TARGET_OS:-${LIBSCRIPT_TARGET_OS:-}}" = 'msdos' ]; then
    if [ "${LIBSCRIPT_DOS_83:-}" != '0' ]; then
      if type libscript_dos83_comp >/dev/null 2>&1; then
        _pkg_dir_seg=$(libscript_dos83_comp "$PACKAGE_NAME")
      elif [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/dos_83.sh" ]; then
        _pkg_dir_seg=$(STACK='' "${LIBSCRIPT_ROOT_DIR}/engine/common/dos_83.sh" comp "$PACKAGE_NAME" 2>/dev/null || printf '%s' "$PACKAGE_NAME")
      fi
    fi
  fi

  # 1. Base Cache & Download Directory
  # Default: <root>/cache/downloads/<package_name>
  _base_cache_dir="${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}"
  if [ -z "${LIBSCRIPT_DOWNLOAD_DIR:-}" ] && [ -n "${DOWNLOAD_DIR:-}" ]; then
    LIBSCRIPT_DOWNLOAD_DIR="$DOWNLOAD_DIR"
  fi
  : "${LIBSCRIPT_DOWNLOAD_DIR:=$_base_cache_dir/downloads}"
  DOWNLOAD_DIR="${DOWNLOAD_DIR:-$LIBSCRIPT_DOWNLOAD_DIR/$PACKAGE_NAME}"

  # 2. Local Data Directory (for binaries, etc.)
  # Default: /tmp/libscript_data/<package_name> (or via LIBSCRIPT_DATA_DIR)
  _global_data_dir="${LIBSCRIPT_DATA_DIR:-${TMPDIR:-/tmp}/libscript_data}"
  DATA_DIR="${DATA_DIR:-$_global_data_dir/$_pkg_dir_seg}"
  BIN_DIR="${BIN_DIR:-$DATA_DIR/bin}"

  # 3. Logs Directory
  # Default: /tmp/libscript_logs/<package_name> (or via LIBSCRIPT_LOG_DIR / legacy LIBSCRIPT_LOGS_DIR)
  _global_logs_dir="${LIBSCRIPT_LOG_DIR:-${LIBSCRIPT_LOGS_DIR:-${TMPDIR:-/tmp}/libscript_logs}}"
  LIBSCRIPT_LOG_DIR="$_global_logs_dir"
  LIBSCRIPT_LOGS_DIR="$_global_logs_dir"
  LOGS_DIR="${LOGS_DIR:-$_global_logs_dir/$_pkg_dir_seg}"

  export LIBSCRIPT_DOWNLOAD_DIR DOWNLOAD_DIR DATA_DIR BIN_DIR LIBSCRIPT_LOG_DIR LIBSCRIPT_LOGS_DIR LOGS_DIR

  # Ensure directories exist
  mkdir -p -- "$DOWNLOAD_DIR" "$DATA_DIR" "$BIN_DIR" "$LOGS_DIR"

  log_debug "Resolved paths for $PACKAGE_NAME:"
  log_debug "  DOWNLOAD_DIR: $DOWNLOAD_DIR"
  log_debug "  DATA_DIR:     $DATA_DIR"
  log_debug "  BIN_DIR:      $BIN_DIR"
  log_debug "  LOGS_DIR:     $LOGS_DIR"
}

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_paths_caller_dir:-}" ] && SCRIPT_DIR="$_paths_caller_dir"
[ -n "${_paths_caller_this:-}" ] && THIS_FILE="$_paths_caller_this"
unset SCRIPT_NAME _paths_caller_this _paths_caller_dir || true

