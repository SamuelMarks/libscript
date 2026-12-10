#!/bin/sh
# ## Overview
# Provides foundational setup and lifecycle delegation for a LibScript component, integrating deterministic
# `libscript` vs `distro` variant resolution (`variant_resolver.sh`), receipt recording, OS service init, and `netctl` registration.
# ## Usage
# Source or execute this file internally as the core implementation of `setup.sh`.
set -feu
_setup_base_caller_this="${THIS_FILE:-}"; _setup_base_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "$_setup_base_caller_this" ] && THIS_FILE="$_setup_base_caller_this"
    [ -n "$_setup_base_caller_dir" ] && SCRIPT_DIR="$_setup_base_caller_dir"
    unset SCRIPT_NAME || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
DIR="${SCRIPT_DIR:-$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)}"
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR
_setup_base_this="${THIS_FILE}"
_setup_base_dir="${DIR}"

for _sb_lib in 'engine/common/log.sh' 'engine/common/os_info.sh' 'engine/common/pkg_mgr.sh' 'engine/common/versioning.sh' 'engine/common/variant_resolver.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_sb_lib}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME _sb_lib || true

# Relocate paths cleanly into LIBSCRIPT_TARGET_SYSROOT during offline image synthesis
if [ -n "${LIBSCRIPT_TARGET_SYSROOT:-}" ] && [ "${LIBSCRIPT_TARGET_SYSROOT}" != "/" ]; then
  _sb_sys="${LIBSCRIPT_TARGET_SYSROOT%/}"
  case "${LIBSCRIPT_HOME:-}" in
    ""|"${HOME:-/nonexistent}"*) LIBSCRIPT_HOME="${_sb_sys}/opt/libscript"; export LIBSCRIPT_HOME ;;
  esac
  case "${LIBSCRIPT_DATA_DIR:-}" in
    ""|"/tmp"*|"/var/lib"*) LIBSCRIPT_DATA_DIR="${_sb_sys}/var/lib/libscript"; export LIBSCRIPT_DATA_DIR ;;
  esac
  : "${LIBSCRIPT_ETC_DIR:=${_sb_sys}/etc}"
  : "${LIBSCRIPT_LOG_DIR:=${_sb_sys}/var/log}"
  : "${LIBSCRIPT_RUN_DIR:=${_sb_sys}/var/run}"
  : "${LIBSCRIPT_SYSTEMD_DIR:=${_sb_sys}/etc/systemd/system}"
  : "${LIBSCRIPT_INITD_DIR:=${_sb_sys}/etc/init.d}"
  : "${LIBSCRIPT_FREEBSD_RCD_DIR:=${_sb_sys}/usr/local/etc/rc.d}"
  : "${PREFIX:=${_sb_sys}/usr/local/bin}"
  export LIBSCRIPT_ETC_DIR LIBSCRIPT_LOG_DIR LIBSCRIPT_RUN_DIR LIBSCRIPT_SYSTEMD_DIR LIBSCRIPT_INITD_DIR LIBSCRIPT_FREEBSD_RCD_DIR PREFIX
  mkdir -p "$LIBSCRIPT_HOME" "$LIBSCRIPT_DATA_DIR" "$LIBSCRIPT_ETC_DIR" "$LIBSCRIPT_LOG_DIR" "$PREFIX"
fi
if [ -n "${LIBSCRIPT_TARGET_OS:-}" ]; then
  TARGET_OS="${LIBSCRIPT_TARGET_OS}"
  export TARGET_OS
fi

_SCRIPT_DIR_NAME="${_setup_base_dir}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/engine/common/paths.sh'
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="${_setup_base_this}"
DIR="${_setup_base_dir}"
SCRIPT_DIR="${_setup_base_dir}"
resolve_component_paths

# ## libscript_install_binary
# Helper for installing a binary to a local or system bin directory.
libscript_install_binary() {
  src_path="$1"
  bin_name="$2"
  dest_dir="${PREFIX:-${HOME:-/root}/.local/bin}"
  mkdir -p "$dest_dir"
  if [ -w "/usr/local/bin" ] && [ "${LIBSCRIPT_DEFAULT_INSTALL_METHOD:-}" = "system" ]; then
    dest_dir='/usr/local/bin'
  fi
  log_info "Installing $bin_name to $dest_dir..."
  cp -f "$src_path" "$dest_dir/$bin_name"
  chmod +x "$dest_dir/$bin_name"
  case ":$PATH:" in
    *":$dest_dir:"*) ;;
    *) export PATH="$dest_dir:$PATH" ;;
  esac
}

