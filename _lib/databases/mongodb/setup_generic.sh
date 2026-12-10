#!/bin/sh
# ## Overview
# Generic setup module for mongodb.
# 
# ## Usage
# Execute this script to perform generic initialization steps for mongodb.

set -feu; _mg_sg_caller_this="${THIS_FILE:-}"; _mg_sg_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_mg_sg_caller_dir:-}" ] && SCRIPT_DIR="${_mg_sg_caller_dir}"; [ -n "${_mg_sg_caller_this:-}" ] && THIS_FILE="${_mg_sg_caller_this}"
    unset SCRIPT_NAME _mg_sg_caller_this _mg_sg_caller_dir || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
unset SCRIPT_NAME || true
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export DIR="${SCRIPT_DIR}"

_mg_self_this="${THIS_FILE}"; _mg_self_dir="${SCRIPT_DIR}"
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
unset SCRIPT_NAME || true
THIS_FILE="${_mg_self_this}"; SCRIPT_DIR="${_mg_self_dir}"; export DIR="${SCRIPT_DIR}"
unset _mg_self_this _mg_self_dir || true

MONGODB_INSTALL_METHOD="$(libscript_resolve_install_method "MONGODB")"
ACTION="${ACTION:-install}"
VERSION="${MONGODB_VERSION:-latest}"

