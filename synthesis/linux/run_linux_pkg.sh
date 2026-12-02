#!/bin/sh
# ## Overview
# Executes interactive (Debconf / whiptail) or headless (`--headless --agree-licenses`) installation
# of a `.deb`, `.rpm`, or `.apk` package on Linux hosts, or performs rootless dry-run extraction
# and preinstall guard verification on non-Linux hosts.
#
# ## Usage
# ./synthesis/linux/run_linux_pkg.sh <package.deb|package.rpm|package.apk> [--headless] [--agree-licenses] [--seed-file <path>] [--dry-run]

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
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

PKG_FILE=''
HEADLESS=0
AGREE_LIC=0
SEED_FILE=''
DRY_RUN=0

# ## show_help
# Displays CLI options for run_linux_pkg.sh.
show_help() {
  printf 'Usage: %s <package.deb|package.rpm|package.apk> [--headless] [--agree-licenses] [--seed-file <path>] [--dry-run]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --headless) HEADLESS=1; shift ;;
    --agree-licenses) AGREE_LIC=1; shift ;;
    --seed-file) SEED_FILE="$2"; shift 2 ;;
    --seed-file=*) SEED_FILE="${1#*=}"; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    *)
      [ -z "$PKG_FILE" ] && PKG_FILE="$1"
      shift
      ;;
  esac
done

if [ -z "$PKG_FILE" ] || [ ! -f "$PKG_FILE" ]; then
  printf '[ERROR] Valid package file (.deb, .rpm, .apk) is required.\n' >&2
  exit 1
fi

if [ "$DRY_RUN" -eq 1 ] || [ "$(id -u 2>/dev/null || printf '1')" != '0' ]; then
  "${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh" "$PKG_FILE"
  exit 0
fi

[ -n "$SEED_FILE" ] && [ -f "$SEED_FILE" ] && cp -f "$SEED_FILE" '/tmp/libscript_seed.env'
[ "$HEADLESS" -eq 1 ] && export DEBIAN_FRONTEND='noninteractive' COMMAND_LINE_INSTALL='1'
[ "$AGREE_LIC" -eq 1 ] && export AGREE_ALL_LICENSES='1'

case "$PKG_FILE" in
  *.deb)
    if command -v apt-get >/dev/null 2>&1; then
      apt-get install -y "$PKG_FILE"
    else
      dpkg -i "$PKG_FILE"
    fi
    ;;
  *.rpm)
    if command -v dnf >/dev/null 2>&1; then
      dnf install -y "$PKG_FILE"
    else
      rpm -Uvh --replacepkgs "$PKG_FILE"
    fi
    ;;
  *.apk)
    apk add --allow-untrusted "$PKG_FILE"
    ;;
  *)
    printf '[ERROR] Unsupported package extension: %s\n' "$PKG_FILE" >&2
    exit 1
    ;;
esac
