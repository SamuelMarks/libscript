#!/bin/sh
# ## Overview
# Generic setup module for Node.js.
#
# ## Usage
# Installs Node.js natively by downloading release tarballs from nodejs.org with reuse-else-create semantics.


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

NODEJS_VERSION_LTS='22'
NODEJS_VERSION="${NODEJS_VERSION:-lts}"
if [ "${NODEJS_VERSION}" = 'lts' ]; then
  NODEJS_VERSION="${NODEJS_VERSION_LTS}"
fi

NODEJS_INSTALL_METHOD="${NODEJS_INSTALL_METHOD:-libscript_native}"
ACTION="${ACTION:-install}"

# Parse offline and npm options
while [ $# -gt 0 ]; do
  case "$1" in
    --offline|-o) export LIBSCRIPT_OFFLINE=1; shift ;;
    --npm-cache=*) export NPM_CACHE="${1#*=}"; shift ;;
    --npm-cache) export NPM_CACHE="${2:-}"; shift 2 ;;
    --yarn-offline-mirror=*) export YARN_OFFLINE_MIRROR="${1#*=}"; shift ;;
    --yarn-offline-mirror) export YARN_OFFLINE_MIRROR="${2:-}"; shift 2 ;;
    *) shift ;;
  esac
done

if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ]; then
  export npm_config_offline=true
  export npm_config_prefer_offline=true
  _def_npm_cache="${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/npm"
  export NPM_CACHE="${NPM_CACHE:-$_def_npm_cache}"
  export npm_config_cache="${NPM_CACHE}"
  export YARN_OFFLINE_MIRROR="${YARN_OFFLINE_MIRROR:-$_def_npm_cache}"
  if command -v yarn >/dev/null 2>&1 && [ -d "$YARN_OFFLINE_MIRROR" ]; then
    yarn config set yarn-offline-mirror "$YARN_OFFLINE_MIRROR" 2>/dev/null || true
  fi
fi

# ## find_local_matching_nodejs
# Checks LIBSCRIPT_HOME/nodejs for an existing Node.js installation matching the requested major/minor prefix.
find_local_matching_nodejs() {
  _flm_req=$(printf '%s' "$NODEJS_VERSION" | sed -e 's/^v//' -e 's/\.x$//' -e 's/\.\*$//')
  _flm_base="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/nodejs"
  [ -d "$_flm_base" ] || return 1
  if [ -x "${_flm_base}/${NODEJS_VERSION}/bin/node" ]; then
    _flm_v=$("${_flm_base}/${NODEJS_VERSION}/bin/node" -v 2>/dev/null | sed 's/^v//' || true)
    if [ -n "$_flm_v" ]; then
      EXACT_VERSION="$_flm_v"
      return 0
    fi
  fi
  _flm_hit=""
  set +f
  for _flm_d in "$_flm_base"/v*; do
    [ -x "${_flm_d}/bin/node" ] || continue
    _flm_v=$("${_flm_d}/bin/node" -v 2>/dev/null | sed 's/^v//' || true)
    if [ "$_flm_req" = "latest" ] || [ "$_flm_req" = "lts" ] || [ "${_flm_v#"${_flm_req}".}" != "$_flm_v" ] || [ "$_flm_v" = "$_flm_req" ]; then
      _flm_hit="$_flm_v"
      break
    fi
  done
  set -f
  if [ -n "$_flm_hit" ]; then
    EXACT_VERSION="$_flm_hit"
    return 0
  fi
  return 1
}

# ## resolve_exact_version
# Resolves semantic version aliases (such as 'latest', 'lts', '20.x', or '22') to a concrete release version.
resolve_exact_version() {
  if [ "${FORCE_REINSTALL:-0}" != "1" ] && find_local_matching_nodejs; then
    NODEJS_BASE_URL="https://nodejs.org/dist/v${EXACT_VERSION}"
    return 0
  fi
  clean_version=$(printf '%s\n' "$NODEJS_VERSION" | sed -e 's/^v//' -e 's/\.x$//' -e 's/\.\*$//')
  if printf '%s\n' "${clean_version}" | grep -q '\.'; then
    EXACT_VERSION="${clean_version}"
    if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ]; then
      NODEJS_BASE_URL="file://${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/runtimes"
    else
      NODEJS_BASE_URL="https://nodejs.org/dist/v${clean_version}"
    fi
    return 0
  fi
  if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ]; then
    EXACT_VERSION='20.17.0'
    NODEJS_BASE_URL="file://${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/runtimes"
    return 0
  fi
  if [ "${clean_version}" = "latest" ] || [ "${clean_version}" = "lts" ]; then
    if [ "${clean_version}" = "latest" ]; then
      NODEJS_BASE_URL='https://nodejs.org/dist/latest'
    else
      NODEJS_BASE_URL='https://nodejs.org/dist/latest-v22.x'
    fi
    EXACT_VERSION=$(libscript_fetch_stdout "${NODEJS_BASE_URL}/SHASUMS256.txt" | head -n 1 | grep -o 'node-v[0-9\.]*-' | sed 's/node-v//' | sed 's/-//')
  elif ! printf '%s\n' "${clean_version}" | grep -q '\.'; then
    NODEJS_BASE_URL="https://nodejs.org/dist/latest-v${clean_version}.x"
    EXACT_VERSION=$(libscript_fetch_stdout "${NODEJS_BASE_URL}/SHASUMS256.txt" | head -n 1 | grep -o 'node-v[0-9\.]*-' | sed 's/node-v//' | sed 's/-//')
  else
    NODEJS_BASE_URL="https://nodejs.org/dist/v${clean_version}"
    EXACT_VERSION="${clean_version}"
  fi
}

