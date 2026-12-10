#!/bin/sh
# ## Overview
# This module provides a cross-platform abstraction for managing services (daemons) across different init systems (systemd, openrc, sysvinit, bsd_rc, launchd, smf, runit, s6, fallback PID daemon, and Windows sc.exe).
# ## Usage
# . "$LIBSCRIPT_ROOT_DIR/engine/common/service.sh" libscript_service [ACTION] [SERVICE_NAME] [OPTIONS] Actions: start, stop, restart, reload, status, health, logs, enable, disable, uninstall
set -feu
_svc_caller_this="${THIS_FILE:-}"; _svc_caller_dir="${SCRIPT_DIR:-}"; _svc_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _svc_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _svc_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _svc_was_sourced=1
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    [ -n "$_svc_caller_this" ] && THIS_FILE="$_svc_caller_this"
    [ -n "$_svc_caller_dir" ] && SCRIPT_DIR="$_svc_caller_dir"
    unset SCRIPT_NAME _svc_caller_this _svc_caller_dir _svc_was_sourced || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

for LIB in "engine/common/os_info.sh" "engine/common/priv.sh" "engine/common/log.sh" "engine/common/service_install.sh"; do
  if [ -f "${LIBSCRIPT_ROOT_DIR}/${LIB}" ]; then
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${LIB}"
    export SCRIPT_NAME
    # shellcheck disable=SC1090
    . "${SCRIPT_NAME}"
  fi
done
unset SCRIPT_NAME || true

# ## libscript_service_fallback
# Manages a background PID-file daemon when no system init supervisor is active.
libscript_service_fallback() {
  _fb_action="$1"
  _fb_service="$2"
  shift 2 || true

  _fb_data_base="${LIBSCRIPT_DATA_DIR:-${TMP_DATA_DIR:-${TMPDIR:-/tmp}/data}}"
  _fb_svc_dir="${_fb_data_base}/${_fb_service}"
  _fb_pid_file="${_fb_svc_dir}/service.pid"
  _fb_run_dir="${LIBSCRIPT_RUN_DIR:-/var/run}"
  _fb_tmp_dir="${TMPDIR:-/tmp}"
  _fb_sys_log_dir="${LIBSCRIPT_LOG_DIR:-/var/log}"
  if [ ! -f "$_fb_pid_file" ]; then
    if [ -f "${_fb_run_dir}/${_fb_service}.pid" ]; then
      _fb_pid_file="${_fb_run_dir}/${_fb_service}.pid"
    elif [ -f "${_fb_tmp_dir}/${_fb_service}.pid" ]; then
      _fb_pid_file="${_fb_tmp_dir}/${_fb_service}.pid"
    fi
  fi
  _fb_log_file="${_fb_svc_dir}/service.log"
  [ -f "$_fb_log_file" ] || _fb_log_file="${_fb_sys_log_dir}/${_fb_service}.log"

  case "$_fb_action" in
    start)
      if [ -f "$_fb_pid_file" ]; then
        _fb_pid=$(cat "$_fb_pid_file" 2>/dev/null || true)
        if [ -n "$_fb_pid" ] && kill -0 "$_fb_pid" 2>/dev/null; then
          log_info "$_fb_service is already running (PID: $_fb_pid)"
          return 0
        fi
      fi
      if [ -x "${_fb_svc_dir}/run_${_fb_service}.sh" ]; then
        mkdir -p "$_fb_svc_dir"
        nohup sh "${_fb_svc_dir}/run_${_fb_service}.sh" >> "${_fb_svc_dir}/service.log" 2>&1 &
        _fb_new_pid=$!
        printf '%s\n' "$_fb_new_pid" > "${_fb_svc_dir}/service.pid"
        log_info "Started fallback daemon $_fb_service (PID: $_fb_new_pid)"
        return 0
      fi
      log_warn "No fallback runner script found for $_fb_service at ${_fb_svc_dir}/run_${_fb_service}.sh"
      return 0
      ;;
    stop)
      if [ -f "$_fb_pid_file" ]; then
        _fb_pid=$(cat "$_fb_pid_file" 2>/dev/null || true)
        if [ -n "$_fb_pid" ] && kill -0 "$_fb_pid" 2>/dev/null; then
          kill "$_fb_pid" 2>/dev/null || priv kill "$_fb_pid" 2>/dev/null || true
        fi
        rm -f "$_fb_pid_file" 2>/dev/null || priv rm -f "$_fb_pid_file" 2>/dev/null || true
      fi
      return 0
      ;;
    restart|reload|reload-or-restart)
      libscript_service_fallback stop "$_fb_service" || true
      sleep 1
      libscript_service_fallback start "$_fb_service"
      return $?
      ;;
    enable|disable|daemon-reload)
      return 0
      ;;
    uninstall)
      libscript_service_fallback stop "$_fb_service" || true
      rm -f "${_fb_svc_dir}/run_${_fb_service}.sh" "${_fb_svc_dir}/systemd_run_${_fb_service}.sh" 2>/dev/null || true
      return 0
      ;;
    logs)
      if [ -f "${_fb_svc_dir}/service.log" ]; then
        tail "${@:--n 50}" "${_fb_svc_dir}/service.log"
      elif [ -f "${_fb_svc_dir}/stdout.log" ]; then
        tail "${@:--n 50}" "${_fb_svc_dir}/stdout.log"
      elif [ -f "$_fb_log_file" ]; then
        tail "${@:--n 50}" "$_fb_log_file"
      else
        log_warn "No fallback log file found for $_fb_service"
      fi
      return 0
      ;;
    status|is-active|health)
      if [ "$_fb_action" = "health" ]; then
        libscript_check_health "$_fb_service" "$@" && return 0 || return 1
      fi
      if [ -f "$_fb_pid_file" ]; then
        _fb_pid=$(cat "$_fb_pid_file" 2>/dev/null || true)
        if [ -n "$_fb_pid" ] && kill -0 "$_fb_pid" 2>/dev/null; then
          log_info "$_fb_service is running (PID: $_fb_pid)"
          return 0
        fi
      fi
      log_error "$_fb_service is NOT running"
      return 1
      ;;
    *)
      log_error "Unknown fallback service action: $_fb_action"
      return 1
      ;;
  esac
}

