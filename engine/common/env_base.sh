#!/bin/sh
# ## Overview
# Foundational environment initialization module for LibScript components. Resolves component package name,
# active version, and idempotently prepends isolated `libscript` or `distro` FHS / keg-only binary paths to `PATH`.
# ## Usage
# . "${LIBSCRIPT_ROOT_DIR}/engine/common/env_base.sh"
set -feu
_eb_caller_this="${_EB_CALLER_THIS:-}"; _eb_caller_dir="${_EB_CALLER_DIR:-${SCRIPT_DIR:-}}"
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
    [ -n "$_eb_caller_dir" ] && SCRIPT_DIR="$_eb_caller_dir"
    [ -n "$_eb_caller_this" ] && THIS_FILE="$_eb_caller_this"
    unset SCRIPT_NAME _eb_caller_this _eb_caller_dir || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

if [ -z "${UNAME:-}" ] || [ -z "${ARCH:-}" ] || [ -z "${UNAME_LOWER:-}" ]; then
  _eb_oi_this="${THIS_FILE}"
  _eb_oi_dir="${SCRIPT_DIR}"
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/os_info.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  THIS_FILE="${_eb_oi_this}"
  SCRIPT_DIR="${_eb_oi_dir}"
  unset _eb_oi_this _eb_oi_dir || true
fi

# ## libscript_path_prepend
# Idempotently prepends one or more colon-separated directories to PATH.
libscript_path_prepend() {
  for _dir in "$@"; do
    [ -z "$_dir" ] && continue
    case ":${PATH:-}:" in
      ":${_dir}:"*) ;;
      *":${_dir}:"*)
        _eb_clean_p=$(printf '%s' ":${PATH:-}:" | sed "s|:${_dir}:|:|g")
        _eb_clean_p="${_eb_clean_p#:}"
        _eb_clean_p="${_eb_clean_p%:}"
        PATH="${_dir}${_eb_clean_p:+:${_eb_clean_p}}"
        ;;
      *) PATH="${_dir}${PATH:+:${PATH}}" ;;
    esac
  done
  export PATH
}

# ## _eb_pkg_config_prepend
# Idempotently prepends a pkgconfig directory ($1) to PKG_CONFIG_PATH when present.
_eb_pkg_config_prepend() {
  _epc_d="$1"
  [ -d "$_epc_d" ] || return 0
  case ":${PKG_CONFIG_PATH:-}:" in
    *":${_epc_d}:"*) ;;
    *) PKG_CONFIG_PATH="${_epc_d}${PKG_CONFIG_PATH:+:${PKG_CONFIG_PATH}}"; export PKG_CONFIG_PATH ;;
  esac
}