case "$ACTION" in
  ls)
    if [ "$NODEJS_INSTALL_METHOD" = "system" ]; then
      node -v 2>/dev/null || true
    else
      ls -1 "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/nodejs/" 2>/dev/null || true
    fi
    exit 0
    ;;
  ls-remote)
    if [ "$NODEJS_INSTALL_METHOD" = "system" ]; then
      printf '%s\n' 'System package manager does not support ls-remote directly here.'
    else
      libscript_fetch_stdout "https://nodejs.org/dist/index.tab" | awk 'NR>1 {print $1}' | sed 's/^v//'
    fi
    exit 0
    ;;
  use)
    if [ "$NODEJS_INSTALL_METHOD" = "system" ]; then
      printf '%s\n' "Cannot 'use' specific version with system package manager."
    else
      resolve_exact_version
      libscript_symlink_alias "nodejs" "${NODEJS_VERSION}" "v${EXACT_VERSION}"
      libscript_symlink_alias "nodejs" "default" "v${EXACT_VERSION}"
      
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/nodejs/v${EXACT_VERSION}"
      if [ ! -d "$TARGET_DIR" ]; then
        log_info "nodejs v${EXACT_VERSION} is not installed. Installing it now..."
        unset SCRIPT_NAME || true
        ACTION="install" sh "$DIR/setup.sh" install "$PACKAGE_NAME" "" || exit 1
      fi

      libscript_symlink_alias "nodejs" "default" "v${EXACT_VERSION}"
      log_info "Set default nodejs version to v${EXACT_VERSION}."
      log_info 'To apply to the current shell, run:'
      log_info "  . \"${DIR}/env.sh\" # or: . \$(\"${LIBSCRIPT_ROOT_DIR}/libscript.sh\" env nodejs \"${NODEJS_VERSION}\")"
    fi
    exit 0
    ;;
  download)
    if [ "$NODEJS_INSTALL_METHOD" = "libscript_native" ]; then
      if [ "${FORCE_REINSTALL:-0}" != "1" ] && find_local_matching_nodejs; then
        log_info "[REUSE] Node.js ${NODEJS_VERSION} (v${EXACT_VERSION}) is already installed locally; skipping download."
        exit 0
      fi
      log_info "Downloading nodejs ${NODEJS_VERSION} to ${DOWNLOAD_DIR:-/tmp/libscript_downloads}/nodejs..."
      mkdir -p "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/nodejs"
      if [ -n "${NODEJS_DOWNLOAD_URL:-}" ]; then
        libscript_download "${NODEJS_DOWNLOAD_URL:-}" "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/nodejs/nodejs-${NODEJS_VERSION}.tar.gz"
      else
        log_warn "NODEJS_DOWNLOAD_URL is not defined for nodejs ${NODEJS_VERSION}."
      fi
    fi
    exit 0
    ;;
  install)
    if [ "${FORCE_REINSTALL:-0}" != "1" ] && find_local_matching_nodejs; then
      libscript_symlink_alias "nodejs" "${NODEJS_VERSION}" "v${EXACT_VERSION}"
      _node_major=$(printf '%s' "$EXACT_VERSION" | cut -d. -f1)
      [ -n "$_node_major" ] && libscript_symlink_alias "nodejs" "${_node_major}" "v${EXACT_VERSION}"
      [ -n "$_node_major" ] && libscript_symlink_alias "nodejs" "${_node_major}.x" "v${EXACT_VERSION}"
      libscript_symlink_alias "nodejs" "default" "v${EXACT_VERSION}"
      log_info "[REUSE] nodejs ${NODEJS_VERSION} (v${EXACT_VERSION}) is already installed."
      exit 0
    fi
    _nodejs_has_cache=0
    if [ -d "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/nodejs" ]; then
      set +f
      for _nc_f in "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/nodejs/node-v"*".tar.gz"; do
        if [ -f "$_nc_f" ]; then _nodejs_has_cache=1; break; fi
      done
      set -f
    fi
    if [ "$NODEJS_INSTALL_METHOD" = "system" ] || { [ "$_nodejs_has_cache" -eq 0 ] && { [ -f /etc/alpine-release ] || [ "${UNAME:-}" = "FreeBSD" ] || [ "${UNAME:-}" = "SunOS" ]; }; }; then
      libscript_depends 'nodejs' 'npm'
      if command -v node >/dev/null 2>&1; then
        _sys_node_ver=$(node -v 2>/dev/null | sed 's/^v//' || printf '%s' "${NODEJS_VERSION}")
        _sys_node_dir=$(libscript_get_version_dir "nodejs" "v${_sys_node_ver}")
        mkdir -p "${_sys_node_dir}/bin"
        ln -sf "$(command -v node)" "${_sys_node_dir}/bin/node"
        if command -v npm >/dev/null 2>&1; then
          ln -sf "$(command -v npm)" "${_sys_node_dir}/bin/npm"
        fi
        if command -v npx >/dev/null 2>&1; then
          ln -sf "$(command -v npx)" "${_sys_node_dir}/bin/npx"
        fi
        libscript_symlink_alias "nodejs" "${NODEJS_VERSION}" "v${_sys_node_ver}"
        _node_major=$(printf '%s' "$_sys_node_ver" | cut -d. -f1)
        [ -n "$_node_major" ] && libscript_symlink_alias "nodejs" "${_node_major}" "v${_sys_node_ver}"
        [ -n "$_node_major" ] && libscript_symlink_alias "nodejs" "${_node_major}.x" "v${_sys_node_ver}"
        libscript_symlink_alias "nodejs" "default" "v${_sys_node_ver}"
        libscript_symlink_alias "nodejs" "latest" "v${_sys_node_ver}"
      fi
    else
      resolve_exact_version
      libscript_depends 'curl' 'tar'
      NODE_DIR=$(libscript_get_version_dir "nodejs" "v${EXACT_VERSION}")
      export PATH="${NODE_DIR}/bin:${PATH}"
      
      if [ -x "${NODE_DIR}/bin/node" ]; then
        version=$("${NODE_DIR}/bin/node" --version)
        case "${version}" in
          v${EXACT_VERSION}*)
            libscript_symlink_alias "nodejs" "${NODEJS_VERSION}" "v${EXACT_VERSION}"
            libscript_symlink_alias "nodejs" "default" "v${EXACT_VERSION}"
            libscript_symlink_alias "nodejs" "latest" "v${EXACT_VERSION}"
            exit 0
            ;;
        esac
      fi

      os="${UNAME_LOWER:-linux}"
      case "${os}" in
        'darwin'*) os='darwin' ;;
        *) os='linux' ;;
      esac
      arch="${ARCH:-x86_64}"
      case "${arch}" in
        'x86_64') arch='x64' ;;
        'aarch64'|'arm64') arch='arm64' ;;
        *) ;;
      esac

      if [ ! -x "${NODE_DIR}/bin/node" ]; then
        mkdir -p "${NODE_DIR}"
        if [ -f "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/nodejs/node-v${EXACT_VERSION}-${os}-${arch}.tar.gz" ]; then
          log_info 'Extracting from cache...'
          tar -xzf "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/nodejs/node-v${EXACT_VERSION}-${os}-${arch}.tar.gz" -C "${NODE_DIR}" --strip-components=1
        else
          TARBALL=$(mktemp)
          if libscript_download "${NODEJS_BASE_URL}/node-v${EXACT_VERSION}-${os}-${arch}.tar.gz" "${TARBALL}"; then
            tar -xzf "${TARBALL}" -C "${NODE_DIR}" --strip-components=1 || true
            rm -f "${TARBALL}"
          else
            log_error "Download failed for node-v${EXACT_VERSION}-${os}-${arch}.tar.gz."
            rm -f "${TARBALL}"
            exit 1
          fi
        fi
      fi

      libscript_symlink_alias "nodejs" "${NODEJS_VERSION}" "v${EXACT_VERSION}"
      _node_major=$(printf '%s' "$EXACT_VERSION" | cut -d. -f1)
      [ -n "$_node_major" ] && libscript_symlink_alias "nodejs" "${_node_major}" "v${EXACT_VERSION}"
      [ -n "$_node_major" ] && libscript_symlink_alias "nodejs" "${_node_major}.x" "v${EXACT_VERSION}"
      libscript_symlink_alias "nodejs" "default" "v${EXACT_VERSION}"
      libscript_symlink_alias "nodejs" "latest" "v${EXACT_VERSION}"
      _node_owner="${SERVICE_USER:-${REMOTE_USER:-${SUDO_USER:-}}}"
      if [ -n "$_node_owner" ] && [ "$_node_owner" != "root" ]; then
        chmod 0755 "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}" "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/nodejs" 2>/dev/null || true
        chown -R "${_node_owner}:${SERVICE_GROUP:-${REMOTE_GROUP:-$_node_owner}}" "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/nodejs" 2>/dev/null || true
      fi
    fi
    ;;
  start|stop|restart|status|health|logs|up|down|install-service|uninstall-service|uninstall)
    libscript_handle_generic_action "nodejs" "$ACTION" "${NODEJS_VERSION:-latest}" "${NODEJS_INSTALL_METHOD}" "" "" "" "$@"
    ;;
esac