# ## resolve_exact_version
# Resolves semantic version aliases (such as 'latest' or 'lts') to a concrete release version.
resolve_exact_version() {
  if [ "${VERSION:-}" = "latest" ] || [ "${VERSION:-}" = "lts" ] || [ "${VERSION:-}" = "stable" ]; then
    _latest=$("${LIBSCRIPT_ROOT_DIR}/libscript.sh" ls-remote mongodb 2>/dev/null | tail -n 1)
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
    libscript_handle_generic_action "mongodb" "$ACTION" "$VERSION" "${MONGODB_INSTALL_METHOD}"
    ;;
  ls-remote)
    if [ -n "${MONGODB_RELEASES_URL:-}" ]; then
      libscript_fetch_stdout "${MONGODB_RELEASES_URL}" | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+' | libscript_sort_versions | uniq || printf '%s\n' 'No versions found'
    else
      git ls-remote --tags 'https://github.com/mongodb/mongo' 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | libscript_sort_versions | uniq || printf '%s\n' 'No versions found'
    fi
    ;;
  use)
    libscript_handle_generic_action "mongodb" "$ACTION" "$VERSION" "${MONGODB_INSTALL_METHOD}"
    ;;
  download)
    if [ "$MONGODB_INSTALL_METHOD" = 'libscript_native' ]; then
      log_info "Downloading mongodb ${VERSION} to ${DOWNLOAD_DIR:-/tmp/libscript_downloads}/mongodb..."
      mkdir -p "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/mongodb"
      if [ -n "${MONGODB_DOWNLOAD_URL:-}" ]; then
        libscript_download "${MONGODB_DOWNLOAD_URL:-}" "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/mongodb/mongodb-${VERSION}.tar.gz"
      else
        log_warn "MONGODB_DOWNLOAD_URL is not defined for mongodb ${VERSION}."
      fi
    fi
    ;;
  install)
    if [ "$MONGODB_INSTALL_METHOD" = 'system' ]; then
      if [ -f '/etc/alpine-release' ]; then
        log_info 'MongoDB is not officially supported on Alpine. Skipping system install.'
      else
        libscript_depends 'mongodb'
      fi
    else
      # libscript_native implementation
      resolve_exact_version
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/mongodb/${EXACT_VERSION}"
      if [ ! -d "${TARGET_DIR}" ]; then
        log_info "Installing mongodb ${VERSION} natively to ${TARGET_DIR}..."
        mkdir -p "${TARGET_DIR}/bin"
        if (set +f; set -- "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/mongodb/"*"${VERSION}"*; [ -f "${1:-}" ]); then
          log_info 'Extracting from cache...'
          cache_file=$(find "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/mongodb/" -maxdepth 1 -type f -name "*${VERSION}*" 2>/dev/null | head -n 1 || true)
          if [ -n "$cache_file" ]; then
            if case "$cache_file" in *.tar.gz|*.tgz) true;; *) false;; esac; then
              tar -xzf "$cache_file" -C "${TARGET_DIR}" --strip-components=1 || true
            elif case "$cache_file" in *.zip) true;; *) false;; esac; then
              unzip -q -o "$cache_file" -d "${TARGET_DIR}" || true
            else
              cp "$cache_file" "${TARGET_DIR}/bin/mongodb" || true
              chmod +x "${TARGET_DIR}/bin/mongodb" || true
            fi
          fi
        else
          if [ -n "${MONGODB_DOWNLOAD_URL:-}" ]; then
            TEMP_FILE=$(mktemp)
            libscript_download "${MONGODB_DOWNLOAD_URL:-}" "${TEMP_FILE}"
            if case "${MONGODB_DOWNLOAD_URL:-}" in *.tar.gz|*.tgz) true;; *) false;; esac; then
              tar -xzf "${TEMP_FILE}" -C "${TARGET_DIR}" --strip-components=1 || true
            elif case "${MONGODB_DOWNLOAD_URL:-}" in *.zip) true;; *) false;; esac; then
              unzip -q -o "${TEMP_FILE}" -d "${TARGET_DIR}" || true
            else
              cp "${TEMP_FILE}" "${TARGET_DIR}/bin/mongodb" || true
              chmod +x "${TARGET_DIR}/bin/mongodb" || true
            fi
            rm -f "${TEMP_FILE}"
          else
            if [ "${TARGET_OS:-${UNAME_LOWER:-}}" = "freebsd" ]; then
              log_info 'Installing MongoDB on FreeBSD via pkg (mongodb70/mongodb80)...'
              libscript_depends 'mongodb80' 2>/dev/null || libscript_depends 'mongodb70' 2>/dev/null || true
              if command -v mongod >/dev/null 2>&1; then
                ln -sf "$(command -v mongod)" "${TARGET_DIR}/bin/mongod"
              fi
            elif [ "${TARGET_OS:-${UNAME_LOWER:-}}" = "sunos" ] || [ -f "/etc/alpine-release" ] || [ "${LIBSCRIPT_TARGET_LIBC:-}" = "musl" ]; then
              log_info 'Upstream SSPL MongoDB binary unavailable on target OS/libc; delegating to wire-compatible FerretDB + PostgreSQL...'
              STACK='' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install postgres latest || true
              STACK='' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install ferretdb latest || true
            elif [ "${TARGET_OS:-${UNAME_LOWER:-}}" = "darwin" ]; then
              libscript_depends 'mongodb-community' 2>/dev/null || log_warn 'Set MONGODB_DOWNLOAD_URL for macOS native tarball.'
            else
              log_info "No download URL provided for mongodb ${VERSION}. Using Linux glibc tarball..."
              libscript_depends 'curl' 'tar'
              MONGO_ARCH='x86_64'
              if [ "${ARCH:-}" = "aarch64" ] || [ "${ARCH:-}" = "arm64" ]; then
                MONGO_ARCH='aarch64'
              fi
              TEMP_FILE=$(mktemp)
              libscript_download "https://fastdl.mongodb.org/linux/mongodb-linux-${MONGO_ARCH}-ubuntu2404-8.0.32.tgz" "${TEMP_FILE}"
              tar -xzf "${TEMP_FILE}" -C "${TARGET_DIR}/bin" --strip-components=2 || true
              rm -f "${TEMP_FILE}"
            fi
          fi
        fi
      else
        log_info "mongodb ${VERSION} is already installed."
      fi
      libscript_symlink_alias "mongodb" "latest" "${EXACT_VERSION}"
      libscript_symlink_alias "mongodb" "default" "${EXACT_VERSION}"
      if [ "$VERSION" != "latest" ] && [ "$VERSION" != "default" ]; then
        libscript_symlink_alias "mongodb" "$VERSION" "${EXACT_VERSION}"
      fi
    fi
    ;;
  start|stop|restart|status|health|logs|up|down|install-service|uninstall-service|uninstall)
    libscript_handle_generic_action 'mongodb' "$ACTION" "$VERSION" "${MONGODB_INSTALL_METHOD}" '' '' '' "$@"
    ;;
esac

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_mg_sg_caller_dir:-}" ] && SCRIPT_DIR="${_mg_sg_caller_dir}"
[ -n "${_mg_sg_caller_this:-}" ] && THIS_FILE="${_mg_sg_caller_this}"
unset SCRIPT_NAME _mg_sg_caller_this _mg_sg_caller_dir || true