# ## _svc_resolve_distro_unit
# Resolves a canonical or libscript_<comp> service name ($1) to an installed native distro unit when applicable.
_svc_resolve_distro_unit() {
  _sdu_in="$1"
  _sdu_bare="${_sdu_in#libscript_}"
  if type libscript_receipt_path >/dev/null 2>&1; then
    _sdu_rcpt=$(libscript_receipt_path "$_sdu_bare")
  else
    _sdu_data="${LIBSCRIPT_DATA_DIR:-${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/data}"
    _sdu_rcpt="${_sdu_data}/receipts/${_sdu_bare}/install_receipt.json"
  fi
  if [ -f "$_sdu_rcpt" ] && grep -q '"variant"[[:space:]]*:[[:space:]]*"distro"' "$_sdu_rcpt" 2>/dev/null; then
    _sdu_ru=$(awk -F'"' '/"service_unit"[[:space:]]*:/ { print $4; exit }' "$_sdu_rcpt" 2>/dev/null || true)
    if [ -n "$_sdu_ru" ]; then
      printf '%s\n' "$_sdu_ru"
      return 0
    fi
  fi
  printf '%s\n' "$_sdu_in"
}

# ## libscript_service
# Performs the libscript_service operation across supported init systems and updates component state.
libscript_service() {
  _action="${1:-}"
  _service="${2:-}"
  shift 2 || true

  if [ -n "$_service" ]; then
    _service=$(_svc_resolve_distro_unit "$_service")
  fi

  if [ "$_action" = "daemon-reload" ] && [ -z "$_service" ]; then
    _service='system'
  fi

  if [ -z "$_action" ] || [ -z "$_service" ]; then
    log_error 'Usage: libscript_service [ACTION] [SERVICE_NAME] [OPTIONS]'
    return 1
  fi

  case "$_action" in
    up) _action="start" ;;
    down) _action="stop" ;;
    query) _action="status" ;;
    reload-or-restart) _action="reload" ;;
    remove|uninstall-service) _action="uninstall" ;;
  esac

  if [ "${LIBSCRIPT_IMAGE_BUILD:-0}" = "1" ] || { [ -n "${LIBSCRIPT_TARGET_SYSROOT:-}" ] && [ "${LIBSCRIPT_TARGET_SYSROOT}" != "/" ]; }; then
    case "$_action" in
      start|stop|restart|reload|daemon-reload|enable|disable)
        log_info "[SYSROOT] Deferring live service action '${_action}' for '${_service}' during offline image synthesis."
        return 0
        ;;
    esac
  fi

  if [ "${LIBSCRIPT_FORCE_FALLBACK_DAEMON:-0}" = "1" ] || [ "${LIBSCRIPT_INIT_SYSTEM:-${INIT_SYSTEM:-auto}}" = "fallback" ] || [ "${LIBSCRIPT_INIT_SYSTEM:-${INIT_SYSTEM:-auto}}" = "none" ]; then
    libscript_service_fallback "$_action" "$_service" "$@"
    return $?
  fi

  # 1. Windows (sc.exe)
  if command -v sc.exe >/dev/null 2>&1; then
    case "$_action" in
      start)         sc.exe start "$_service" ;;
      stop)          sc.exe stop "$_service" ;;
      restart)       sc.exe stop "$_service" || true; sleep 2; sc.exe start "$_service" ;;
      reload)        sc.exe stop "$_service" || true; sleep 1; sc.exe start "$_service" ;;
      daemon-reload) return 0 ;;
      status)        sc.exe query "$_service" ;;
      is-active)     sc.exe query "$_service" 2>/dev/null | grep -q "RUNNING" ;;
      enable)        sc.exe config "$_service" start= auto ;;
      disable)       sc.exe config "$_service" start= disabled ;;
      uninstall)     libscript_uninstall_service "$_service" ;;
      logs)
        if [ -f "${LIBSCRIPT_DATA_DIR:-/tmp/data}/${_service}/service.log" ]; then
          tail "${@:--n 50}" "${LIBSCRIPT_DATA_DIR:-/tmp/data}/${_service}/service.log"
        else
          log_warn "Logs not natively supported via sc.exe for $_service"
        fi
        ;;
      health)    libscript_check_health "$_service" "$@" ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi

  # 2. Systemd (when active or unit present)
  if command -v systemctl >/dev/null 2>&1 && { [ -d /run/systemd/system ] || [ "${LIBSCRIPT_MOCK_SYSTEMD:-0}" = "1" ]; }; then
    _bare_svc="${_service#libscript_}"
    if ! systemctl is-active --quiet "$_service" 2>/dev/null && [ ! -f "/etc/systemd/system/${_service}.service" ] && [ ! -f "/lib/systemd/system/${_service}.service" ] && [ ! -f "/usr/lib/systemd/system/${_service}.service" ]; then
      _extra_units=''
      case "$_bare_svc" in
        postgres) _extra_units='postgresql postgresql-17 postgresql-16 postgresql-15' ;;
        redis) _extra_units='redis-server redis' ;;
        valkey) _extra_units='valkey-server valkey redis-server redis' ;;
        mysql) _extra_units='mysql mysqld' ;;
        httpd|apache) _extra_units='apache2 httpd' ;;
        rabbitmq) _extra_units='rabbitmq-server' ;;
      esac
      # shellcheck disable=SC2086
      for _cand_u in "$_bare_svc" $_extra_units; do
        if systemctl is-active --quiet "$_cand_u" 2>/dev/null || [ -f "/etc/systemd/system/${_cand_u}.service" ] || [ -f "/lib/systemd/system/${_cand_u}.service" ] || [ -f "/usr/lib/systemd/system/${_cand_u}.service" ]; then
          _service="$_cand_u"
          break
        fi
      done
    fi
    _systemctl_cmd="priv systemctl"
    if systemctl --user --quiet is-enabled "$_service" 2>/dev/null || systemctl --user --quiet is-active "$_service" 2>/dev/null; then
      _systemctl_cmd="systemctl --user"
    fi

    case "$_action" in
      start)         $_systemctl_cmd start "$_service" ;;
      stop)          $_systemctl_cmd stop "$_service" ;;
      restart)       $_systemctl_cmd restart "$_service" ;;
      reload)        $_systemctl_cmd reload "$_service" 2>/dev/null || $_systemctl_cmd restart "$_service" ;;
      daemon-reload) $_systemctl_cmd daemon-reload ;;
      status)        $_systemctl_cmd status "$_service" --no-pager ;;
      is-active)     $_systemctl_cmd is-active --quiet "$_service" ;;
      enable)        $_systemctl_cmd enable "$_service" ;;
      disable)       $_systemctl_cmd disable "$_service" ;;
      uninstall)     libscript_uninstall_service "$_service" ;;
      logs)          priv journalctl -u "$_service" --no-pager "${@:--n 50}" 2>/dev/null || journalctl -u "$_service" --no-pager "${@:--n 50}" ;;
      health)        libscript_check_health "$_service" "$@" ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi

  # 3. OpenRC
  if command -v rc-service >/dev/null 2>&1; then
    case "$_action" in
      start|stop|restart|status) priv rc-service "$_service" "$_action" ;;
      is-active)     priv rc-service "$_service" status 2>/dev/null | grep -Eq "started|running" ;;
      reload)        priv rc-service "$_service" reload 2>/dev/null || priv rc-service "$_service" restart ;;
      daemon-reload) return 0 ;;
      enable)        priv rc-update add "$_service" default ;;
      disable)       priv rc-update del "$_service" default ;;
      uninstall)     libscript_uninstall_service "$_service" ;;
      logs)
        if [ -f "/var/log/$_service.log" ]; then
          tail "${@:--n 50}" "/var/log/$_service.log"
        elif [ -f "${LIBSCRIPT_DATA_DIR:-/tmp/data}/${_service}/service.log" ]; then
          tail "${@:--n 50}" "${LIBSCRIPT_DATA_DIR:-/tmp/data}/${_service}/service.log"
        else
          log_warn "Log file /var/log/$_service.log not found."
        fi
        ;;
      health)    libscript_check_health "$_service" "$@" ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi

  # 4. FreeBSD / BSD rc.d
  if [ "${UNAME_LOWER:-}" = "freebsd" ] || [ "${UNAME_LOWER:-}" = "openbsd" ] || [ "${UNAME_LOWER:-}" = "netbsd" ] || command -v sysrc >/dev/null 2>&1; then
    _rc_svc=$(printf '%s\n' "${_service#libscript_}" | tr '-' '_')
    case "$_rc_svc" in
      postgres) [ -x '/usr/local/etc/rc.d/postgresql' ] && _rc_svc='postgresql' ;;
      mysql|mariadb) [ -x '/usr/local/etc/rc.d/mysql-server' ] && _rc_svc='mysql-server' ;;
      httpd|apache) [ -x '/usr/local/etc/rc.d/apache24' ] && _rc_svc='apache24' ;;
    esac
    _rc_var=$(printf '%s' "$_rc_svc" | sed 's/-server$//' | tr '-' '_')
    case "$_action" in
      start|stop|restart|status) priv service "$_rc_svc" "$_action" 2>/dev/null || priv service "$_service" "$_action" ;;
      is-active)     priv service "$_rc_svc" onestatus >/dev/null 2>&1 || priv service "$_rc_svc" status >/dev/null 2>&1 || priv service "$_service" status >/dev/null 2>&1 ;;
      reload)        priv service "$_rc_svc" reload 2>/dev/null || priv service "$_rc_svc" restart ;;
      daemon-reload) return 0 ;;
      enable)
        if priv mkdir -p '/etc/rc.conf.d' 2>/dev/null; then
          printf '%s_enable="YES"\n' "$_rc_var" | priv tee "/etc/rc.conf.d/${_rc_svc}" >/dev/null 2>&1 || true
        elif command -v sysrc >/dev/null 2>&1; then
          priv sysrc "${_rc_var}_enable=YES" || true
        fi
        ;;
      disable)
        if [ -f "/etc/rc.conf.d/${_rc_svc}" ]; then
          printf '%s_enable="NO"\n' "$_rc_var" | priv tee "/etc/rc.conf.d/${_rc_svc}" >/dev/null 2>&1 || true
        elif command -v sysrc >/dev/null 2>&1; then
          priv sysrc "${_rc_var}_enable=NO" || true
        fi
        ;;
      uninstall)     libscript_uninstall_service "$_service" ;;
      logs)
        if [ -f "/var/log/$_rc_svc.log" ]; then
          tail "${@:--n 50}" "/var/log/$_rc_svc.log"
        elif [ -f "/var/log/$_service.log" ]; then
          tail "${@:--n 50}" "/var/log/$_service.log"
        elif [ -f "/var/log/messages" ]; then
          grep -i "$_service" /var/log/messages | tail "${@:--n 50}"
        else
          log_warn "Log file for $_service not found."
        fi
        ;;
      health)    libscript_check_health "$_service" "$@" ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi

  # 5. macOS launchd / Homebrew services / MacPorts daemons
  if [ "${UNAME_LOWER:-}" = "darwin" ] && command -v launchctl >/dev/null 2>&1; then
    _mac_bare="${_service#libscript_}"
    _plist_sys="/Library/LaunchDaemons/com.libscript.${_service}.plist"
    _plist_usr="${HOME:-/tmp}/Library/LaunchAgents/com.libscript.${_service}.plist"
    _mac_brew_run='brew'
    if type libscript_run_brew >/dev/null 2>&1; then _mac_brew_run='libscript_run_brew'; fi
    case "$_action" in
      start)
        if [ -f "$_plist_usr" ]; then
          launchctl bootstrap "gui/$(id -u)" "$_plist_usr" 2>/dev/null || launchctl load -w "$_plist_usr" 2>/dev/null || true
          launchctl start "com.libscript.${_service}" 2>/dev/null || true
        elif [ -f "$_plist_sys" ]; then
          priv launchctl bootstrap system "$_plist_sys" 2>/dev/null || priv launchctl load -w "$_plist_sys" 2>/dev/null || true
          priv launchctl start "com.libscript.${_service}" 2>/dev/null || true
        elif [ "${LIBSCRIPT_PKG_MGR:-}" = 'port' ] && command -v port >/dev/null 2>&1; then
          priv port load "$_mac_bare" 2>/dev/null || libscript_service_fallback start "$_service"
        elif command -v brew >/dev/null 2>&1 && $_mac_brew_run services list 2>/dev/null | grep -Eq "^(${_service}|${_mac_bare}) "; then
          $_mac_brew_run services start "$_mac_bare" 2>/dev/null || $_mac_brew_run services start "$_service"
        else
          libscript_service_fallback start "$_service"
        fi
        ;;
      stop)
        if [ -f "$_plist_usr" ]; then
          launchctl stop "com.libscript.${_service}" 2>/dev/null || true
        elif [ -f "$_plist_sys" ]; then
          priv launchctl stop "com.libscript.${_service}" 2>/dev/null || true
        elif [ "${LIBSCRIPT_PKG_MGR:-}" = 'port' ] && command -v port >/dev/null 2>&1; then
          priv port unload "$_mac_bare" 2>/dev/null || true
        elif command -v brew >/dev/null 2>&1 && $_mac_brew_run services list 2>/dev/null | grep -Eq "^(${_service}|${_mac_bare})[[:space:]]+started"; then
          $_mac_brew_run services stop "$_mac_bare" 2>/dev/null || $_mac_brew_run services stop "$_service" 2>/dev/null || true
        fi
        libscript_service_fallback stop "$_service" || true
        ;;
      restart|reload)
        libscript_service stop "$_service" || true
        sleep 1
        libscript_service start "$_service"
        ;;
      daemon-reload)
        if [ -f "$_plist_usr" ]; then launchctl unload "$_plist_usr" 2>/dev/null || true; launchctl load -w "$_plist_usr" 2>/dev/null || true; fi
        if [ -f "$_plist_sys" ]; then priv launchctl unload "$_plist_sys" 2>/dev/null || true; priv launchctl load -w "$_plist_sys" 2>/dev/null || true; fi
        ;;
      enable)
        if [ -f "$_plist_usr" ]; then launchctl load -w "$_plist_usr" 2>/dev/null || true; fi
        if [ -f "$_plist_sys" ]; then priv launchctl load -w "$_plist_sys" 2>/dev/null || true; fi
        ;;
      disable)
        if [ -f "$_plist_usr" ]; then launchctl unload -w "$_plist_usr" 2>/dev/null || true; fi
        if [ -f "$_plist_sys" ]; then priv launchctl unload -w "$_plist_sys" 2>/dev/null || true; fi
        ;;
      uninstall)
        libscript_uninstall_service "$_service"
        ;;
      status|is-active)
        if launchctl list 2>/dev/null | grep -q "com.libscript.${_service}"; then
          [ "$_action" = "status" ] && launchctl list | grep "com.libscript.${_service}"
          return 0
        elif launchctl print "system/${_service}" >/dev/null 2>&1 || launchctl list 2>/dev/null | grep -q "${_service}"; then
          return 0
        else
          libscript_service_fallback "$_action" "$_service" "$@"
        fi
        ;;
      logs)
        if [ -f "${LIBSCRIPT_DATA_DIR:-/tmp/data}/${_service}/stdout.log" ]; then
          tail "${@:--n 50}" "${LIBSCRIPT_DATA_DIR:-/tmp/data}/${_service}/stdout.log"
        else
          libscript_service_fallback logs "$_service" "$@"
        fi
        ;;
      health)
        libscript_check_health "$_service" "$@"
        ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi

  # 6. illumos / OmniOS / Solaris SMF (svcadm / svcs)
  if command -v svcadm >/dev/null 2>&1; then
    _fmri="$_service"
    _smf_bare="${_service#libscript_}"
    if ! svcs "$_fmri" >/dev/null 2>&1; then
      if svcs "application/libscript/$_service" >/dev/null 2>&1; then
        _fmri="application/libscript/$_service"
      else
        _ooce_extra=''
        case "$_smf_bare" in
          postgres|postgresql) _ooce_extra='svc:/ooce/database/postgresql-17:default svc:/ooce/database/postgresql-16:default svc:/ooce/database/postgresql-15:default' ;;
          mariadb|mysql) _ooce_extra='svc:/ooce/database/mariadb-114:default svc:/ooce/database/mariadb-1011:default' ;;
          httpd|apache) _ooce_extra='svc:/ooce/server/apache-24:default' ;;
        esac
        # shellcheck disable=SC2086
        for _ooce_try in \
          "svc:/ooce/database/${_smf_bare}:default" \
          "svc:/ooce/server/${_smf_bare}:default" \
          $_ooce_extra; do
          if svcs "$_ooce_try" >/dev/null 2>&1; then
            _fmri="$_ooce_try"
            break
          fi
        done
      fi
    fi
    case "$_action" in
      start|enable)   priv svcadm enable -s "$_fmri" ;;
      stop|disable)   priv svcadm disable -s "$_fmri" ;;
      restart)        priv svcadm restart "$_fmri" ;;
      reload)         priv svcadm refresh "$_fmri" 2>/dev/null || priv svcadm restart "$_fmri" ;;
      daemon-reload)  priv svcadm refresh "svc:/system/manifest-import:default" 2>/dev/null || true ;;
      uninstall)      libscript_uninstall_service "$_service" ;;
      status)         svcs -xv "$_fmri" ;;
      is-active)      [ "$(svcs -H -o state "$_fmri" 2>/dev/null)" = "online" ] ;;
      logs)
        _smf_log=$(svcs -L "$_fmri" 2>/dev/null || true)
        if [ -n "$_smf_log" ] && [ -f "$_smf_log" ]; then
          tail "${@:--n 50}" "$_smf_log"
        else
          log_warn "SMF log file for $_fmri not found."
        fi
        ;;
      health)         libscript_check_health "$_service" "$@" ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi

  # 7. dinit (dinitctl) / runit (sv) / s6 (s6-svc)
  if command -v dinitctl >/dev/null 2>&1 && { [ -d /etc/dinit.d ] || [ "${LIBSCRIPT_INIT_SYSTEM:-}" = "dinit" ]; }; then
    case "$_action" in
      start)         priv dinitctl start "$_service" ;;
      stop)          priv dinitctl stop "$_service" ;;
      restart)       priv dinitctl restart "$_service" ;;
      reload)        priv dinitctl reload "$_service" 2>/dev/null || priv dinitctl restart "$_service" ;;
      daemon-reload) return 0 ;;
      enable)        priv dinitctl enable "$_service" ;;
      disable)       priv dinitctl disable "$_service" ;;
      status)        priv dinitctl status "$_service" ;;
      is-active)     priv dinitctl status "$_service" 2>/dev/null | grep -Eq "STARTED|RUNNING" ;;
      uninstall)     libscript_uninstall_service "$_service" ;;
      logs)          libscript_service_fallback logs "$_service" "$@" ;;
      health)        libscript_check_health "$_service" "$@" ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi
  if command -v sv >/dev/null 2>&1 && [ -d "/etc/service/${_service}" ]; then
    case "$_action" in
      start|enable)   priv sv up "$_service" ;;
      stop|disable)   priv sv down "$_service" ;;
      restart)        priv sv restart "$_service" ;;
      reload)         priv sv reload "$_service" 2>/dev/null || priv sv restart "$_service" ;;
      daemon-reload)  return 0 ;;
      status)         priv sv status "$_service" ;;
      is-active)      priv sv status "$_service" 2>/dev/null | grep -q "^run:" ;;
      uninstall)      libscript_uninstall_service "$_service" ;;
      logs)           libscript_service_fallback logs "$_service" "$@" ;;
      health)         libscript_check_health "$_service" "$@" ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi
  if command -v s6-svc >/dev/null 2>&1 && [ -d "/run/service/${_service}" ]; then
    case "$_action" in
      start|enable)   priv s6-svc -u "/run/service/${_service}" ;;
      stop|disable)   priv s6-svc -d "/run/service/${_service}" ;;
      restart)        priv s6-svc -r "/run/service/${_service}" ;;
      reload)         priv s6-svc -h "/run/service/${_service}" ;;
      daemon-reload)  return 0 ;;
      status)         priv s6-svstat "/run/service/${_service}" ;;
      is-active)      priv s6-svstat "/run/service/${_service}" 2>/dev/null | grep -q "^up " ;;
      uninstall)      libscript_uninstall_service "$_service" ;;
      logs)           libscript_service_fallback logs "$_service" "$@" ;;
      health)         libscript_check_health "$_service" "$@" ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi

  # 8. SysVinit (/etc/init.d/<service> + service / update-rc.d / chkconfig)
  if [ -x "/etc/init.d/${_service}" ] && command -v service >/dev/null 2>&1; then
    case "$_action" in
      start|stop|restart|status) priv service "$_service" "$_action" ;;
      is-active)     priv service "$_service" status >/dev/null 2>&1 ;;
      reload)        priv service "$_service" reload 2>/dev/null || priv service "$_service" restart ;;
      daemon-reload) return 0 ;;
      enable)
        if command -v update-rc.d >/dev/null 2>&1; then
          priv update-rc.d "$_service" defaults
        elif command -v chkconfig >/dev/null 2>&1; then
          priv chkconfig "$_service" on
        fi
        ;;
      disable)
        if command -v update-rc.d >/dev/null 2>&1; then
          priv update-rc.d -f "$_service" remove
        elif command -v chkconfig >/dev/null 2>&1; then
          priv chkconfig "$_service" off
        fi
        ;;
      uninstall) libscript_uninstall_service "$_service" ;;
      logs)
        if [ -f "/var/log/${_service}.log" ]; then
          tail "${@:--n 50}" "/var/log/${_service}.log"
        else
          libscript_service_fallback logs "$_service" "$@"
        fi
        ;;
      health)    libscript_check_health "$_service" "$@" ;;
      *) log_error "Unknown action: $_action"; return 1 ;;
    esac
    return 0
  fi

  # 9. Fallback: POSIX-compatible background process management (PID files)
  libscript_service_fallback "$_action" "$_service" "$@"
}

