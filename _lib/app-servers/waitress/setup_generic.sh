#!/bin/sh
# ## Overview
# Generic setup module for Waitress WSGI server.
# 
# ## Usage
# Execute this script to install, manage, and execute Waitress.

set -feu; _wt_sg_caller_this="${THIS_FILE:-}"; _wt_sg_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_wt_sg_caller_dir:-}" ] && SCRIPT_DIR="${_wt_sg_caller_dir}"; [ -n "${_wt_sg_caller_this:-}" ] && THIS_FILE="${_wt_sg_caller_this}"
    unset SCRIPT_NAME _wt_sg_caller_this _wt_sg_caller_dir || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
unset SCRIPT_NAME || true
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export DIR="${SCRIPT_DIR}"

_wt_self_this="${THIS_FILE}"; _wt_self_dir="${SCRIPT_DIR}"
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
THIS_FILE="${_wt_self_this}"; SCRIPT_DIR="${_wt_self_dir}"; export DIR="${SCRIPT_DIR}"
unset _wt_self_this _wt_self_dir || true

WAITRESS_INSTALL_METHOD="$(libscript_resolve_install_method "WAITRESS")"
ACTION="${ACTION:-install}"
export VERSION="${WAITRESS_VERSION:-latest}"

_wt_rc=0
case "$ACTION" in
  ls)
    if command -v waitress-serve >/dev/null 2>&1; then
      printf 'waitress installed\n'
    else
      printf 'waitress not installed\n'
    fi
    ;;
  install)
    _wt_target="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/waitress/${VERSION:-latest}"
    if [ -x "${_wt_target}/bin/waitress-serve" ]; then
      log_info "waitress ${VERSION:-latest} is already installed."
    else
      log_info "Installing Waitress WSGI server via ${WAITRESS_INSTALL_METHOD}..."
      if command -v waitress-serve >/dev/null 2>&1; then
        log_info 'waitress is already available on the system.'
        mkdir -p "${_wt_target}/bin"
        ln -sf "$(command -v waitress-serve)" "${_wt_target}/bin/waitress-serve"
        ln -sf "$(command -v waitress-serve)" "${_wt_target}/bin/waitress"
      elif [ "${UNAME:-}" = 'FreeBSD' ]; then
        libscript_depends 'waitress'
      else
        libscript_python_ensure_runtime
        mkdir -p "${_wt_target}"
        libscript_python_venv "${_wt_target}"
        if command -v uv >/dev/null 2>&1; then
          uv pip install --python "${_wt_target}/bin/python" waitress 2>/dev/null || "${_wt_target}/bin/pip" install waitress
        else
          "${_wt_target}/bin/pip" install waitress
        fi
        if [ -x "${_wt_target}/bin/waitress-serve" ]; then
          ln -sf "${_wt_target}/bin/waitress-serve" "${_wt_target}/bin/waitress"
          priv ln -sf "${_wt_target}/bin/waitress-serve" /usr/local/bin/waitress-serve 2>/dev/null || true
        fi
      fi
      libscript_symlink_alias 'waitress' 'default' "${VERSION:-latest}" 2>/dev/null || true
      libscript_symlink_alias 'waitress' 'latest' "${VERSION:-latest}" 2>/dev/null || true
    fi
    ;;
  uninstall)
    log_info 'Uninstalling Waitress...'
    if command -v uv >/dev/null 2>&1; then uv tool uninstall waitress 2>/dev/null || true; fi
    if command -v pipx >/dev/null 2>&1; then pipx uninstall waitress 2>/dev/null || true; fi
    if command -v pip3 >/dev/null 2>&1; then pip3 uninstall -y waitress 2>/dev/null || true; fi
    ;;
  test)
    if command -v waitress-serve >/dev/null 2>&1; then
      waitress-serve --help >/dev/null 2>&1
      printf 'waitress verified\n'
    else
      printf 'waitress-serve not found in PATH\n' >&2
      _wt_rc=1
    fi
    ;;
esac

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_wt_sg_caller_dir:-}" ] && SCRIPT_DIR="${_wt_sg_caller_dir}"
[ -n "${_wt_sg_caller_this:-}" ] && THIS_FILE="${_wt_sg_caller_this}"
unset SCRIPT_NAME _wt_sg_caller_this _wt_sg_caller_dir || true
if [ "${_wt_rc}" -ne 0 ]; then
  unset _wt_rc || true
  if (return 0 2>/dev/null); then return 1; else exit 1; fi
fi
unset _wt_rc || true