# ## _eb_discover_distro_paths
# Discovers and prepends keg-only and non-default FHS binary/pkgconfig paths for distro-variant component ($1, $2).
_eb_discover_distro_paths() {
  _edp_pkg="$1"
  _edp_ver="${2:-latest}"
  _edp_maj=$(printf '%s' "$_edp_ver" | sed -e 's/^v//' -e 's/\..*$//')
  case "$_edp_maj" in ''|latest|lts|stable|default|system|distro) _edp_maj='' ;; esac
  _edp_mm=$(printf '%s' "$_edp_ver" | sed -e 's/^v//' | awk -F. '{if (NF>=2) print $1"."$2; else print $1}')
  case "$_edp_mm" in ''|latest|lts|stable|default|system|distro) _edp_mm='' ;; esac

  _edp_os="${LIBSCRIPT_TARGET_OS:-${UNAME_LOWER:-}}"
  case "$_edp_os" in
    macos|darwin*)
      for _hb_base in '/opt/homebrew' '/usr/local'; do
        [ -d "${_hb_base}/opt" ] || continue
        case "$_edp_pkg" in
          nodejs|node)
            if [ -n "$_edp_maj" ] && [ -d "${_hb_base}/opt/node@${_edp_maj}/bin" ]; then
              libscript_path_prepend "${_hb_base}/opt/node@${_edp_maj}/bin"
            elif [ -d "${_hb_base}/opt/node/bin" ]; then
              libscript_path_prepend "${_hb_base}/opt/node/bin"
            fi
            ;;
          postgres|postgresql)
            if [ -n "$_edp_maj" ] && [ -d "${_hb_base}/opt/postgresql@${_edp_maj}/bin" ]; then
              libscript_path_prepend "${_hb_base}/opt/postgresql@${_edp_maj}/bin"
              _eb_pkg_config_prepend "${_hb_base}/opt/postgresql@${_edp_maj}/lib/pkgconfig"
            else
              for _pg_try in 17 16 15; do
                if [ -d "${_hb_base}/opt/postgresql@${_pg_try}/bin" ]; then
                  libscript_path_prepend "${_hb_base}/opt/postgresql@${_pg_try}/bin"
                  _eb_pkg_config_prepend "${_hb_base}/opt/postgresql@${_pg_try}/lib/pkgconfig"
                  break
                fi
              done
            fi
            ;;
          python|python3)
            if [ -n "$_edp_mm" ] && [ -d "${_hb_base}/opt/python@${_edp_mm}/libexec/bin" ]; then
              libscript_path_prepend "${_hb_base}/opt/python@${_edp_mm}/bin" "${_hb_base}/opt/python@${_edp_mm}/libexec/bin"
            elif [ -n "$_edp_mm" ] && [ -d "${_hb_base}/opt/python@${_edp_mm}/bin" ]; then
              libscript_path_prepend "${_hb_base}/opt/python@${_edp_mm}/bin"
            fi
            ;;
          mysql)
            for _my_keg in "mysql@${_edp_mm}" "mysql@8.4" "mysql@8.0" "mysql"; do
              if [ -d "${_hb_base}/opt/${_my_keg}/bin" ]; then
                libscript_path_prepend "${_hb_base}/opt/${_my_keg}/bin"
                break
              fi
            done
            ;;
          mariadb)
            for _md_keg in "mariadb@${_edp_mm}" "mariadb@11.4" "mariadb"; do
              if [ -d "${_hb_base}/opt/${_md_keg}/bin" ]; then
                libscript_path_prepend "${_hb_base}/opt/${_md_keg}/bin"
                break
              fi
            done
            ;;
          *)
            if [ -n "$_edp_maj" ] && [ -d "${_hb_base}/opt/${_edp_pkg}@${_edp_maj}/bin" ]; then
              libscript_path_prepend "${_hb_base}/opt/${_edp_pkg}@${_edp_maj}/bin"
            elif [ -d "${_hb_base}/opt/${_edp_pkg}/bin" ]; then
              libscript_path_prepend "${_hb_base}/opt/${_edp_pkg}/bin"
            fi
            ;;
        esac
      done
      if [ -d '/opt/local/bin' ]; then
        if [ "$_edp_pkg" = 'postgres' ] || [ "$_edp_pkg" = 'postgresql' ]; then
          for _mp_pg in "${_edp_maj}" 17 16 15; do
            [ -n "$_mp_pg" ] && [ -d "/opt/local/lib/postgresql${_mp_pg}/bin" ] && { libscript_path_prepend "/opt/local/lib/postgresql${_mp_pg}/bin"; break; }
          done
        fi
        libscript_path_prepend '/opt/local/sbin' '/opt/local/bin'
      fi
      ;;
    omnios|sunos|illumos)
      if [ -d '/opt/ooce/sbin' ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then libscript_path_prepend '/opt/ooce/sbin'; fi
      if [ -d '/opt/ooce/bin' ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then libscript_path_prepend '/opt/ooce/bin'; fi
      case "$_edp_pkg" in
        nodejs|node)
          for _onv in "${_edp_maj}" 22 20 18; do
            if [ -n "$_onv" ] && { [ -d "/opt/ooce/node-${_onv}/bin" ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; }; then
              libscript_path_prepend "/opt/ooce/node-${_onv}/bin"
              break
            fi
          done
          ;;
        postgres|postgresql)
          for _opv in "${_edp_maj}" 17 16 15; do
            if [ -n "$_opv" ] && { [ -d "/opt/ooce/pgsql-${_opv}/bin" ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; }; then
              libscript_path_prepend "/opt/ooce/pgsql-${_opv}/bin"
              _eb_pkg_config_prepend "/opt/ooce/pgsql-${_opv}/lib/amd64/pkgconfig"
              break
            fi
          done
          ;;
        mariadb)
          for _omv in 114 1011 106; do
            if [ -d "/opt/ooce/mariadb-${_omv}/bin" ]; then
              libscript_path_prepend "/opt/ooce/mariadb-${_omv}/bin"
              break
            fi
          done
          ;;
      esac
      ;;
    freebsd)
      if [ -d '/usr/local/sbin' ]; then libscript_path_prepend '/usr/local/sbin'; fi
      if [ -d '/usr/local/bin' ]; then libscript_path_prepend '/usr/local/bin'; fi
      ;;
    windows|mingw*|msys*|cygwin*)
      for _win_root in "${PROGRAMFILES:-/c/Program Files}" '/c/Program Files'; do
        case "$_edp_pkg" in
          nodejs|node)
            if [ -d "${_win_root}/nodejs" ]; then libscript_path_prepend "${_win_root}/nodejs"; fi ;;
          postgres|postgresql)
            for _wpv in "${_edp_maj}" 17 16 15; do
              if [ -n "$_wpv" ] && [ -d "${_win_root}/PostgreSQL/${_wpv}/bin" ]; then
                libscript_path_prepend "${_win_root}/PostgreSQL/${_wpv}/bin"
                break
              fi
            done
            ;;
          go|golang)
            if [ -d "${_win_root}/Go/bin" ]; then libscript_path_prepend "${_win_root}/Go/bin"; fi ;;
        esac
      done
      ;;
    *)
      if [ "$_edp_pkg" = 'postgres' ] || [ "$_edp_pkg" = 'postgresql' ]; then
        for _lpv in "${_edp_maj}" 17 16 15; do
          [ -z "$_lpv" ] && continue
          if [ -d "/usr/lib/postgresql/${_lpv}/bin" ]; then
            libscript_path_prepend "/usr/lib/postgresql/${_lpv}/bin"
            break
          elif [ -d "/usr/pgsql-${_lpv}/bin" ]; then
            libscript_path_prepend "/usr/pgsql-${_lpv}/bin"
            break
          fi
        done
      fi
      ;;
  esac
  return 0
}