# ## _sb_run_distro_post_init
# Applies idempotent OS-specific post-installation cluster/rc/SELinux/service configuration for distro-variant components.
_sb_run_distro_post_init() {
  _spi_comp="$1"
  _spi_plat="$2"
  _spi_pm="$3"
  _spi_ver="$4"
  _spi_unit="$5"
  _spi_rcvar="$6"
  if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
    return 0
  fi
  if [ -n "${LIBSCRIPT_TARGET_SYSROOT:-}" ] && [ "${LIBSCRIPT_TARGET_SYSROOT}" != '/' ]; then
    if [ "$_spi_plat" = 'freebsd' ] && [ -n "$_spi_rcvar" ]; then
      _spi_rc_svc="${_spi_unit:-$_spi_comp}"
      mkdir -p "${LIBSCRIPT_TARGET_SYSROOT%/}/etc/rc.conf.d"
      printf '%s="YES"\n' "$_spi_rcvar" > "${LIBSCRIPT_TARGET_SYSROOT%/}/etc/rc.conf.d/${_spi_rc_svc}"
    fi
    return 0
  fi
  case "$_spi_plat" in
    freebsd)
      if [ -n "$_spi_rcvar" ]; then
        _spi_rc_svc="${_spi_unit:-$_spi_comp}"
        priv mkdir -p '/etc/rc.conf.d' 2>/dev/null || true
        if [ ! -f "/etc/rc.conf.d/${_spi_rc_svc}" ] || ! grep -q "^${_spi_rcvar}=" "/etc/rc.conf.d/${_spi_rc_svc}" 2>/dev/null; then
          printf '%s="YES"\n' "$_spi_rcvar" | priv tee "/etc/rc.conf.d/${_spi_rc_svc}" >/dev/null 2>&1 || true
        fi
      fi
      if [ "$_spi_comp" = 'postgres' ] && [ -x '/usr/local/etc/rc.d/postgresql' ]; then
        set +f
        _pg_has_db=0
        for _pgd in /var/db/postgres/data*/PG_VERSION; do
          if [ -f "$_pgd" ]; then _pg_has_db=1; fi
        done
        set -f
        if [ "$_pg_has_db" -eq 0 ]; then
          priv /usr/local/etc/rc.d/postgresql oneinitdb >/dev/null 2>&1 || priv /usr/local/etc/rc.d/postgresql initdb >/dev/null 2>&1 || true
        fi
      fi
      ;;
    rocky|rhel|almalinux|fedora)
      if [ "$_spi_comp" = 'postgres' ]; then
        _pg_setup=''
        if [ -x '/usr/bin/postgresql-setup' ]; then
          _pg_setup='/usr/bin/postgresql-setup'
        fi
        if [ -n "$_pg_setup" ] && [ ! -f '/var/lib/pgsql/data/PG_VERSION' ]; then
          priv "$_pg_setup" --initdb >/dev/null 2>&1 || true
        fi
        if [ -f '/var/lib/pgsql/data/pg_hba.conf' ]; then
          if grep -Eq '127\.0\.0\.1/32[[:space:]]+ident' '/var/lib/pgsql/data/pg_hba.conf' 2>/dev/null; then
            _hba_tmp=$(mktemp "${TMPDIR:-/tmp}/ls_hba.XXXXXX")
            sed 's/\(127\.0\.0\.1\/32[[:space:]]*\)ident/\1scram-sha-256/g; s/\(::1\/128[[:space:]]*\)ident/\1scram-sha-256/g' '/var/lib/pgsql/data/pg_hba.conf' > "$_hba_tmp"
            priv cp -f "$_hba_tmp" '/var/lib/pgsql/data/pg_hba.conf' 2>/dev/null || true
            rm -f "$_hba_tmp"
          fi
        fi
      fi
      case "$_spi_comp" in
        nginx|caddy|httpd)
          if command -v getenforce >/dev/null 2>&1 && [ "$(getenforce 2>/dev/null || true)" = 'Enforcing' ]; then
            if command -v setsebool >/dev/null 2>&1; then
              priv setsebool -P httpd_can_network_connect 1 >/dev/null 2>&1 || true
            fi
          fi
          ;;
      esac
      if [ -n "$_spi_unit" ] && [ -d '/run/systemd/system' ]; then
        SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/service.sh"
        export SCRIPT_NAME
        # shellcheck disable=SC1090,SC1091
        . "${SCRIPT_NAME}"
        unset SCRIPT_NAME || true
        libscript_service enable "$_spi_unit" >/dev/null 2>&1 || true
        libscript_service start "$_spi_unit" >/dev/null 2>&1 || true
      fi
      ;;
    alpine)
      if [ "$_spi_comp" = 'postgres' ] && [ -x '/etc/init.d/postgresql' ]; then
        set +f
        _apg=0
        for _ad in /var/lib/postgresql/*/data/PG_VERSION; do
          if [ -f "$_ad" ]; then _apg=1; fi
        done
        set -f
        if [ "$_apg" -eq 0 ]; then
          priv /etc/init.d/postgresql setup >/dev/null 2>&1 || true
        fi
      elif [ "$_spi_comp" = 'mariadb' ] && [ -x '/etc/init.d/mariadb' ] && [ ! -d '/var/lib/mysql/mysql' ]; then
        priv /etc/init.d/mariadb setup >/dev/null 2>&1 || true
      fi
      if [ -n "$_spi_unit" ]; then
        SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/service.sh"
        export SCRIPT_NAME
        # shellcheck disable=SC1090,SC1091
        . "${SCRIPT_NAME}"
        unset SCRIPT_NAME || true
        libscript_service enable "$_spi_unit" >/dev/null 2>&1 || true
      fi
      ;;
    debian|ubuntu)
      if [ "$_spi_comp" = 'postgres' ] && command -v pg_lsclusters >/dev/null 2>&1 && command -v pg_createcluster >/dev/null 2>&1; then
        if [ -z "$(pg_lsclusters -h 2>/dev/null || true)" ]; then
          set +f
          for _pg_vdir in /usr/lib/postgresql/*; do
            if [ -d "$_pg_vdir" ]; then
              _pg_ver_major=$(basename "$_pg_vdir")
              priv pg_createcluster "$_pg_ver_major" main --start >/dev/null 2>&1 || priv pg_createcluster "$_pg_ver_major" main >/dev/null 2>&1 || true
              break
            fi
          done
          set -f
        fi
      fi
      ;;
  esac
}

# ## _sb_register_netctl
# Performs automated netctl port/socket registration if listen variables are configured.
_sb_register_netctl() {
  _srn_up="$1"
  _LISTEN_SOCKET=$(printenv "${_srn_up}_LISTEN_SOCKET" 2>/dev/null || true)
  : "${_LISTEN_SOCKET:=${LIBSCRIPT_LISTEN_SOCKET:-}}"
  _LISTEN_ADDRESS=$(printenv "${_srn_up}_LISTEN_ADDRESS" 2>/dev/null || true)
  : "${_LISTEN_ADDRESS:=${LIBSCRIPT_LISTEN_ADDRESS:-}}"
  _LISTEN_PORT=$(printenv "${_srn_up}_LISTEN_PORT" 2>/dev/null || true)
  : "${_LISTEN_PORT:=${LIBSCRIPT_LISTEN_PORT:-}}"
  if [ -n "${_LISTEN_SOCKET}" ]; then
    "${LIBSCRIPT_ROOT_DIR}/_lib/networking/netctl/cli.sh" --listen "unix:${_LISTEN_SOCKET}" >/dev/null 2>&1 || true
  elif [ -n "${_LISTEN_ADDRESS}" ] && [ -n "${_LISTEN_PORT}" ]; then
    "${LIBSCRIPT_ROOT_DIR}/_lib/networking/netctl/cli.sh" --listen "${_LISTEN_ADDRESS}:${_LISTEN_PORT}" >/dev/null 2>&1 || true
  elif [ -n "${_LISTEN_PORT}" ]; then
    "${LIBSCRIPT_ROOT_DIR}/_lib/networking/netctl/cli.sh" --listen "${_LISTEN_PORT}" >/dev/null 2>&1 || true
  fi
}

ENV_SCRIPT="${DIR}"'/env.sh'
if [ -f "${ENV_SCRIPT}" ]; then
  SCRIPT_NAME="${ENV_SCRIPT}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  STACK="${STACK%"${ENV_SCRIPT}":}"
  export STACK
  THIS_FILE="${_setup_base_this}"
  DIR="${_setup_base_dir}"
  SCRIPT_DIR="${_setup_base_dir}"
fi

_PKG_UPPER=$(basename "${DIR}" | tr '[:lower:]' '[:upper:]' | tr '-' '_')
if [ "$_PKG_UPPER" = "7ZIP" ]; then _PKG_UPPER="SEVENZIP"; fi
case "$_PKG_UPPER" in [0-9]*) _PKG_UPPER="_${_PKG_UPPER}" ;; esac

_sb_raw_comp="${PACKAGE_NAME:-$(basename "${DIR}")}"
_sb_comp=$(libscript_canonical_component "$_sb_raw_comp")
_sb_ver=$(printenv "${_PKG_UPPER}_VERSION" 2>/dev/null || true)
: "${_sb_ver:=${VERSION:-latest}}"
_sb_action="${ACTION:-install}"

EFFECTIVE_VARIANT=$(libscript_resolve_variant "$_sb_raw_comp" "$_sb_ver" "$_sb_action")
EFFECTIVE_PKG_MGR='libscript'
EFFECTIVE_DISTRO_PKGS=''

# Preserve explicit vendor-repo / from-source mode when requested
if [ "${LIBSCRIPT_WINNING_POLICY:-}" = 'vendor-repo' ]; then
  EFFECTIVE_VARIANT='vendor-repo'
elif [ "${LIBSCRIPT_WINNING_POLICY:-}" = 'from-source' ]; then
  EFFECTIVE_VARIANT='from-source'
fi

if [ "$EFFECTIVE_VARIANT" = 'distro' ]; then
  _sb_plat=$(libscript_resolve_target_platform "${TARGET_OS:-}")
  EFFECTIVE_PKG_MGR=$(libscript_default_pkg_mgr_for_platform "$_sb_plat" "${LIBSCRIPT_PKG_MGR:-}")
  _sb_spec_rc=0
  EFFECTIVE_DISTRO_PKGS=$(libscript_resolve_distro_pkg_spec "$_sb_raw_comp" "$_sb_ver" "$_sb_plat" "$EFFECTIVE_PKG_MGR") || _sb_spec_rc=$?
  if [ "$_sb_spec_rc" -ne 0 ] || [ -z "$EFFECTIVE_DISTRO_PKGS" ]; then
    _sb_pol_rc=0
    libscript_check_version_policy "$_sb_raw_comp" "$_sb_ver" '__UNSUPPORTED__' || _sb_pol_rc=$?
    if [ "$_sb_pol_rc" -eq 65 ]; then
      exit 65
    fi
    EFFECTIVE_VARIANT='libscript'
    EFFECTIVE_PKG_MGR='libscript'
    EFFECTIVE_DISTRO_PKGS=''
  else
    _sb_cand=$(libscript_probe_distro_candidate_version "$_sb_raw_comp" "$EFFECTIVE_PKG_MGR" "$EFFECTIVE_DISTRO_PKGS" 2>/dev/null || true)
    if [ -n "$_sb_cand" ]; then
      _sb_pol_rc=0
      libscript_check_version_policy "$_sb_raw_comp" "$_sb_ver" "$_sb_cand" || _sb_pol_rc=$?
      if [ "$_sb_pol_rc" -eq 65 ]; then
        exit 65
      elif [ "$_sb_pol_rc" -eq 2 ]; then
        EFFECTIVE_VARIANT='libscript'
        EFFECTIVE_PKG_MGR='libscript'
        EFFECTIVE_DISTRO_PKGS=''
      fi
    elif [ "$EFFECTIVE_PKG_MGR" = "apt-get" ] || [ "$EFFECTIVE_PKG_MGR" = "apt" ] || [ "$EFFECTIVE_PKG_MGR" = "apk" ] || [ "$EFFECTIVE_PKG_MGR" = "dnf" ] || [ "$EFFECTIVE_PKG_MGR" = "yum" ]; then
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" != "1" ] && [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" != "1" ]; then
        _sb_pol_rc=0
        libscript_check_version_policy "$_sb_raw_comp" "$_sb_ver" "__UNSUPPORTED__" || _sb_pol_rc=$?
        if [ "$_sb_pol_rc" -eq 65 ]; then
          exit 65
        fi
        log_warn "Distro package(s) [${EFFECTIVE_DISTRO_PKGS}] not found in ${EFFECTIVE_PKG_MGR} repositories for ${_sb_raw_comp}; falling back to libscript variant."
        EFFECTIVE_VARIANT='libscript'
        EFFECTIVE_PKG_MGR='libscript'
        EFFECTIVE_DISTRO_PKGS=''
      fi
    fi
  fi
fi

export EFFECTIVE_VARIANT EFFECTIVE_PKG_MGR EFFECTIVE_DISTRO_PKGS

if [ "$EFFECTIVE_VARIANT" = 'distro' ]; then
  _sb_plat=$(libscript_resolve_target_platform "${TARGET_OS:-}")
  libscript_resolve_distro_paths "$_sb_raw_comp" "$_sb_plat" "$EFFECTIVE_PKG_MGR" "$_sb_ver"
  case "$_sb_action" in
    install|setup|'')
      _sb_pre='false'
      if libscript_are_distro_pkgs_installed "$EFFECTIVE_PKG_MGR" "$EFFECTIVE_DISTRO_PKGS"; then
        _sb_pre='true'
      fi
      libscript_install_distro_pkgs "$EFFECTIVE_PKG_MGR" "$EFFECTIVE_DISTRO_PKGS"
      _sb_run_distro_post_init "$_sb_comp" "$_sb_plat" "$EFFECTIVE_PKG_MGR" "$_sb_ver" "${DISTRO_SERVICE_UNIT:-}" "${DISTRO_SERVICE_RCVAR:-}"
      libscript_write_install_receipt "$_sb_raw_comp" 'distro' "$_sb_ver" "$EFFECTIVE_PKG_MGR" "$EFFECTIVE_DISTRO_PKGS" "${DISTRO_SERVICE_UNIT:-}" "$_sb_pre"
      if [ ! -f "${DIR}/manifest.json" ] || ! grep -q '"tier":[[:space:]]*"T2"' "${DIR}/manifest.json" 2>/dev/null; then
        libscript_distro_use "$_sb_raw_comp" "$_sb_ver" >/dev/null 2>&1 || true
      fi
      if [ -n "${DISTRO_BIN_DIR:-}" ] && [ -d "${DISTRO_BIN_DIR}" ]; then
        case ":${PATH:-}:" in
          *":${DISTRO_BIN_DIR}:"*) ;;
          *) PATH="${DISTRO_BIN_DIR}${PATH:+:${PATH}}"; export PATH ;;
        esac
      fi
      _sb_register_netctl "$_PKG_UPPER"
      ;;
    use)
      libscript_distro_use "$_sb_raw_comp" "$_sb_ver"
      ;;
    ls)
      printf 'distro (%s: %s)\n' "$EFFECTIVE_PKG_MGR" "$EFFECTIVE_DISTRO_PKGS"
      ;;
    ls-remote)
      _sb_c=$(libscript_probe_distro_candidate_version "$_sb_raw_comp" "$EFFECTIVE_PKG_MGR" "$EFFECTIVE_DISTRO_PKGS" 2>/dev/null || true)
      printf '%s\n' "${_sb_c:-distro-default}"
      ;;
    download)
      log_info "Distro variant selected for ${_sb_comp}: native package(s) [${EFFECTIVE_DISTRO_PKGS}] managed via ${EFFECTIVE_PKG_MGR}."
      ;;
    start|stop|restart|status|health|logs|up|down|install-service|uninstall-service)
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/service.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "${SCRIPT_NAME}"
      unset SCRIPT_NAME || true
      _sb_svc_target="${LIBSCRIPT_SERVICE_NAME:-${DISTRO_SERVICE_UNIT:-$_sb_comp}}"
      if [ "$_sb_action" = 'install-service' ]; then
        libscript_service enable "$_sb_svc_target"
      elif [ "$_sb_action" = 'uninstall-service' ]; then
        libscript_service disable "$_sb_svc_target" || true
      else
        libscript_service "$_sb_action" "$_sb_svc_target"
      fi
      ;;
  esac
  STACK="${STACK%"${_setup_base_this}":}"
  if [ -n "${_setup_base_caller_this:-}" ]; then STACK="${STACK%"${_setup_base_caller_this}":}"; fi
  export STACK
  [ -n "${_setup_base_caller_dir:-}" ] && SCRIPT_DIR="$_setup_base_caller_dir"
  [ -n "${_setup_base_caller_this:-}" ] && THIS_FILE="$_setup_base_caller_this"
  unset SCRIPT_NAME _setup_base_caller_this _setup_base_caller_dir || true
  if (return 0 2>/dev/null); then return 0; else exit 0; fi
fi

# OS-specific or generic delegation for libscript / vendor-repo / from-source variants
STACK="${STACK%"${_setup_base_this}":}"
if [ -n "${_setup_base_caller_this:-}" ]; then
  STACK="${STACK%"${_setup_base_caller_this}":}"
fi
export STACK

_sb_explicit_libscript=0
case "${LIBSCRIPT_WINNING_PROVENANCE:-}" in
  8:default:*) _sb_explicit_libscript=0 ;;
  *)
    if [ "$EFFECTIVE_VARIANT" = 'libscript' ]; then
      _sb_explicit_libscript=1
      export "${_PKG_UPPER}_INSTALL_METHOD=libscript_native"
      export LIBSCRIPT_DEFAULT_INSTALL_METHOD='libscript_native'
    fi
    ;;
esac

OS_SETUP_SCRIPT="${DIR}"'/setup_'"${TARGET_OS}"'.sh'
if [ "$EFFECTIVE_VARIANT" = 'from-source' ] || [ "${LIBSCRIPT_DEFAULT_INSTALL_METHOD:-${LIBSCRIPT_INSTALL_METHOD:-}}" = "from-source" ]; then
  export "${_PKG_UPPER}_INSTALL_METHOD=from-source"
  export LIBSCRIPT_DEFAULT_INSTALL_METHOD='from-source'
  if [ -f "${DIR}/setup_generic.sh" ]; then
    _delegated_setup="${DIR}"'/setup_generic.sh'
  else
    _delegated_setup="${OS_SETUP_SCRIPT}"
  fi
elif [ "$_sb_explicit_libscript" -eq 1 ] && [ -f "${DIR}/setup_generic.sh" ]; then
  _delegated_setup="${DIR}"'/setup_generic.sh'
elif [ -f "${OS_SETUP_SCRIPT}" ]; then
  _delegated_setup="${OS_SETUP_SCRIPT}"
else
  _delegated_setup="${DIR}"'/setup_generic.sh'
fi

SCRIPT_NAME="${_delegated_setup}"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
STACK="${STACK%"${_delegated_setup}":}"
export STACK
unset _delegated_setup || true
THIS_FILE="${_setup_base_this}"
DIR="${_setup_base_dir}"
SCRIPT_DIR="${_setup_base_dir}"

if [ "$_sb_action" = 'install' ] || [ "$_sb_action" = 'setup' ]; then
  libscript_write_install_receipt "$_sb_raw_comp" "$EFFECTIVE_VARIANT" "$_sb_ver" 'libscript' '' "libscript_${_sb_raw_comp}" 'false' 2>/dev/null || true
fi

_sb_register_netctl "$_PKG_UPPER"

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_setup_base_caller_dir:-}" ] && SCRIPT_DIR="$_setup_base_caller_dir"
[ -n "${_setup_base_caller_this:-}" ] && THIS_FILE="$_setup_base_caller_this"
unset SCRIPT_NAME _setup_base_caller_this _setup_base_caller_dir || true
