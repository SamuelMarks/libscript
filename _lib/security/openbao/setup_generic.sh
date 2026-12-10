#!/bin/sh
# ## Overview
# Generic setup module for openbao.
# 
# ## Usage
# Execute this script to perform generic initialization steps for openbao.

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
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export DIR="${SCRIPT_DIR}"

if [ -f "${LIBSCRIPT_ROOT_DIR}/env.sh" ]; then
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/env.sh'
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
fi

for LIB in "engine/common/pkg_mgr.sh" "engine/common/os_info.sh" "engine/common/versioning.sh"; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done

OPENBAO_INSTALL_METHOD="$(libscript_resolve_install_method "OPENBAO")"
ACTION="${ACTION:-install}"
VERSION="${OPENBAO_VERSION:-latest}"

# ## resolve_exact_version
# Resolves semantic version aliases (such as 'latest' or 'lts') to a concrete release version.
resolve_exact_version() {
  if [ "${VERSION:-}" = "latest" ] || [ "${VERSION:-}" = "lts" ] || [ "${VERSION:-}" = "stable" ]; then
    _latest=$("${LIBSCRIPT_ROOT_DIR}/libscript.sh" ls-remote openbao 2>/dev/null | tail -n 1)
    if [ -n "$_latest" ] && [ "$_latest" != "No versions found" ] && [ "$_latest" != "ls-remote not fully implemented natively yet." ]; then
      EXACT_VERSION="$_latest"
    else
      EXACT_VERSION="${VERSION:-latest}"
    fi
  else
    EXACT_VERSION="${VERSION:-latest}"
  fi
}

case "$ACTION" in
  ls)
    libscript_handle_generic_action "openbao" "$ACTION" "$VERSION" "${OPENBAO_INSTALL_METHOD}"
    ;;
  ls-remote)
    if [ -n "${OPENBAO_RELEASES_URL:-}" ]; then
      libscript_fetch_stdout "${OPENBAO_RELEASES_URL}" | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+' | libscript_sort_versions | uniq || printf '%s\n' "No versions found"
    else
    git ls-remote --tags "https://github.com/openbao/openbao" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | libscript_sort_versions | uniq || printf '%s\n' "No versions found"
    fi
    exit 0
    ;;
  use)
    if [ "$OPENBAO_INSTALL_METHOD" = "system" ]; then
      printf '%s\n' 'System packages do not support use here.'
    else
      resolve_exact_version
      libscript_symlink_alias "openbao" "default" "${EXACT_VERSION}"
      
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/openbao/${EXACT_VERSION}"
      if [ ! -d "$TARGET_DIR" ]; then
        log_info "openbao ${EXACT_VERSION} is not installed. Installing it now..."
        unset SCRIPT_NAME || true
        ACTION="install" sh "$DIR/setup.sh" install "$PACKAGE_NAME" "" || exit 1
      fi

      libscript_symlink_alias "openbao" "default" "${EXACT_VERSION}"
      log_info "Set default openbao version to ${EXACT_VERSION}."
      log_info 'To apply to the current shell, run:'
      log_info "  . \"${DIR}/env.sh\" # or: . \$(\"${LIBSCRIPT_ROOT_DIR}/libscript.sh\" env openbao \"$VERSION\")"
    fi
    exit 0
    ;;
  download)
    if [ "$OPENBAO_INSTALL_METHOD" = "libscript_native" ]; then
      log_info "Downloading openbao ${VERSION} to ${DOWNLOAD_DIR:-/tmp/libscript_downloads}/openbao..."
      mkdir -p "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/openbao"
      if [ -n "${OPENBAO_DOWNLOAD_URL:-}" ]; then
        libscript_download "${OPENBAO_DOWNLOAD_URL:-}" "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/openbao/openbao-${VERSION}.tar.gz"
      else
        log_warn "OPENBAO_DOWNLOAD_URL is not defined for openbao ${VERSION}."
      fi
    fi
    exit 0
    ;;
  install)
    if [ "$OPENBAO_INSTALL_METHOD" = "system" ]; then
      if ! libscript_depends "openbao"; then
        log_info 'System package manager does not have openbao. Falling back to native...'
        OPENBAO_INSTALL_METHOD='libscript_native'
      fi
    fi
    if [ "$OPENBAO_INSTALL_METHOD" = "libscript_native" ]; then
      # libscript_native implementation
      resolve_exact_version
      if [ "${EXACT_VERSION}" = "latest" ]; then
         EXACT_VERSION=$(libscript_fetch_stdout "https://api.github.com/repos/openbao/openbao/releases/latest" | grep -oE "\"tag_name\": *\"v[^\"]+\"" | sed -E "s/.*\"v([^\"]+)\".*/\1/" | head -n 1)
         if [ -z "$EXACT_VERSION" ]; then EXACT_VERSION="2.1.0"; fi
      fi
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/openbao/${EXACT_VERSION}"
      if [ ! -d "${TARGET_DIR}" ]; then
        log_info "Installing openbao ${VERSION} natively to ${TARGET_DIR}..."
        mkdir -p "${TARGET_DIR}/bin"
        if [ "${UNAME:-}" = "FreeBSD" ]; then
          libscript_depends 'openbao'
          if command -v bao >/dev/null 2>&1; then
            ln -sf "$(command -v bao)" "${TARGET_DIR}/bin/bao"
          fi
        else
          OS="${UNAME_LOWER:-linux}"
          if [ "${ARCH:-}" = "x86_64" ]; then ARCH="amd64"; elif [ "${ARCH:-}" = "aarch64" ] || [ "${ARCH:-}" = "arm64" ]; then ARCH="arm64"; fi
          URL="https://github.com/openbao/openbao/releases/download/v${EXACT_VERSION}/openbao_${EXACT_VERSION}_${OS}_${ARCH}.tar.gz"
          TEMP_FILE=$(mktemp)
          libscript_depends 'curl'
          libscript_depends 'tar'
          libscript_download "$URL" "$TEMP_FILE.tar.gz"
          tar -xzf "$TEMP_FILE.tar.gz" -C "${TARGET_DIR}/bin" "bao" || cp "$TEMP_FILE.tar.gz" "${TARGET_DIR}/bin/bao"
          chmod +x "${TARGET_DIR}/bin/bao"
          rm -f "$TEMP_FILE.tar.gz"
        fi
      else
        log_info "openbao ${VERSION} is already installed."
      fi
      libscript_symlink_alias "openbao" "$VERSION" "${EXACT_VERSION}"
    fi
    ;;
  start|stop|restart|status|health|logs|up|down|install-service|uninstall-service|uninstall)
    libscript_handle_generic_action "openbao" "$ACTION" "$VERSION" "${OPENBAO_INSTALL_METHOD}" "" "" "" "$@"
    ;;
esac