if [ -z "${LIBSCRIPT_HOME:-}" ]; then
  if [ -n "${REMOTE_HOME:-}" ] && [ -d "${REMOTE_HOME}" ]; then
    LIBSCRIPT_HOME="${REMOTE_HOME}/.libscript"
  elif [ -n "${SERVICE_USER:-}" ] && [ "${SERVICE_USER}" != "root" ] && [ -d "/home/${SERVICE_USER}" ]; then
    LIBSCRIPT_HOME="/home/${SERVICE_USER}/.libscript"
  elif [ -n "${SUDO_USER:-}" ] && [ "${SUDO_USER}" != "root" ] && [ -d "/home/${SUDO_USER}" ]; then
    LIBSCRIPT_HOME="/home/${SUDO_USER}/.libscript"
  else
    LIBSCRIPT_HOME="${HOME:-/root}/.libscript"
  fi
  export LIBSCRIPT_HOME
fi

_eb_pkg="${PACKAGE_NAME:-}"
if [ -z "$_eb_pkg" ] && [ -n "${_eb_caller_dir:-}" ]; then
  _eb_pkg=$(basename "$_eb_caller_dir")
elif [ -z "$_eb_pkg" ] && [ -n "${DIR:-}" ]; then
  _eb_pkg=$(basename "$DIR")
