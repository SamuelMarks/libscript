#!/bin/sh
# ## Overview
# Generic setup module for Uvicorn ASGI server.
# 
# ## Usage
# Execute this script to install, manage, and execute Uvicorn.

set -feu; _uv_sg_caller_this="${THIS_FILE:-}"; _uv_sg_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_uv_sg_caller_dir:-}" ] && SCRIPT_DIR="${_uv_sg_caller_dir}"; [ -n "${_uv_sg_caller_this:-}" ] && THIS_FILE="${_uv_sg_caller_this}"
    unset SCRIPT_NAME _uv_sg_caller_this _uv_sg_caller_dir || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
unset SCRIPT_NAME || true
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export DIR="${SCRIPT_DIR}"

_uv_self_this="${THIS_FILE}"; _uv_self_dir="${SCRIPT_DIR}"
if [ -f "${LIBSCRIPT_ROOT_DIR}/env.sh" ]; then
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/env.sh'
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
fi

for LIB in "engine/common/pkg_mgr.sh" "engine/common/os_info.sh" "engine/common/versioning.sh" "engine/common/python_env.sh"; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME || true
THIS_FILE="${_uv_self_this}"; SCRIPT_DIR="${_uv_self_dir}"; export DIR="${SCRIPT_DIR}"
unset _uv_self_this _uv_self_dir || true

UVICORN_INSTALL_METHOD="$(libscript_resolve_install_method "UVICORN")"
ACTION="${ACTION:-install}"
export VERSION="${UVICORN_VERSION:-latest}"

_uv_rc=0
case "$ACTION" in
  ls)
    if command -v uvicorn >/dev/null 2>&1; then
      uvicorn --version
    else
      printf 'uvicorn not installed\n'
    fi
    ;;
  install)
    _uv_target="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/uvicorn/${VERSION:-latest}"
    if [ -x "${_uv_target}/bin/uvicorn" ]; then
      log_info "uvicorn ${VERSION:-latest} is already installed."
    else
      log_info "Installing Uvicorn ASGI server via ${UVICORN_INSTALL_METHOD}..."
      if command -v uvicorn >/dev/null 2>&1; then
        log_info 'uvicorn is already available on the system.'
        mkdir -p "${_uv_target}/bin"
        ln -sf "$(command -v uvicorn)" "${_uv_target}/bin/uvicorn"
      elif [ "${UNAME:-}" = 'FreeBSD' ]; then
        libscript_depends 'uvicorn'
      else
        libscript_python_ensure_runtime
        mkdir -p "${_uv_target}"
        libscript_python_venv "${_uv_target}"
        if command -v uv >/dev/null 2>&1; then
          uv pip install --python "${_uv_target}/bin/python" uvicorn 2>/dev/null || "${_uv_target}/bin/pip" install uvicorn
        else
          "${_uv_target}/bin/pip" install uvicorn
        fi
        if [ -x "${_uv_target}/bin/uvicorn" ]; then
          priv ln -sf "${_uv_target}/bin/uvicorn" /usr/local/bin/uvicorn 2>/dev/null || true
        fi
      fi
      libscript_symlink_alias 'uvicorn' 'default' "${VERSION:-latest}" 2>/dev/null || true
      libscript_symlink_alias 'uvicorn' 'latest' "${VERSION:-latest}" 2>/dev/null || true
    fi
    ;;
  uninstall)
    log_info 'Uninstalling Uvicorn...'
    if command -v uv >/dev/null 2>&1; then uv tool uninstall uvicorn 2>/dev/null || true; fi
    if command -v pipx >/dev/null 2>&1; then pipx uninstall uvicorn 2>/dev/null || true; fi
    if command -v pip3 >/dev/null 2>&1; then pip3 uninstall -y uvicorn 2>/dev/null || true; fi
    ;;
  test)
    if command -v uvicorn >/dev/null 2>&1; then
      uvicorn --version
    else
      printf 'uvicorn not found in PATH\n' >&2
      _uv_rc=1
    fi
    ;;
esac

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_uv_sg_caller_dir:-}" ] && SCRIPT_DIR="${_uv_sg_caller_dir}"
[ -n "${_uv_sg_caller_this:-}" ] && THIS_FILE="${_uv_sg_caller_this}"
unset SCRIPT_NAME _uv_sg_caller_this _uv_sg_caller_dir || true
if [ "${_uv_rc}" -ne 0 ]; then
  unset _uv_rc || true
  if (return 0 2>/dev/null); then return 1; else exit 1; fi
fi
unset _uv_rc || true
