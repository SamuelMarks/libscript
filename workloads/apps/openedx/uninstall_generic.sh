#!/bin/sh
# ## Overview
# Generic uninstallation script for Open edX.
#
# ## Usage
# Execute this script to remove openedx and its configurations from the local system.

set -feu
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
    unset SCRIPT_NAME || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
unset SCRIPT_NAME || true

OPENEDX_INSTALL_DIR="${OPENEDX_INSTALL_DIR:-${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/openedx}"
if [ -f "${SCRIPT_DIR}/workers.sh" ]; then
  OPENEDX_INSTALL_DIR="${OPENEDX_INSTALL_DIR}" "${SCRIPT_DIR}/workers.sh" stop 2>/dev/null || true
fi
if [ -f "${SCRIPT_DIR}/service.sh" ]; then
  OPENEDX_INSTALL_DIR="${OPENEDX_INSTALL_DIR}" "${SCRIPT_DIR}/service.sh" stop 2>/dev/null || true
fi
rm -rf "${OPENEDX_INSTALL_DIR}"