# ## libscript_check_health
# Executes health probes (HTTP, TCP, or command) against a running service.
libscript_check_health() {
  _service="${1:-}"
  shift || true

  if [ -x "$SCRIPT_DIR/health.sh" ]; then
    "$SCRIPT_DIR/health.sh" "$@" && return 0 || return 1
  fi

  if command -v jq >/dev/null 2>&1 && [ -f "$SCRIPT_DIR/vars.schema.json" ]; then
    _hc_cmd=$(jq -r '.healthcheck // empty' "$SCRIPT_DIR/vars.schema.json")
    if [ -n "$_hc_cmd" ] && [ "$_hc_cmd" != "null" ]; then
      log_info "Running custom healthcheck for $_service..."
      if sh -c "$_hc_cmd"; then
        log_info "$_service is healthy"
        return 0
      else
        log_error "$_service is unhealthy"
        return 1
      fi
    fi
  fi

  log_info "No custom healthcheck found for $_service, checking service status..."
  if libscript_service is-active "$_service" >/dev/null 2>&1; then
    log_info "$_service is active"
    return 0
  fi

  log_error "$_service is NOT healthy"
  return 1
}

if [ "${_svc_was_sourced}" = '0' ] && [ $# -gt 0 ]; then
  unset _svc_was_sourced || true
  libscript_service "$@"
fi

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_svc_caller_dir:-}" ] && SCRIPT_DIR="$_svc_caller_dir"
[ -n "${_svc_caller_this:-}" ] && THIS_FILE="$_svc_caller_this"
unset SCRIPT_NAME _svc_caller_this _svc_caller_dir _svc_was_sourced || true