fi
if [ -n "$_eb_pkg" ] && [ "$_eb_pkg" != "_common" ] && [ "$_eb_pkg" != "_noop" ]; then
  _eb_home="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}"
  _eb_pkg_up=$(printf '%s' "$_eb_pkg" | tr '[:lower:]-' '[:upper:]_')
  if [ "$_eb_pkg_up" = "7ZIP" ]; then _eb_pkg_up="SEVENZIP"; fi
  case "$_eb_pkg_up" in [0-9]*) _eb_pkg_up="_${_eb_pkg_up}" ;; esac
  _eb_comp_ver=$(printenv "${_eb_pkg_up}_VERSION" 2>/dev/null || true)
  if [ -n "$_eb_comp_ver" ]; then
    _eb_ver="$_eb_comp_ver"
  elif [ -n "${LIBSCRIPT_VERSION:-}" ] && { [ -z "${PACKAGE_NAME:-}" ] || [ "${PACKAGE_NAME:-}" = "$_eb_pkg" ]; }; then
    _eb_ver="${LIBSCRIPT_VERSION}"
  else
    if ! type libscript_resolve_workspace_version >/dev/null 2>&1 && [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/versioning.sh" ]; then
      _eb_vr_this="${THIS_FILE}"; _eb_vr_dir="${SCRIPT_DIR}"
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/versioning.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "${SCRIPT_NAME}"
      unset SCRIPT_NAME || true
      THIS_FILE="${_eb_vr_this}"; SCRIPT_DIR="${_eb_vr_dir}"
      unset _eb_vr_this _eb_vr_dir || true
    fi
    if type libscript_resolve_workspace_version >/dev/null 2>&1 && _eb_ws_ver=$(libscript_resolve_workspace_version "$_eb_pkg" "${PWD}" 2>/dev/null); then
      _eb_ver="$_eb_ws_ver"
    else
      _eb_ver='latest'
    fi
  fi
  if [ "$_eb_pkg_up" = "BUNDLER" ] && [ "$_eb_ver" = "latest" ]; then
    unset BUNDLER_VERSION || true
  else
    export "${_eb_pkg_up}_VERSION=${_eb_ver}"
  fi

  _eb_d83_pkg="$_eb_pkg"
  if type libscript_dos83_comp >/dev/null 2>&1; then
    _eb_d83_pkg=$(libscript_dos83_comp "$_eb_pkg")
  elif [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/dos_83.sh" ] && { [ "${IS_MSDOS:-0}" = '1' ] || [ "${LIBSCRIPT_DOS_83:-0}" = '1' ] || [ "${TARGET_OS:-${LIBSCRIPT_TARGET_OS:-}}" = 'msdos' ]; }; then
    _eb_d83_pkg=$(STACK='' "${LIBSCRIPT_ROOT_DIR}/engine/common/dos_83.sh" comp "$_eb_pkg" 2>/dev/null || printf '%s' "$_eb_pkg")
  fi

  # Determine whether distro variant is explicitly active or recorded in install_receipt.json
  _eb_prefer_distro=0
  _eb_var_env=$(printenv "${_eb_pkg_up}_VARIANT" 2>/dev/null || true)
  case "${_eb_var_env:-${LIBSCRIPT_CLI_VARIANT:-${LIBSCRIPT_VARIANT:-}}}" in
    distro) _eb_prefer_distro=1 ;;
  esac
  if type libscript_receipt_path >/dev/null 2>&1; then
    _eb_rcpt=$(libscript_receipt_path "$_eb_pkg")
  elif [ "$_eb_d83_pkg" != "$_eb_pkg" ] || [ "${LIBSCRIPT_DOS_83:-0}" = '1' ] || [ "${IS_MSDOS:-0}" = '1' ] || [ "${TARGET_OS:-${LIBSCRIPT_TARGET_OS:-}}" = 'msdos' ]; then
    _eb_rcpt="${LIBSCRIPT_DATA_DIR:-${_eb_home}/DATA}/RECEIPTS/${_eb_d83_pkg}/RECEIPT.JSN"
  else
    _eb_rcpt="${LIBSCRIPT_DATA_DIR:-${_eb_home}/data}/receipts/${_eb_pkg}/install_receipt.json"
  fi
  if [ "$_eb_prefer_distro" -eq 0 ] && [ -f "$_eb_rcpt" ]; then
    if grep -q '"variant"[[:space:]]*:[[:space:]]*"distro"' "$_eb_rcpt" 2>/dev/null; then
      _eb_prefer_distro=1
    fi
  fi

  if [ "$_eb_prefer_distro" -eq 1 ]; then
    _eb_discover_distro_paths "$_eb_pkg" "$_eb_ver"
  fi
  _eb_found_local=0
  if [ "$_eb_prefer_distro" -eq 0 ]; then
    if [ -d "${_eb_home}/${_eb_d83_pkg}/${_eb_ver}/bin" ]; then
      libscript_path_prepend "${_eb_home}/${_eb_d83_pkg}/${_eb_ver}/bin"; _eb_found_local=1
    elif [ -f "${_eb_home}/${_eb_d83_pkg}/ACTIVE.VER" ]; then
      _eb_act_v=$(head -n 1 "${_eb_home}/${_eb_d83_pkg}/ACTIVE.VER" | tr -d '\r\n')
      if [ -n "$_eb_act_v" ] && [ -d "${_eb_home}/${_eb_d83_pkg}/${_eb_act_v}/bin" ]; then
        libscript_path_prepend "${_eb_home}/${_eb_d83_pkg}/${_eb_act_v}/bin"; _eb_found_local=1
      fi
    elif [ -d "${_eb_home}/${_eb_pkg}/${_eb_ver}/bin" ]; then
      libscript_path_prepend "${_eb_home}/${_eb_pkg}/${_eb_ver}/bin"; _eb_found_local=1
    elif [ -d "${_eb_home}/${_eb_pkg}/v${_eb_ver}/bin" ]; then
      libscript_path_prepend "${_eb_home}/${_eb_pkg}/v${_eb_ver}/bin"; _eb_found_local=1
    elif [ -d "${_eb_home}/${_eb_d83_pkg}/default/bin" ]; then
      libscript_path_prepend "${_eb_home}/${_eb_d83_pkg}/default/bin"; _eb_found_local=1
    elif [ -d "${_eb_home}/${_eb_pkg}/default/bin" ]; then
      libscript_path_prepend "${_eb_home}/${_eb_pkg}/default/bin"; _eb_found_local=1
    elif [ -d "${_eb_home}/${_eb_pkg}/latest/bin" ]; then
      libscript_path_prepend "${_eb_home}/${_eb_pkg}/latest/bin"; _eb_found_local=1
    elif [ -d "${_eb_home}/${_eb_pkg}" ]; then
      _eb_fallback_bin=""
      set +f
      for _eb_sub in "${_eb_home}/${_eb_pkg}/"*/bin; do
        if [ -d "$_eb_sub" ]; then
          _eb_fallback_bin="$_eb_sub"
        fi
      done
      set -f
      if [ -n "$_eb_fallback_bin" ]; then
        libscript_path_prepend "$_eb_fallback_bin"; _eb_found_local=1
      fi
    fi
  fi
  if [ "$_eb_found_local" -eq 0 ] && [ "$_eb_prefer_distro" -eq 0 ]; then
    _eb_discover_distro_paths "$_eb_pkg" "$_eb_ver"
  fi
fi

STACK="${STACK%"${THIS_FILE}":}"
export STACK
if [ -n "$_eb_caller_dir" ]; then
  SCRIPT_DIR="$_eb_caller_dir"
fi
if [ -n "$_eb_caller_this" ]; then
  THIS_FILE="$_eb_caller_this"
fi
unset SCRIPT_NAME _eb_caller_this _eb_caller_dir || true
