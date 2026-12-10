#!/bin/sh
# ## Overview
# Generic setup module for rabbitmq.
# 
# ## Usage
# Execute this script to perform generic initialization steps for rabbitmq.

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

RABBITMQ_INSTALL_METHOD="$(libscript_resolve_install_method "RABBITMQ")"
ACTION="${ACTION:-install}"
VERSION="${RABBITMQ_VERSION:-latest}"

# ## resolve_exact_version
# Resolves semantic version aliases (such as 'latest' or 'lts') to a concrete release version.
resolve_exact_version() {
  if [ "${VERSION:-}" = "latest" ] || [ "${VERSION:-}" = "lts" ] || [ "${VERSION:-}" = "stable" ]; then
    _latest=$("${LIBSCRIPT_ROOT_DIR}/libscript.sh" ls-remote rabbitmq 2>/dev/null | tail -n 1)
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
    libscript_handle_generic_action "rabbitmq" "$ACTION" "$VERSION" "${RABBITMQ_INSTALL_METHOD}"
    ;;
  ls-remote)
    if [ -n "${RABBITMQ_RELEASES_URL:-}" ]; then
      libscript_fetch_stdout "${RABBITMQ_RELEASES_URL}" | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+' | libscript_sort_versions | uniq || printf '%s\n' "No versions found"
    else
    git ls-remote --tags "https://github.com/rabbitmq/rabbitmq-server" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | libscript_sort_versions | uniq || printf '%s\n' "No versions found"
    fi
    exit 0
    ;;
  use)
    libscript_handle_generic_action "rabbitmq" "$ACTION" "$VERSION" "${RABBITMQ_INSTALL_METHOD}"
    ;;
  download)
    if [ "$RABBITMQ_INSTALL_METHOD" = "libscript_native" ]; then
      log_info "Downloading rabbitmq ${VERSION} to ${DOWNLOAD_DIR:-/tmp/libscript_downloads}/rabbitmq..."
      mkdir -p "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/rabbitmq"
      if [ -n "${RABBITMQ_DOWNLOAD_URL:-}" ]; then
        libscript_download "${RABBITMQ_DOWNLOAD_URL:-}" "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/rabbitmq/rabbitmq-${VERSION}.tar.gz"
      else
        log_warn "RABBITMQ_DOWNLOAD_URL is not defined for rabbitmq ${VERSION}."
      fi
    fi
    exit 0
    ;;
  install)
    if [ "$RABBITMQ_INSTALL_METHOD" = "system" ]; then
      libscript_depends 'rabbitmq-server'
    else
      # libscript_native implementation
      resolve_exact_version
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/rabbitmq/${EXACT_VERSION}"
      if [ ! -d "${TARGET_DIR}" ]; then
        log_info "Installing rabbitmq ${VERSION} natively to ${TARGET_DIR}..."
        mkdir -p "${TARGET_DIR}/bin"
        if (set +f; set -- "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/rabbitmq/"*"${VERSION}"*; [ -f "${1:-}" ]); then
          log_info 'Extracting from cache...'
          cache_file=$(find "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/rabbitmq/" -maxdepth 1 -type f -name "*${VERSION}*" 2>/dev/null | head -n 1 || true)
          if [ -n "$cache_file" ]; then
            if case "$cache_file" in *.tar.gz|*.tgz) true;; *) false;; esac; then
              tar -xzf "$cache_file" -C "${TARGET_DIR}" --strip-components=1 || true
            elif case "$cache_file" in *.zip) true;; *) false;; esac; then
              unzip -q -o "$cache_file" -d "${TARGET_DIR}" || true
            else
              cp "$cache_file" "${TARGET_DIR}/bin/rabbitmq" || true
              chmod +x "${TARGET_DIR}/bin/rabbitmq" || true
            fi
          fi
        else
          if [ -n "${RABBITMQ_DOWNLOAD_URL:-}" ]; then
            TEMP_FILE=$(mktemp)
            libscript_download "${RABBITMQ_DOWNLOAD_URL:-}" "${TEMP_FILE}"
            if case "${RABBITMQ_DOWNLOAD_URL:-}" in *.tar.gz|*.tgz) true;; *) false;; esac; then
              tar -xzf "${TEMP_FILE}" -C "${TARGET_DIR}" --strip-components=1 || true
            elif case "${RABBITMQ_DOWNLOAD_URL:-}" in *.zip) true;; *) false;; esac; then
              unzip -q -o "${TEMP_FILE}" -d "${TARGET_DIR}" || true
            else
              cp "${TEMP_FILE}" "${TARGET_DIR}/bin/rabbitmq" || true
              chmod +x "${TARGET_DIR}/bin/rabbitmq" || true
            fi
            rm -f "${TEMP_FILE}"
          else
            if [ "$UNAME_LOWER" = "linux" ]; then
              log_info 'Configuring RabbitMQ repository for Linux...'
              if [ -x "/usr/bin/dnf" ] || [ -x "/usr/bin/yum" ]; then
                libscript_fetch_stdout "https://packagecloud.io/install/repositories/rabbitmq/erlang/script.rpm.sh" | priv sh 2>/dev/null || true
                libscript_fetch_stdout "https://packagecloud.io/install/repositories/rabbitmq/rabbitmq-server/script.rpm.sh" | priv sh 2>/dev/null || true
                libscript_depends 'rabbitmq-server'
              else
                libscript_depends 'rabbitmq-server'
              fi
              if command -v rabbitmqctl >/dev/null 2>&1; then
                ln -sf "$(command -v rabbitmqctl)" "${TARGET_DIR}/bin/rabbitmqctl" 2>/dev/null || true
              fi
            elif [ "$UNAME_LOWER" = "freebsd" ] && [ -n "${PKG_MGR:-}" ]; then
              log_info 'Falling back to system package manager for rabbitmq...'
              libscript_depends 'rabbitmq'
            else
              log_warn "No download URL provided for rabbitmq ${VERSION}."
            fi
          fi
        fi
      else
        log_info "rabbitmq ${VERSION} is already installed."
      fi
      libscript_symlink_alias "rabbitmq" "$VERSION" "${EXACT_VERSION}"
    fi
    ;;
  start|stop|restart|status|health|logs|up|down|install-service|uninstall-service|uninstall)
    libscript_handle_generic_action "rabbitmq" "$ACTION" "$VERSION" "${RABBITMQ_INSTALL_METHOD}" "" "" "" "$@"
    ;;
esac
