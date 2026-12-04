#!/bin/sh
# ## Overview
# Provides uninstallation logic for components on Unix systems, honoring `install_receipt.json`
# to safely remove LibScript-installed `distro` packages while safeguarding pre-existing host packages.
# ## Usage
# Typically called internally by `uninstall.sh`.
set -feu
_ug_caller_this="${THIS_FILE:-}"; _ug_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "$_ug_caller_this" ] && THIS_FILE="$_ug_caller_this"
    [ -n "$_ug_caller_dir" ] && SCRIPT_DIR="$_ug_caller_dir"
    unset SCRIPT_NAME || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export DIR="${_ug_caller_dir:-${SCRIPT_DIR}}"
export LIBSCRIPT_ROOT_DIR

for _ug_lib in 'engine/common/log.sh' 'engine/common/pkg_mgr.sh' 'engine/common/versioning.sh' 'engine/common/variant_resolver.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_ug_lib}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME _ug_lib || true

COMPONENT_NAME="${PACKAGE_NAME:-$(basename "${DIR}")}"
COMPONENT_UPPER="$(printf '%s\n' "$COMPONENT_NAME" | tr '[:lower:]' '[:upper:]' | tr '-' '_')"
INSTALL_METHOD="$(printenv "${COMPONENT_UPPER}_INSTALL_METHOD" 2>/dev/null || true)"
: "${INSTALL_METHOD:=${LIBSCRIPT_DEFAULT_INSTALL_METHOD:-libscript_native}}"

_ug_rcpt=$(libscript_receipt_path "$COMPONENT_NAME")
_ug_rcpt_var=''
if [ -f "$_ug_rcpt" ]; then
  _ug_rcpt_var=$(libscript_read_receipt_field "$COMPONENT_NAME" 'variant' 2>/dev/null || true)
fi

if [ "$_ug_rcpt_var" = 'distro' ]; then
  _ug_pre=$(libscript_read_receipt_field "$COMPONENT_NAME" 'preexisting' 2>/dev/null || printf 'false')
  _ug_pm=$(libscript_read_receipt_field "$COMPONENT_NAME" 'pkg_mgr' 2>/dev/null || printf '')
  _ug_pkgs=$(libscript_read_receipt_field "$COMPONENT_NAME" 'native_packages' 2>/dev/null || printf '')
  if [ "$_ug_pre" = 'true' ]; then
    log_info "[SAFEGUARD] Preserving pre-existing host package(s) (${_ug_pkgs}) for ${COMPONENT_NAME}; removing LibScript receipt and shims only."
  else
    log_info "Uninstalling distro package(s) (${_ug_pkgs}) for ${COMPONENT_NAME} via ${_ug_pm}..."
    libscript_uninstall_distro_pkgs "$_ug_pm" "$_ug_pkgs"
  fi
  rm -rf "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/${COMPONENT_NAME}/distro" 2>/dev/null || true
  rm -f "$_ug_rcpt" 2>/dev/null || true
  libscript_cleanup_active_bin "${COMPONENT_NAME}"
elif [ "$INSTALL_METHOD" = "system" ]; then
  log_info "Uninstalling ${COMPONENT_NAME} via system package manager is skipped without an active distro receipt."
else
  if [ -n "${VERSION:-}" ]; then
    TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/${COMPONENT_NAME}/${VERSION}"
    if [ -L "$TARGET_DIR" ]; then
      EXACT_DIR=$(readlink "$TARGET_DIR")
      log_info "Removing alias ${VERSION} and its target ${EXACT_DIR}..."
      rm -f "$TARGET_DIR"
      if [ -n "$EXACT_DIR" ]; then
        case "$EXACT_DIR" in
          /*) rm -rf "$EXACT_DIR" ;;
          *) rm -rf "$(dirname "${TARGET_DIR:?}")/${EXACT_DIR:?}" ;;
        esac
      fi
    elif [ -d "$TARGET_DIR" ]; then
      log_info "Removing ${TARGET_DIR}..."
      rm -rf "$TARGET_DIR"
    else
      log_info "${COMPONENT_NAME} version ${VERSION} is not installed natively at ${TARGET_DIR}."
    fi
  else
    log_info "Removing all native installations of ${COMPONENT_NAME}..."
    rm -rf "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/${COMPONENT_NAME}"
    rm -f "$_ug_rcpt" 2>/dev/null || true
  fi
  libscript_cleanup_active_bin "${COMPONENT_NAME}"
fi

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_ug_caller_dir:-}" ] && SCRIPT_DIR="$_ug_caller_dir"
[ -n "${_ug_caller_this:-}" ] && THIS_FILE="$_ug_caller_this"
unset SCRIPT_NAME _ug_caller_this _ug_caller_dir || true
