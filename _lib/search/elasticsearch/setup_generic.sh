#!/bin/sh
# ## Overview
# Generic setup module for Elasticsearch search engine.
# 
# ## Usage
# Performs cross-platform installation and management for Elasticsearch.

set -feu; _es_sg_caller_this="${THIS_FILE:-}"; _es_sg_caller_dir="${SCRIPT_DIR:-}"; _es_sg_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _es_sg_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _es_sg_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _es_sg_was_sourced=1
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    [ -n "${_es_sg_caller_dir:-}" ] && SCRIPT_DIR="${_es_sg_caller_dir}"; [ -n "${_es_sg_caller_this:-}" ] && THIS_FILE="${_es_sg_caller_this}"
    unset SCRIPT_NAME _es_sg_caller_this _es_sg_caller_dir _es_sg_was_sourced || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
unset SCRIPT_NAME || true
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export DIR="${SCRIPT_DIR}"

_es_self_this="${THIS_FILE}"; _es_self_dir="${SCRIPT_DIR}"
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
THIS_FILE="${_es_self_this}"; SCRIPT_DIR="${_es_self_dir}"; export DIR="${SCRIPT_DIR}"
unset _es_self_this _es_self_dir || true

ELASTICSEARCH_INSTALL_METHOD="$(libscript_resolve_install_method "ELASTICSEARCH")"
ACTION="${ACTION:-install}"
VERSION="${ELASTICSEARCH_VERSION:-7.17.21}"

_es_rc=0
case "$ACTION" in
  ls)
    if command -v elasticsearch >/dev/null 2>&1; then
      elasticsearch --version
    else
      printf 'elasticsearch not installed\n'
    fi
    ;;
  ls-remote)
    printf '7.17.21\n8.13.0\n'
    ;;
  install)
    if [ -x "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/elasticsearch/${VERSION:-latest}/bin/elasticsearch" ]; then
      log_info "elasticsearch ${VERSION:-latest} is already installed."
    else
      log_info "Installing Elasticsearch (${VERSION}) via ${ELASTICSEARCH_INSTALL_METHOD}..."
      if command -v elasticsearch >/dev/null 2>&1; then
        log_info 'elasticsearch is already available on the system.'
      elif [ "${UNAME_LOWER}" = 'freebsd' ]; then
        libscript_depends 'elasticsearch8' || libscript_depends 'textproc/elasticsearch8' || libscript_depends 'textproc/elasticsearch7' || true
      else
        TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/elasticsearch/${VERSION}"
        if [ ! -f "${TARGET_DIR}/bin/elasticsearch" ]; then
          mkdir -p "${TARGET_DIR}"
          OS_NAME='linux'
          [ "${UNAME_LOWER}" = 'darwin' ] && OS_NAME='darwin'
          ARCH_NAME='x86_64'
          if [ "${ARCH:-}" = 'aarch64' ] || [ "${ARCH:-}" = 'arm64' ]; then ARCH_NAME='aarch64'; fi
          TAR_URL="https://artifacts.elastic.co/downloads/elasticsearch/elasticsearch-${VERSION}-${OS_NAME}-${ARCH_NAME}.tar.gz"
          TEMP_TAR=$(mktemp)
          if libscript_download "${TAR_URL}" "${TEMP_TAR}" 2>/dev/null; then
            tar -xzf "${TEMP_TAR}" -C "${TARGET_DIR}" --strip-components=1 || true
            rm -f "${TEMP_TAR}"
          else
            rm -f "${TEMP_TAR}"
            log_info 'Downloading generic Elasticsearch tarball...'
            libscript_depends 'languages/java' || true
          fi
        fi
      fi
    fi
    ;;
  start|stop|restart|status|health|logs|up|down)
    _es_self_this="${THIS_FILE}"; _es_self_dir="${SCRIPT_DIR}"
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/service.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}"
    unset SCRIPT_NAME || true
    THIS_FILE="${_es_self_this}"; SCRIPT_DIR="${_es_self_dir}"
    unset _es_self_this _es_self_dir || true
    service_name="${LIBSCRIPT_SERVICE_NAME:-elasticsearch}"
    libscript_service "$ACTION" "$service_name" "$@" || _es_rc=$?
    ;;
  uninstall)
    log_info 'Uninstalling Elasticsearch...'
    rm -rf "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/elasticsearch/${VERSION}"
    ;;
  test)
    if command -v elasticsearch >/dev/null 2>&1; then
      elasticsearch --version
    elif [ -x "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/elasticsearch/${VERSION}/bin/elasticsearch" ]; then
      "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/elasticsearch/${VERSION}/bin/elasticsearch" --version
    else
      printf 'elasticsearch binary not found\n' >&2
      _es_rc=1
    fi
    ;;
esac

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_es_sg_caller_dir:-}" ] && SCRIPT_DIR="${_es_sg_caller_dir}"
[ -n "${_es_sg_caller_this:-}" ] && THIS_FILE="${_es_sg_caller_this}"
unset SCRIPT_NAME _es_sg_caller_this _es_sg_caller_dir || true
if [ "${_es_rc}" -ne 0 ]; then
  if [ "${_es_sg_was_sourced}" = '1' ]; then
    unset _es_sg_was_sourced || true
    return "${_es_rc}"
  fi
  unset _es_sg_was_sourced || true
  exit "${_es_rc}"
fi
unset _es_rc _es_sg_was_sourced || true
