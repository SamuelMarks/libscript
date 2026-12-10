#!/bin/sh
# ## Overview
# Provides an abstraction layer over native system package managers. It defines `libscript_depends` for resolving and installing system dependencies, and `libscript_download` for robust file fetching with caching, checksum validation, and signature verification.
# ## Usage
# Source this file to interact consistently with system-level package management and to safely fetch remote artifacts.
set -feu
_pmgr_caller_this="${THIS_FILE:-}"; _pmgr_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "$_pmgr_caller_this" ] && THIS_FILE="$_pmgr_caller_this"
    [ -n "$_pmgr_caller_dir" ] && SCRIPT_DIR="$_pmgr_caller_dir"
    unset SCRIPT_NAME || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

for LIB in "engine/common/log.sh" "engine/common/os_info.sh" "engine/common/priv.sh" "engine/common/pkg_mapper.sh"; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME || true

PKG_MGR_UPDATE_REGISTRY="${PKG_MGR_UPDATE_REGISTRY:-1}"
export PKG_MGR_UPDATE_REGISTRY

# ## libscript_resolve_install_method
# Determines the effective installation method (system, source, prebuilt) for a component.
libscript_resolve_install_method() {
  comp_method_var="${1}_INSTALL_METHOD"
  requested="$(printenv "$comp_method_var" 2>/dev/null || true)"
  : "${requested:=${LIBSCRIPT_DEFAULT_INSTALL_METHOD:-${LIBSCRIPT_GLOBAL_INSTALL_METHOD:-}}}"

  case "${requested}" in
    pkg_mgr:*)
      export LIBSCRIPT_PKG_MGR="${requested#pkg_mgr:}"
      printf '%s\n' 'system'
      return 0
      ;;
    from-source|libscript_native|system)
      printf '%s\n' "$requested"
      return 0
      ;;
    brew|winget|choco|scoop|rapps|nix|guix|spack|vcpkg|conan)
      export LIBSCRIPT_PKG_MGR="$requested"
      printf '%s\n' 'system'
      return 0
      ;;
    *)
      printf '%s\n' 'libscript_native'
      return 0
      ;;
  esac
}

# ## libscript_cmd_avail
# Checks whether a command binary is available on the current PATH.
libscript_cmd_avail() {
  command -v -- "${1}" >/dev/null 2>&1
}

# ## resolve_requested_pkg_mgr
# Resolves an explicit package manager override from component or global variables, normalizing aliases and auto-bootstrapping if needed.
resolve_requested_pkg_mgr() {
  _comp_upper="${1:-}"
  _req_pm=""
  if [ -n "${_comp_upper}" ]; then
    _req_pm="$(printenv "${_comp_upper}_PKG_MGR" 2>/dev/null || true)"
    if [ -z "${_req_pm}" ]; then
      _comp_im="$(printenv "${_comp_upper}_INSTALL_METHOD" 2>/dev/null || true)"
      case "${_comp_im}" in
        pkg_mgr:*) _req_pm="${_comp_im#pkg_mgr:}" ;;
        brew|winget|choco|scoop|rapps|nix|guix|spack|vcpkg|conan) _req_pm="${_comp_im}" ;;
      esac
    fi
  fi
  if [ -z "${_req_pm}" ] && [ -n "${LIBSCRIPT_PKG_MGR:-}" ]; then
    _req_pm="${LIBSCRIPT_PKG_MGR}"
  fi
  if [ -z "${_req_pm}" ]; then
    case "${LIBSCRIPT_DEFAULT_INSTALL_METHOD:-}" in
      pkg_mgr:*) _req_pm="${LIBSCRIPT_DEFAULT_INSTALL_METHOD#pkg_mgr:}" ;;
    esac
  fi
  if [ -z "${_req_pm}" ]; then
    return 1
  fi

  case "${_req_pm}" in
    apt|apt-get) _req_pm="apt-get" ;;
    homebrew|brew) _req_pm="brew" ;;
    macports|port) _req_pm="port" ;;
    chocolatey|choco) _req_pm="choco" ;;
    xbps|xbps-install) _req_pm="xbps" ;;
    libscript|libscript_native) _req_pm="libscript" ;;
  esac

  if [ "${_req_pm}" = 'libscript' ]; then
    PKG_MGR='libscript'
    export PKG_MGR
    return 0
  fi

  _pm_bin="${_req_pm}"
  [ "${_req_pm}" = "xbps" ] && _pm_bin="xbps-install"

  if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" != "1" ] && [ "${_LIBSCRIPT_BOOTSTRAPPING_PKG_MGR:-0}" != "1" ] && ! libscript_cmd_avail "${_pm_bin}"; then
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/${_req_pm}/setup.sh" ]; then
      log_info "Auto-bootstrapping requested package manager '${_req_pm}'..."
      (
        unset SCRIPT_NAME || true
        _LIBSCRIPT_BOOTSTRAPPING_PKG_MGR=1 \
        STACK="" \
        "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install "${_req_pm}" latest
      ) || true
      if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/${_req_pm}/env.sh" ]; then
        SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/${_req_pm}/env.sh"
        export SCRIPT_NAME
        # shellcheck disable=SC1090
        . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
        unset SCRIPT_NAME || true
      fi
    fi
  fi

  PKG_MGR="${_req_pm}"
  export PKG_MGR
  return 0
}

# ## detect_pkg_mgr
# Detects the host operating system native package manager and sets PKG_MGR.
detect_pkg_mgr() {
  if resolve_requested_pkg_mgr "${1:-}"; then
    return 0
  fi
  if [ "${TARGET_OS:-}" = 'msdos' ] || [ "${IS_MSDOS:-0}" = '1' ]; then
    PKG_MGR='libscript'
    export PKG_MGR
    return 0
  fi
  if [ "${TARGET_OS:-}" = 'windows' ]; then
    if libscript_cmd_avail winget; then
      PKG_MGR='winget'
    elif libscript_cmd_avail choco; then
      PKG_MGR='choco'
    elif libscript_cmd_avail scoop; then
      PKG_MGR='scoop'
    else
      PKG_MGR='libscript'
    fi
    export PKG_MGR
    return 0
  fi
  if libscript_cmd_avail apt-get; then
    PKG_MGR='apt-get' # Debian, Ubuntu, and other derivatives
  elif libscript_cmd_avail apk; then
    PKG_MGR='apk' # Alpine Linux and derivatives
  elif libscript_cmd_avail dnf; then
    PKG_MGR='dnf'  # Red Hat and derivatives (preferred over `yum`)
  elif libscript_cmd_avail yum; then
    PKG_MGR='yum'  # Red Hat and derivatives
  elif libscript_cmd_avail pacman; then
    PKG_MGR='pacman'  # MSYS2
  elif libscript_cmd_avail zypper; then
    PKG_MGR='zypper' # OpenSUSE
  elif libscript_cmd_avail emerge; then
    PKG_MGR='emerge'  # Gentoo
  elif libscript_cmd_avail pkgin; then
    PKG_MGR='pkgin' # SmartOS, NetBSD, and illumos pkgsrc
  elif libscript_cmd_avail zap; then
    PKG_MGR='zap'   # Tribblix illumos
  elif libscript_cmd_avail pkg; then
    PKG_MGR='pkg'  # FreeBSD or illumos IPS
  elif libscript_cmd_avail port; then
    PKG_MGR='port'  # MacPorts
  elif libscript_cmd_avail brew; then
    PKG_MGR='brew'  # macOS and (rarely) Linux
  elif libscript_cmd_avail swupd; then
    PKG_MGR='swupd'  # Clear Linux
  elif libscript_cmd_avail xbps-install; then
    PKG_MGR='xbps'  # Void Linux
  elif libscript_cmd_avail eopkg; then
    PKG_MGR='eopkg'  # Solus
  elif libscript_cmd_avail nix; then
    PKG_MGR='nix'
  elif libscript_cmd_avail guix; then
    PKG_MGR='guix'
  elif libscript_cmd_avail spack; then
    PKG_MGR='spack'
  elif libscript_cmd_avail vcpkg; then
    PKG_MGR='vcpkg'
  elif libscript_cmd_avail conan; then
    PKG_MGR='conan'
  elif libscript_cmd_avail pkgx; then
    PKG_MGR='pkgx'
  else
    if [ "${TARGET_OS:-${UNAME_LOWER:-}}" = "darwin" ]; then
      for _brew_dir in "/opt/homebrew/bin" "/usr/local/bin" "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/brew/latest/bin" "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/brew/default/bin"; do
        if [ -x "${_brew_dir}/brew" ]; then
          case ":${PATH}:" in
            *":${_brew_dir}:"*) ;;
            *) PATH="${_brew_dir}:${PATH}"; export PATH ;;
          esac
          PKG_MGR='brew'
          export PKG_MGR
          return 0
        fi
      done
      if [ "${_LIBSCRIPT_BOOTSTRAPPING_PKG_MGR:-0}" != "1" ] && [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/brew/setup.sh" ]; then
        (
          unset SCRIPT_NAME || true
          _LIBSCRIPT_BOOTSTRAPPING_PKG_MGR=1 \
          STACK="" \
          "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/brew/setup.sh"
        ) || true
        if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/brew/env.sh" ]; then
          SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/brew/env.sh"
          export SCRIPT_NAME
          # shellcheck disable=SC1090
          . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
          unset SCRIPT_NAME || true
        fi
        if libscript_cmd_avail brew; then PKG_MGR='brew'; export PKG_MGR; return 0; fi
      fi
    elif [ "${TARGET_OS:-${UNAME_LOWER:-}}" = "reactos" ] || [ "${IS_REACTOS:-0}" = "1" ]; then
      PKG_MGR='rapps'
      export PKG_MGR
      return 0
    elif [ "${TARGET_OS:-${UNAME_LOWER:-}}" = "windows" ] || [ -n "${COMSPEC:-}" ]; then
      if [ "${_LIBSCRIPT_BOOTSTRAPPING_PKG_MGR:-0}" != "1" ] && [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/winget/setup.cmd" ]; then
        _LIBSCRIPT_BOOTSTRAPPING_PKG_MGR=1 "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/winget/setup.cmd" || true
        if libscript_cmd_avail winget; then PKG_MGR='winget'; export PKG_MGR; return 0; fi
      fi
    else
      if [ "${_LIBSCRIPT_BOOTSTRAPPING_PKG_MGR:-0}" != "1" ] && [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/pkgx/setup.sh" ]; then
        (
          unset SCRIPT_NAME || true
          _LIBSCRIPT_BOOTSTRAPPING_PKG_MGR=1 \
          STACK="" \
          "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/pkgx/setup.sh"
        ) || true
        if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/pkgx/env.sh" ]; then
          SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/pkgx/env.sh"
          export SCRIPT_NAME
          # shellcheck disable=SC1090
          . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
          unset SCRIPT_NAME || true
        fi
        if libscript_cmd_avail pkgx; then PKG_MGR='pkgx'; export PKG_MGR; return 0; fi
      fi
    fi
    if [ "${_LIBSCRIPT_BOOTSTRAPPING_PKG_MGR:-0}" = "1" ]; then
      PKG_MGR=''
      export PKG_MGR
      return 0
    fi
    log_error 'No supported package manager found'
    exit 1
  fi
  export PKG_MGR
}

# ## is_installed
# Checks whether a given package is installed on the host or inside LIBSCRIPT_TARGET_SYSROOT.
is_installed() {
  pkg="${1}"
  _pm_root="${LIBSCRIPT_TARGET_SYSROOT:-}"
  if [ "$_pm_root" = "/" ]; then _pm_root=''; fi
  case "${PKG_MGR}" in
    'apk')
      if [ -n "$_pm_root" ]; then apk --root "$_pm_root" info -e "${pkg}" >/dev/null 2>&1; else apk info -e "${pkg}" >/dev/null 2>&1; fi ;;
    'apt'|'apt-get')
      if [ -n "$_pm_root" ]; then dpkg-query --admindir="${_pm_root}/var/lib/dpkg" -W -f='${Status}\n' "${pkg}" 2>/dev/null | grep -q 'install ok installed'; else dpkg-query -W -f='${Status}\n' "${pkg}" 2>/dev/null | grep -q 'install ok installed'; fi ;;
    'brew')               libscript_run_brew list --formula "${pkg}" >/dev/null 2>&1 ;;
    'dnf'|'yum'|'zypper')
      if [ -n "$_pm_root" ]; then rpm --root "$_pm_root" -q "${pkg}" >/dev/null 2>&1; else rpm -q "${pkg}" >/dev/null 2>&1; fi ;;
    'emerge')             eix -I "${pkg}" >/dev/null 2>&1 ;;
    'eopkg')              eopkg list-installed | grep -q '^'"${pkg}"'[[:space:]]' ;;
    'pacman')
      if [ -n "$_pm_root" ]; then pacman --root "$_pm_root" -Q "${pkg}" >/dev/null 2>&1; else pacman -Q "${pkg}" >/dev/null 2>&1; fi ;;
    'pkg')
      if [ "${TARGET_OS:-}" = "sunos" ] || [ "${UNAME:-}" = "SunOS" ]; then
        if [ -n "$_pm_root" ]; then pkg -R "$_pm_root" list -q "${pkg}" >/dev/null 2>&1; else pkg list -q "${pkg}" >/dev/null 2>&1; fi
      else
        if [ -n "$_pm_root" ]; then pkg -r "$_pm_root" info -e "${pkg}" >/dev/null 2>&1; else pkg info -e "${pkg}"; fi
      fi
      ;;
    'pkgin')
      if [ -n "$_pm_root" ] && [ -x "${_pm_root}/opt/local/bin/pkgin" ]; then
        chroot "$_pm_root" /opt/local/bin/pkgin list 2>/dev/null | grep -q "^${pkg}-"
      else
        pkgin list 2>/dev/null | grep -q "^${pkg}-"
      fi
      ;;
    'zap')
      if [ -n "$_pm_root" ]; then
        [ -d "${_pm_root}/var/sadm/pkg/TRIB${pkg}" ] || [ -d "${_pm_root}/var/sadm/pkg/${pkg}" ]
      else
        [ -d "/var/sadm/pkg/TRIB${pkg}" ] || [ -d "/var/sadm/pkg/${pkg}" ]
      fi
      ;;
    'port')               port installed "${pkg}" | grep -q 'active' ;;
    'swupd')              swupd bundle-list | grep -qx "${pkg}" ;;
    'xbps')               xbps-query -Rs '^'"${pkg}"'$' | grep -q '\[installed\]' ;;
    'nix')                nix profile list 2>/dev/null | grep -q "${pkg}" ;;
    'guix')               guix package --list-installed 2>/dev/null | grep -q "^${pkg}[[:space:]]" ;;
    'spack')              spack find "${pkg}" >/dev/null 2>&1 ;;
    'vcpkg')              vcpkg list 2>/dev/null | grep -q "^${pkg}:" ;;
    'conan')              conan list "${pkg}/*" 2>/dev/null | grep -q "${pkg}" ;;
    'pkgx')               command -v "${pkg}" >/dev/null 2>&1 ;;
    'winget')             winget list --exact --id "${pkg}" --accept-source-agreements >/dev/null 2>&1 ;;
    'choco')              choco list --local-only "${pkg}" 2>/dev/null | grep -qi "^${pkg} " ;;
    'scoop')              scoop list "${pkg}" 2>/dev/null | grep -qi "${pkg}" ;;
    'rapps')
      if [ -n "$_pm_root" ]; then
        [ -f "${_pm_root}/libscript/stamps/rapps_${pkg}.stamp" ] || [ -f "${_pm_root}/iso_root/libscript/cache/rapps/${pkg}.stamp" ]
      else
        command -v "${pkg}" >/dev/null 2>&1
      fi
      ;;
    'libscript')
      _ls_chk_home="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}"
      if [ "${TARGET_OS:-}" = 'msdos' ] || [ "${TARGET_OS:-}" = 'windows' ]; then
        if [ -f "${_ls_chk_home}/${pkg}/default/bin/${pkg}.exe" ] || [ -f "${_ls_chk_home}/${pkg}/latest/bin/${pkg}.exe" ]; then
          return 0
        fi
        return 1
      fi
      [ -d "${_ls_chk_home}/${pkg}/default/bin" ] || [ -d "${_ls_chk_home}/${pkg}/latest/bin" ] || command -v "${pkg}" >/dev/null 2>&1
      ;;
    *)
      log_error "is_installed function not implemented for ${PKG_MGR}"
      exit 1 ;;
  esac
}

# ## libscript_is_native_win_dos_port
# Returns 0 if a requested dependency is backed by a dedicated Windows/MS-DOS native component-level package manager.
libscript_is_native_win_dos_port() {
  case "${1:-}" in
    jq|jq-windows|gawk|gawk-windows|awk|busybox|busybox-windows|toybox|toybox-windows|dash|dash-windows|sh|freebsd-usr-bin|freebsd-usr-bin-windows|sed|grep|cut|tr|sort|uniq|wc|head|tail|xargs|find|cmp|diff|patch|bmake|bsdtar|bsdunzip|win-cmd-rs|wincmd|wincheck)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

# ## libscript_install_component_dep
# Installs a dependency via its LibScript component-level package manager and prepends its bin directory to PATH.
libscript_install_component_dep() {
  _lic_req="$1"
  _lic_saved_pm="${PKG_MGR:-}"
  PKG_MGR='libscript'
  export PKG_MGR
  _lic_comp=$(map_package "$_lic_req" 2>/dev/null || printf '%s' "$_lic_req")
  [ -z "$_lic_comp" ] && _lic_comp="$_lic_req"
  PKG_MGR="$_lic_saved_pm"
  export PKG_MGR

  _lic_applet=''
  if [ "$_lic_comp" = 'freebsd-usr-bin' ] && [ "$_lic_req" != 'freebsd-usr-bin' ] && [ "$_lic_req" != 'freebsd-usr-bin-windows' ]; then
    _lic_applet="$_lic_req"
  fi

  _lic_home="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}"
  _lic_bin_check="$_lic_req"
  [ "$_lic_req" = 'jq-windows' ] && _lic_bin_check='jq'
  [ "$_lic_req" = 'gawk-windows' ] && _lic_bin_check='gawk'
  [ "$_lic_req" = 'busybox-windows' ] && _lic_bin_check='busybox'
  [ "$_lic_req" = 'toybox-windows' ] && _lic_bin_check='toybox'
  [ "$_lic_req" = 'dash-windows' ] && _lic_bin_check='dash'
  [ "$_lic_req" = 'win-cmd-rs' ] && _lic_bin_check='wincheck'
  if [ "${FORCE_REINSTALL:-0}" != '1' ]; then
    for _lic_vdir in 'default' 'latest'; do
      if [ "${TARGET_OS:-}" = 'msdos' ] || [ "${TARGET_OS:-}" = 'windows' ]; then
        if [ -f "${_lic_home}/${_lic_comp}/${_lic_vdir}/bin/${_lic_bin_check}.exe" ]; then
          case ":${PATH}:" in
            *":${_lic_home}/${_lic_comp}/${_lic_vdir}/bin:"*) ;;
            *) PATH="${_lic_home}/${_lic_comp}/${_lic_vdir}/bin:${PATH}"; export PATH ;;
          esac
          return 0
        fi
      elif [ -x "${_lic_home}/${_lic_comp}/${_lic_vdir}/bin/${_lic_bin_check}" ]; then
        case ":${PATH}:" in
          *":${_lic_home}/${_lic_comp}/${_lic_vdir}/bin:"*) ;;
          *) PATH="${_lic_home}/${_lic_comp}/${_lic_vdir}/bin:${PATH}"; export PATH ;;
        esac
        return 0
      fi
    done
  fi

  _lic_setup=''
  set +f
  for _lic_cat in "${LIBSCRIPT_ROOT_DIR}/_lib"/*; do
    [ -d "$_lic_cat" ] || continue
    [ "$(basename "$_lic_cat")" = '_common' ] && continue
    if [ -f "${_lic_cat}/${_lic_comp}/setup.sh" ]; then
      _lic_setup="${_lic_cat}/${_lic_comp}/setup.sh"
      break
    fi
  done
  set -f
  if [ -z "$_lic_setup" ]; then
    log_warn "No component-level package manager found for '${_lic_comp}' (requested: '${_lic_req}')"
    return 1
  fi

  if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
    log_info "[DRY-RUN] (libscript:${_lic_comp}) install ${_lic_req} (target=${TARGET_OS:-host})"
    return 0
  fi

  case ":${_LS_ACTIVE_COMP_DEPS:-}:" in
    *":${_lic_comp}:"*)
      return 1
      ;;
  esac
  _lic_next_active="${_LS_ACTIVE_COMP_DEPS:-}:${_lic_comp}:"

  _lic_prefix=$(printf '%s' "$_lic_comp" | tr '[:lower:]-' '[:upper:]_')
  if [ -n "$_lic_applet" ]; then
    (
      unset SCRIPT_NAME || true
      env STACK='' PACKAGE_NAME="${_lic_comp}" _LS_ACTIVE_COMP_DEPS="${_lic_next_active}" LIBSCRIPT_DEFAULT_INSTALL_METHOD='libscript_native' "${_lic_prefix}_INSTALL_METHOD=libscript_native" FREEBSD_USR_BIN_APPLET="$_lic_applet" ACTION='install' "${_lic_setup}"
    ) || return 1
  else
    (
      unset SCRIPT_NAME || true
      env STACK='' PACKAGE_NAME="${_lic_comp}" _LS_ACTIVE_COMP_DEPS="${_lic_next_active}" LIBSCRIPT_DEFAULT_INSTALL_METHOD='libscript_native' "${_lic_prefix}_INSTALL_METHOD=libscript_native" ACTION='install' "${_lic_setup}"
    ) || return 1
  fi

  for _lic_vdir in 'default' 'latest'; do
    if [ -d "${_lic_home}/${_lic_comp}/${_lic_vdir}/bin" ]; then
      case ":${PATH}:" in
        *":${_lic_home}/${_lic_comp}/${_lic_vdir}/bin:"*) ;;
        *) PATH="${_lic_home}/${_lic_comp}/${_lic_vdir}/bin:${PATH}"; export PATH ;;
      esac
      break
    fi
  done
  return 0
}

# ## libscript_run_brew
# Executes Homebrew safely on macOS, dropping root (UID 0) privileges to SUDO_USER, Console user, or prefix owner.
libscript_run_brew() {
  _lrb_bin='brew'
  if ! command -v brew >/dev/null 2>&1; then
    for _lrb_cand in '/opt/homebrew/bin/brew' '/usr/local/bin/brew'; do
      if [ -x "$_lrb_cand" ]; then
        _lrb_bin="$_lrb_cand"
        break
      fi
    done
  fi
  _lrb_uid=$(id -u 2>/dev/null || printf '1000')
  if [ "$_lrb_uid" = '0' ]; then
    _lrb_user="${SUDO_USER:-}"
    if [ -z "$_lrb_user" ] || [ "$_lrb_user" = 'root' ]; then
      if [ -e '/dev/console' ]; then
        _lrb_user=$(stat -f '%Su' '/dev/console' 2>/dev/null || true)
      fi
    fi
    if [ -z "$_lrb_user" ] || [ "$_lrb_user" = 'root' ] || [ "$_lrb_user" = '_mbsetupuser' ]; then
      for _lrb_pfx in '/opt/homebrew/bin/brew' '/opt/homebrew' '/usr/local/Homebrew' '/usr/local/bin/brew'; do
        if [ -e "$_lrb_pfx" ]; then
          _lrb_owner=$(stat -f '%Su' "$_lrb_pfx" 2>/dev/null || true)
          if [ -n "$_lrb_owner" ] && [ "$_lrb_owner" != 'root' ]; then
            _lrb_user="$_lrb_owner"
            break
          fi
        fi
      done
    fi
    if [ -n "$_lrb_user" ] && [ "$_lrb_user" != 'root' ]; then
      priv_as "$_lrb_user" env HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INTERACTIVE=1 "$_lrb_bin" "$@"
      return $?
    fi
  fi
  HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INTERACTIVE=1 "$_lrb_bin" "$@"
}

# ## libscript_detect_omnios_release
# Detects the running or target OmniOS release token (e.g. r151052) from /etc/os-release or /etc/release.
libscript_detect_omnios_release() {
  if [ -n "${LIBSCRIPT_OMNIOS_RELEASE:-}" ]; then
    printf '%s\n' "${LIBSCRIPT_OMNIOS_RELEASE}"
    return 0
  fi
  if [ -f '/etc/os-release' ]; then
    _lor_ver=$(awk -F= '/^VERSION_ID=/ { gsub(/["\r]/, "", $2); print $2; exit }' '/etc/os-release' 2>/dev/null || true)
    if [ -n "$_lor_ver" ]; then
      case "$_lor_ver" in
        r*) printf '%s\n' "$_lor_ver"; return 0 ;;
        *) printf 'r%s\n' "$_lor_ver"; return 0 ;;
      esac
    fi
  fi
  if [ -f '/etc/release' ]; then
    _lor_rel=$(grep -oE 'r[0-9]{6}[a-z]*|bloody' '/etc/release' 2>/dev/null | head -n 1 || true)
    if [ -n "$_lor_rel" ]; then
      printf '%s\n' "$_lor_rel"
      return 0
    fi
  fi
  printf '%s\n' 'r151052'
}

# ## libscript_ensure_omnios_extra_publisher
# Idempotently registers the official OmniOS extra.omnios publisher when ooce/* packages are requested.
libscript_ensure_omnios_extra_publisher() {
  _oep_pkgs="${1:-}"
  [ "${LIBSCRIPT_OMNIOS_EXTRA_PUBLISHER:-1}" != '0' ] || return 0
  case " ${_oep_pkgs} " in
    *' ooce/'*|*' pkg:/ooce/'*) ;;
    *) [ "${RESOLVED_REQUIRES_EXTRA_PUB:-0}" = '1' ] || return 0 ;;
  esac
  _oep_rel=$(libscript_detect_omnios_release)
  if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
    log_info "[DRY-RUN] (pkg-ips) ensure publisher extra.omnios https://pkg.omnios.org/${_oep_rel}/extra/"
    return 0
  fi
  if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ] || [ "${LIBSCRIPT_OFFLINE:-0}" = '1' ]; then
    return 0
  fi
  if command -v pkg >/dev/null 2>&1; then
    if ! pkg publisher extra.omnios >/dev/null 2>&1; then
      log_info "Registering official OmniOS extra.omnios publisher (https://pkg.omnios.org/${_oep_rel}/extra/)..."
      priv pkg set-publisher -g "https://pkg.omnios.org/${_oep_rel}/extra/" extra.omnios || return 1
    fi
  fi
  return 0
}

# ## libscript_depends_via
# Installs one or more packages explicitly using a specified package manager name.
libscript_depends_via() {
  _via_pm="${1}"
  shift
  _saved_pm="${LIBSCRIPT_PKG_MGR:-}"
  export LIBSCRIPT_PKG_MGR="${_via_pm}"
  detect_pkg_mgr ""
  libscript_depends "$@"
  _rc=$?
  export LIBSCRIPT_PKG_MGR="${_saved_pm}"
  return "${_rc}"
}

# ## libscript_depends
# Ensures all specified LibScript component or system package dependencies are installed.
libscript_depends() {
  if [ "${LIBSCRIPT_SKIP_SYSTEM_DEPS:-0}" = "1" ]; then
    log_info 'Skipping system dependencies due to LIBSCRIPT_SKIP_SYSTEM_DEPS=1'
    return 0
  fi
  if [ "${LIBSCRIPT_IMAGE_BUILD:-0}" = "1" ] && [ "${LIBSCRIPT_ALLOW_STUB:-0}" = "1" ]; then
    log_info "[STUB] Skipping system package installation during stub image synthesis: $*"
    return 0
  fi
  if [ -n "${LIBSCRIPT_PKG_MGR:-}" ] || [ -z "${PKG_MGR:-}" ] || { [ "${PKG_MGR:-}" != 'libscript' ] && ! libscript_cmd_avail "${PKG_MGR}"; }; then
    detect_pkg_mgr "${1:-}"
  fi
  pkgs_to_install=''
  for pkg in "$@"; do
    if [ "${PKG_MGR:-}" = 'libscript' ]; then
      if [ "${LIBSCRIPT_FORCE_SYSTEM_PKG_MGR:-0}" = '1' ]; then
        return 1
      fi
      libscript_install_component_dep "${pkg}" || return 1
      continue
    fi
    if { [ "${TARGET_OS:-}" = 'msdos' ] || [ "${TARGET_OS:-}" = 'windows' ]; } && [ "${LIBSCRIPT_FORCE_SYSTEM_PKG_MGR:-0}" != '1' ] && [ -z "${LIBSCRIPT_PKG_MGR:-}" ] && libscript_is_native_win_dos_port "${pkg}"; then
      libscript_install_component_dep "${pkg}" || return 1
      continue
    fi
    mapped_pkgs="$(map_package "${pkg}")" || {
      log_warn "Package \"${pkg}\" not available via package manager \"${PKG_MGR}\""
      return 1
    }
    for mapped_pkg in ${mapped_pkgs}; do
      if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = "1" ] || ! is_installed "${mapped_pkg}"; then
        pkgs_to_install="${pkgs_to_install:+"${pkgs_to_install}" }${mapped_pkg}"
      fi
    done
  done
  if [ -n "${pkgs_to_install}" ]; then
    if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = "1" ]; then
      log_info "[DRY-RUN] (${PKG_MGR}) install ${pkgs_to_install}"
      return 0
    fi
    _lockdir="${TMPDIR:-/tmp}/libscript_pkg_mgr_lock"
    _lock_timeout=30
    _lock_count=0
    while ! mkdir "$_lockdir" 2>/dev/null; do
      if [ -f "$_lockdir/pid" ]; then
        _lpid=$(cat "$_lockdir/pid" 2>/dev/null || true)
        if [ -n "$_lpid" ] && ! kill -0 "$_lpid" 2>/dev/null; then
          rm -rf "$_lockdir" 2>/dev/null || true
          continue
        fi
      fi
      _lock_count=$((_lock_count + 1))
      if [ "$_lock_count" -gt "$_lock_timeout" ]; then
        log_warn "Lock $_lockdir expired or stale; removing and acquiring lock."
        rmdir "$_lockdir" 2>/dev/null || rm -rf "$_lockdir" 2>/dev/null || true
        mkdir "$_lockdir" 2>/dev/null && break
        log_error "Could not acquire package manager lock after ${_lock_timeout}s"
        return 1
      fi
      sleep 1
    done
    printf '%s\n' "$$" > "$_lockdir/pid" 2>/dev/null || true
    
    # Run in a subshell so if it exits early due to set -e, we can still remove the lock
    (
      _install_failed=0
      _pm_sysroot="${LIBSCRIPT_TARGET_SYSROOT:-}"
      if [ "$_pm_sysroot" = "/" ]; then _pm_sysroot=''; fi
      # shellcheck disable=SC2086
      case "${PKG_MGR}" in
        'apt'|'apt-get')
          if [ -n "$_pm_sysroot" ]; then
            mkdir -p "${_pm_sysroot}/var/lib/dpkg" "${_pm_sysroot}/var/cache/apt/archives"
            if [ -x "${_pm_sysroot}/usr/bin/apt-get" ]; then
              priv chroot "$_pm_sysroot" env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get update -qq 2>/dev/null || true
              priv chroot "$_pm_sysroot" env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get install -y --no-install-recommends ${pkgs_to_install} || _install_failed=1
            elif [ -f "${_pm_sysroot}/usr/share/dpkg/cputable" ] && [ -f "${_pm_sysroot}/var/lib/dpkg/status" ]; then
              priv env DEBIAN_FRONTEND=noninteractive apt-get -o RootDir="$_pm_sysroot" install -y --no-install-recommends ${pkgs_to_install} || _install_failed=1
            else
              if [ "${PKG_MGR_UPDATE_REGISTRY}" -eq 1 ] && [ "${LIBSCRIPT_OFFLINE:-0}" != "1" ]; then
                priv env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o Dpkg::Lock::Timeout=120 update -qq 2>/dev/null || true
              fi
              (
                cd "${_pm_sysroot}/var/cache/apt/archives" && env DEBIAN_FRONTEND=noninteractive apt-get download ${pkgs_to_install}
              ) || priv env DEBIAN_FRONTEND=noninteractive apt-get -o Dir::Cache::archives="${_pm_sysroot}/var/cache/apt/archives" install -y --download-only --no-install-recommends ${pkgs_to_install} || _install_failed=1
              if [ "$_install_failed" -eq 0 ]; then
                set +f
                for _deb_f in "${_pm_sysroot}/var/cache/apt/archives"/*.deb; do
                  [ -f "$_deb_f" ] || continue
                  dpkg-deb -x "$_deb_f" "$_pm_sysroot" || _install_failed=1
                done
                set -f
              fi
            fi
          else
            if [ "${PKG_MGR_UPDATE_REGISTRY}" -eq 1 ] && [ "${LIBSCRIPT_OFFLINE:-0}" != "1" ]; then
              priv env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o Dpkg::Lock::Timeout=120 update -qq || true
            fi
            _created_policy_rc=0
            if [ ! -d /run/systemd/system ] && [ "$(ps -p 1 -o comm= 2>/dev/null || true)" != 'systemd' ] && [ ! -f /usr/sbin/policy-rc.d ]; then
              printf '#!/bin/sh\nexit 101\n' | priv tee /usr/sbin/policy-rc.d >/dev/null 2>&1 || true
              priv chmod +x /usr/sbin/policy-rc.d 2>/dev/null || true
              _created_policy_rc=1
            fi
            if [ "${RESOLVED_CHANNEL:-}" = 'universe' ] && [ "${ID:-}" = 'ubuntu' ] && [ "${LIBSCRIPT_OFFLINE:-0}" != '1' ]; then
              if ! grep -Rqs 'universe' /etc/apt/sources.list /etc/apt/sources.list.d 2>/dev/null; then
                if command -v add-apt-repository >/dev/null 2>&1; then
                  priv env DEBIAN_FRONTEND=noninteractive add-apt-repository -y universe >/dev/null 2>&1 || true
                  priv env DEBIAN_FRONTEND=noninteractive apt-get -o Dpkg::Lock::Timeout=120 update -qq 2>/dev/null || true
                fi
              fi
            fi
            _apt_cache="${LIBSCRIPT_APT_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/apt}"
            if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ] && [ -d "$_apt_cache" ]; then
              log_info "Offline mode: installing deb packages from $_apt_cache..."
              priv env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a dpkg -i "$_apt_cache"/*.deb || priv env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o Dpkg::Lock::Timeout=120 -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold install -y --no-install-recommends ${pkgs_to_install} || _install_failed=1
            else
              priv env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o Dpkg::Lock::Timeout=120 -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold install -y --no-install-recommends ${pkgs_to_install} || _install_failed=1
            fi
            if [ "${_created_policy_rc}" -eq 1 ]; then
              priv rm -f /usr/sbin/policy-rc.d 2>/dev/null || true
            fi
          fi ;;
        'apk')
          _apk_root_args=''
          if [ -n "$_pm_sysroot" ]; then
            mkdir -p "${_pm_sysroot}/etc/apk"
            _apk_root_args="--root $_pm_sysroot --initdb"
          fi
          _apk_cache="${LIBSCRIPT_APK_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/apk}"
          if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ] && [ -d "$_apk_cache" ]; then
            log_info "Offline mode: installing apk packages from $_apk_cache..."
            priv apk $_apk_root_args add --allow-untrusted "$_apk_cache"/*.apk || priv apk $_apk_root_args add --no-cache ${pkgs_to_install} || _install_failed=1
          else
            priv apk $_apk_root_args add --no-cache ${pkgs_to_install} || (priv apk $_apk_root_args fix && priv apk $_apk_root_args add --no-cache ${pkgs_to_install}) || _install_failed=1
          fi ;;
        'brew')
          _brew_cache="${LIBSCRIPT_BREW_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/brew}"
          if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ] && [ -d "$_brew_cache" ]; then
            set +f
            libscript_run_brew install "$_brew_cache"/*.bottle.tar.gz 2>/dev/null || libscript_run_brew install ${pkgs_to_install} || _install_failed=1
            set -f
          else
            libscript_run_brew install ${pkgs_to_install} || _install_failed=1
          fi ;;
        'dnf')
          _dnf_root_args=''
          if [ -n "$_pm_sysroot" ]; then
            _dnf_root_args="--installroot=${_pm_sysroot} --releasever=${LIBSCRIPT_RELEASEVER:-9}"
          else
            if [ "${RESOLVED_CHANNEL:-}" = 'crb' ]; then
              priv dnf config-manager --set-enabled crb >/dev/null 2>&1 || priv dnf config-manager --set-enabled powertools >/dev/null 2>&1 || true
            fi
            if [ "${LIBSCRIPT_ALLOW_EPEL:-1}" != '0' ] && { [ "${RESOLVED_REQUIRES_EPEL:-0}" = '1' ] || [ "${LIBSCRIPT_ALLOW_EPEL:-}" = '1' ]; }; then
              if ! rpm -q epel-release >/dev/null 2>&1; then
                priv dnf install -y epel-release >/dev/null 2>&1 || true
              fi
            fi
            if [ -n "${RESOLVED_DNF_MODULE_STREAM:-}" ]; then
              _dnf_mod_name="${RESOLVED_DNF_MODULE_STREAM%%:*}"
              priv dnf module reset -y "$_dnf_mod_name" >/dev/null 2>&1 || true
              priv dnf module enable -y "${RESOLVED_DNF_MODULE_STREAM}" >/dev/null 2>&1 || true
            fi
          fi
          _dnf_cache="${LIBSCRIPT_DNF_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/dnf}"
          if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ] && [ -d "$_dnf_cache" ]; then
            log_info "Offline mode: installing rpm packages from $_dnf_cache..."
            priv dnf $_dnf_root_args install -y --allowerasing "$_dnf_cache"/*.rpm || priv dnf $_dnf_root_args install -y --allowerasing ${pkgs_to_install} || _install_failed=1
          else
            priv dnf $_dnf_root_args install -y --allowerasing ${pkgs_to_install} || _install_failed=1
          fi ;;
        'emerge') priv  emerge --quiet        ${pkgs_to_install} || _install_failed=1 ;;
        'eopkg')  priv  eopkg install -y      ${pkgs_to_install} || _install_failed=1 ;;
        'pacman')
          if [ -n "$_pm_sysroot" ]; then
            priv pacman --root "$_pm_sysroot" -S --noconfirm ${pkgs_to_install} || _install_failed=1
          else
            priv pacman -S --noconfirm ${pkgs_to_install} || _install_failed=1
          fi ;;
        'pkg')
          if [ "${TARGET_OS:-}" = "sunos" ] || [ "${UNAME:-}" = "SunOS" ]; then
            libscript_ensure_omnios_extra_publisher "${pkgs_to_install}" || true
            _omnios_p5p="${LIBSCRIPT_OMNIOS_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/omnios/repo.p5p}"
            if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ] && [ -f "$_omnios_p5p" ]; then
              if [ -n "$_pm_sysroot" ]; then
                priv pkg -R "$_pm_sysroot" install -g "$_omnios_p5p" --accept ${pkgs_to_install} || _install_failed=1
              else
                priv pkg install -g "$_omnios_p5p" --accept ${pkgs_to_install} || _install_failed=1
              fi
            elif [ -n "$_pm_sysroot" ]; then
              priv pkg -R "$_pm_sysroot" install --accept ${pkgs_to_install} || _install_failed=1
            else
              priv pkg install --accept ${pkgs_to_install} || _install_failed=1
            fi
          else
            _fbsd_cache="${LIBSCRIPT_FREEBSD_PKG_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/freebsd-pkg}"
            if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ] && [ -d "$_fbsd_cache" ]; then
              set +f
              if [ -n "$_pm_sysroot" ]; then
                priv pkg -r "$_pm_sysroot" add "$_fbsd_cache"/*.pkg 2>/dev/null || priv pkg -r "$_pm_sysroot" install -y ${pkgs_to_install} || _install_failed=1
              else
                priv pkg add "$_fbsd_cache"/*.pkg 2>/dev/null || priv pkg install -y ${pkgs_to_install} || _install_failed=1
              fi
              set -f
            elif [ -n "$_pm_sysroot" ]; then
              priv pkg -r "$_pm_sysroot" install -y ${pkgs_to_install} || _install_failed=1
            else
              priv pkg install -y ${pkgs_to_install} || _install_failed=1
            fi
          fi
          ;;
        'pkgin')
          if [ -n "$_pm_sysroot" ] && [ -x "${_pm_sysroot}/opt/local/bin/pkgin" ]; then
            priv chroot "$_pm_sysroot" /opt/local/bin/pkgin -y install ${pkgs_to_install} || _install_failed=1
          else
            priv pkgin -y install ${pkgs_to_install} || _install_failed=1
          fi
          ;;
        'zap')
          if [ -n "$_pm_sysroot" ]; then
            priv zap -R "$_pm_sysroot" install ${pkgs_to_install} || _install_failed=1
          else
            priv zap install ${pkgs_to_install} || _install_failed=1
          fi
          ;;
        'port')   priv  port install          ${pkgs_to_install} || _install_failed=1 ;;
        'swupd')  priv  swupd bundle-add      ${pkgs_to_install} || _install_failed=1 ;;
        'xbps')
          if [ -n "$_pm_sysroot" ]; then
            priv xbps-install -r "$_pm_sysroot" -Sy ${pkgs_to_install} || _install_failed=1
          else
            priv xbps-install -Sy ${pkgs_to_install} || _install_failed=1
          fi ;;
        'yum')
          if [ -n "$_pm_sysroot" ]; then
            priv yum --installroot="$_pm_sysroot" install -y ${pkgs_to_install} || _install_failed=1
          else
            if ! rpm -q epel-release >/dev/null 2>&1; then
              priv yum install -y epel-release >/dev/null 2>&1 || true
            fi
            priv yum install -y ${pkgs_to_install} || _install_failed=1
          fi ;;
        'zypper')
          if [ -n "$_pm_sysroot" ]; then
            priv zypper --root "$_pm_sysroot" install -y ${pkgs_to_install} || _install_failed=1
          else
            priv zypper install -y ${pkgs_to_install} || _install_failed=1
          fi ;;
        'nix')
          for _npkg in ${pkgs_to_install}; do
            nix profile install "nixpkgs#${_npkg}" || _install_failed=1
          done
          ;;
        'guix')   guix install                ${pkgs_to_install} || _install_failed=1 ;;
        'spack')  spack install               ${pkgs_to_install} || _install_failed=1 ;;
        'vcpkg')  vcpkg install               ${pkgs_to_install} || _install_failed=1 ;;
        'conan')  conan install --requires="${pkgs_to_install}" --build=missing || _install_failed=1 ;;
        'pkgx')   pkgx install                ${pkgs_to_install} || _install_failed=1 ;;
        'winget')
          for _wg_id in ${pkgs_to_install}; do
            if winget list --exact --id "${_wg_id}" --accept-source-agreements >/dev/null 2>&1; then
              log_info "[REUSE] WinGet package '${_wg_id}' is already installed."
            else
              _wg_rc=0
              winget install --exact --id "${_wg_id}" --accept-package-agreements --accept-source-agreements --disable-interactivity --silent || _wg_rc=$?
              if [ "$_wg_rc" -ne 0 ] && [ "$_wg_rc" -ne -1978335189 ] && [ "$_wg_rc" -ne 2316632107 ]; then
                _install_failed=1
              fi
            fi
          done ;;
        'choco')  choco install --yes --no-progress ${pkgs_to_install} || _install_failed=1 ;;
        'scoop')  scoop install               ${pkgs_to_install} || _install_failed=1 ;;
        'rapps')
          for _rpkg in ${pkgs_to_install}; do
            if [ -n "$_pm_sysroot" ] && [ -x "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/rapps/cli.sh" ]; then
              "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/rapps/cli.sh" prefetch "${_rpkg}" --dest="${_pm_sysroot}/libscript/cache/rapps" || _install_failed=1
            elif libscript_cmd_avail rapps.exe; then
              rapps.exe /install "${_rpkg}" || _install_failed=1
            elif [ -x "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/rapps/cli.sh" ]; then
              "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/rapps/cli.sh" install "${_rpkg}" || _install_failed=1
            else
              _install_failed=1
            fi
          done
          ;;
        'libscript')
          for _ls_pkg in ${pkgs_to_install}; do
            libscript_install_component_dep "${_ls_pkg}" || _install_failed=1
          done
          ;;
        *)
          log_error "libscript_depends function not implemented for ${PKG_MGR}"
          exit 1
          ;;
      esac
      exit "$_install_failed"
    )
    _install_failed=$?

    rm -rf "$_lockdir" 2>/dev/null || true
    if [ "$_install_failed" -ne 0 ]; then
      return 1
    fi
  fi
}

# ## depends
# Shorthand alias for libscript_depends resolving system or component-level dependencies.
depends() {
  libscript_depends "$@"
}

# ## libscript_are_distro_pkgs_installed
# Returns 0 ("true") if all concrete native packages ($2) are already installed under package manager ($1).
libscript_are_distro_pkgs_installed() {
  _adp_pm="$1"
  _adp_pkgs="${2:-}"
  [ -n "$_adp_pkgs" ] || return 1
  if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
    if [ "${LIBSCRIPT_MOCK_PREEXISTING_INSTALLED:-0}" = '1' ]; then
      return 0
    fi
    return 1
  fi
  _adp_saved_pm="${PKG_MGR:-}"
  PKG_MGR="$_adp_pm"
  [ "$PKG_MGR" = 'pkg-ips' ] && PKG_MGR='pkg'
  [ "$PKG_MGR" = 'pkg-freebsd' ] && PKG_MGR='pkg'
  export PKG_MGR
  _adp_all=1
  for _adp_p in $_adp_pkgs; do
    if ! is_installed "$_adp_p" >/dev/null 2>&1; then
      _adp_all=0
      break
    fi
  done
  PKG_MGR="$_adp_saved_pm"
  export PKG_MGR
  [ "$_adp_all" -eq 1 ]
}

# ## libscript_install_distro_pkgs
# Idempotently installs already-resolved concrete native package names ($2) via package manager ($1).
libscript_install_distro_pkgs() {
  _idp_pm="$1"
  _idp_pkgs="${2:-}"
  [ -n "$_idp_pkgs" ] || return 1
  _idp_real_pm="$_idp_pm"
  case "$_idp_real_pm" in
    pkg-ips|pkg-freebsd) _idp_real_pm='pkg' ;;
  esac
  _idp_saved_pm="${PKG_MGR:-}"
  PKG_MGR="$_idp_real_pm"
  export PKG_MGR

  if [ "$_idp_pm" = 'pkg-ips' ]; then
    libscript_ensure_omnios_extra_publisher "$_idp_pkgs" || true
  fi
  if [ "$_idp_real_pm" = 'dnf' ] && [ -n "${RESOLVED_DNF_MODULE_STREAM:-}" ]; then
    if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
      log_info "[DRY-RUN] (dnf) module enable -y ${RESOLVED_DNF_MODULE_STREAM}"
    elif [ -z "${LIBSCRIPT_TARGET_SYSROOT:-}" ] || [ "${LIBSCRIPT_TARGET_SYSROOT}" = '/' ]; then
      _idp_mod="${RESOLVED_DNF_MODULE_STREAM%%:*}"
      priv dnf module reset -y "$_idp_mod" >/dev/null 2>&1 || true
      priv dnf module enable -y "${RESOLVED_DNF_MODULE_STREAM}" >/dev/null 2>&1 || true
    fi
  fi
  if [ "$_idp_real_pm" = 'dnf' ] && [ "${RESOLVED_REQUIRES_EPEL:-0}" = '1' ] && [ "${LIBSCRIPT_ALLOW_EPEL:-1}" = '0' ]; then
    log_error "Package(s) '${_idp_pkgs}' require EPEL on Rocky/RHEL, which is disabled via LIBSCRIPT_ALLOW_EPEL=0."
    PKG_MGR="$_idp_saved_pm"
    export PKG_MGR
    return 1
  fi

  _idp_missing=''
  for _idp_p in $_idp_pkgs; do
    if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
      if [ "${LIBSCRIPT_MOCK_PREEXISTING_INSTALLED:-0}" != '1' ]; then
        _idp_missing="${_idp_missing:+${_idp_missing} }${_idp_p}"
      fi
    elif ! is_installed "$_idp_p" >/dev/null 2>&1; then
      _idp_missing="${_idp_missing:+${_idp_missing} }${_idp_p}"
    fi
  done

  if [ -z "$_idp_missing" ]; then
    log_info "[REUSE] Native ${_idp_pm} package(s) already installed: ${_idp_pkgs}"
    PKG_MGR="$_idp_saved_pm"
    export PKG_MGR
    return 0
  fi

  if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
    _idp_sys_note=''
    if [ -n "${LIBSCRIPT_TARGET_SYSROOT:-}" ] && [ "${LIBSCRIPT_TARGET_SYSROOT}" != '/' ]; then
      [ "$_idp_pm" = 'pkg-freebsd' ] && _idp_sys_note=" -r ${LIBSCRIPT_TARGET_SYSROOT}"
      [ "$_idp_pm" = 'pkg-ips' ] && _idp_sys_note=" -R ${LIBSCRIPT_TARGET_SYSROOT}"
    fi
    log_info "[DRY-RUN] (${_idp_pm}${_idp_sys_note}) install ${_idp_missing}"
    PKG_MGR="$_idp_saved_pm"
    export PKG_MGR
    return 0
  fi

  # Perform actual installation using the same native PKG_MGR backend
  _idp_rc=0
  _idp_sysroot="${LIBSCRIPT_TARGET_SYSROOT:-}"
  [ "$_idp_sysroot" = '/' ] && _idp_sysroot=''
  # shellcheck disable=SC2086
  case "$_idp_real_pm" in
    apt|apt-get)
      _idp_pol=0
      if [ -z "$_idp_sysroot" ] && [ ! -d /run/systemd/system ] && [ ! -f /usr/sbin/policy-rc.d ]; then
        printf '#!/bin/sh\nexit 101\n' | priv tee /usr/sbin/policy-rc.d >/dev/null 2>&1 || true
        priv chmod +x /usr/sbin/policy-rc.d 2>/dev/null || true
        _idp_pol=1
      fi
      _idp_apt_cache="${LIBSCRIPT_APT_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/apt}"
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ] || { [ "${LIBSCRIPT_OFFLINE:-0}" = '1' ] && [ -d "$_idp_apt_cache" ]; }; then
        set +f
        priv env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a dpkg -i "$_idp_apt_cache"/*.deb || _idp_rc=1
        set -f
      else
        if [ "${PKG_MGR_UPDATE_REGISTRY:-1}" -eq 1 ] && [ "${LIBSCRIPT_OFFLINE:-0}" != '1' ]; then
          priv env DEBIAN_FRONTEND=noninteractive apt-get -o Dpkg::Lock::Timeout=120 update -qq || true
        fi
        priv env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o Dpkg::Lock::Timeout=120 -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold install -y --no-install-recommends ${_idp_missing} || _idp_rc=1
      fi
      if [ "$_idp_pol" -eq 1 ]; then
        priv rm -f /usr/sbin/policy-rc.d 2>/dev/null || true
      fi
      ;;
    apk)
      _idp_apk_args=''
      [ -n "$_idp_sysroot" ] && _idp_apk_args="--root $_idp_sysroot --initdb"
      _idp_apk_cache="${LIBSCRIPT_APK_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/apk}"
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ] || { [ "${LIBSCRIPT_OFFLINE:-0}" = '1' ] && [ -d "$_idp_apk_cache" ]; }; then
        set +f
        priv apk $_idp_apk_args add --no-network --allow-untrusted "$_idp_apk_cache"/*.apk || _idp_rc=1
        set -f
      else
        priv apk $_idp_apk_args add --no-cache ${_idp_missing} || _idp_rc=1
      fi
      ;;
    dnf|yum)
      _idp_dnf_args=''
      [ -n "$_idp_sysroot" ] && _idp_dnf_args="--installroot=${_idp_sysroot} --releasever=${LIBSCRIPT_RELEASEVER:-9}"
      _idp_dnf_cache="${LIBSCRIPT_DNF_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/dnf}"
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ] || { [ "${LIBSCRIPT_OFFLINE:-0}" = '1' ] && [ -d "$_idp_dnf_cache" ]; }; then
        set +f
        priv dnf $_idp_dnf_args install -y --disablerepo='*' --allowerasing "$_idp_dnf_cache"/*.rpm || _idp_rc=1
        set -f
      else
        [ "${RESOLVED_CHANNEL:-}" = 'crb' ] && [ -z "$_idp_sysroot" ] && { priv dnf config-manager --set-enabled crb >/dev/null 2>&1 || true; }
        if [ "${LIBSCRIPT_ALLOW_EPEL:-1}" != '0' ] && [ "${RESOLVED_REQUIRES_EPEL:-0}" = '1' ] && [ -z "$_idp_sysroot" ]; then
          rpm -q epel-release >/dev/null 2>&1 || priv dnf install -y epel-release >/dev/null 2>&1 || true
        fi
        priv dnf $_idp_dnf_args install -y --allowerasing ${_idp_missing} || _idp_rc=1
      fi
      ;;
    brew)
      _idp_brew_cache="${LIBSCRIPT_BREW_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/brew}"
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ] || { [ "${LIBSCRIPT_OFFLINE:-0}" = '1' ] && [ -d "$_idp_brew_cache" ]; }; then
        set +f
        libscript_run_brew install --offline "$_idp_brew_cache"/*.bottle.tar.gz 2>/dev/null || libscript_run_brew install "$_idp_brew_cache"/*.bottle.tar.gz || _idp_rc=1
        set -f
      else
        libscript_run_brew install ${_idp_missing} || _idp_rc=1
      fi
      ;;
    port)
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ]; then
        priv port -N -o install ${_idp_missing} || _idp_rc=1
      else
        priv port -N install ${_idp_missing} || _idp_rc=1
      fi
      ;;
    pkg)
      if [ "$_idp_pm" = 'pkg-ips' ] || [ "${TARGET_OS:-}" = 'sunos' ] || [ "${UNAME:-}" = 'SunOS' ]; then
        _idp_p5p="${LIBSCRIPT_OMNIOS_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/omnios/repo.p5p}"
        if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ] || { [ "${LIBSCRIPT_OFFLINE:-0}" = '1' ] && [ -f "$_idp_p5p" ]; }; then
          if [ -n "$_idp_sysroot" ]; then priv pkg -R "$_idp_sysroot" install -g "$_idp_p5p" --accept ${_idp_missing} || _idp_rc=1; else priv pkg install -g "$_idp_p5p" --accept ${_idp_missing} || _idp_rc=1; fi
        elif [ -n "$_idp_sysroot" ]; then
          priv pkg -R "$_idp_sysroot" install --accept ${_idp_missing} || _idp_rc=1
        else
          priv pkg install --accept ${_idp_missing} || _idp_rc=1
        fi
        if [ "$_idp_rc" -eq 0 ] && [ -n "${RESOLVED_IPS_MEDIATOR:-}" ] && [ -n "${_VR_MAJOR:-}" ]; then
          priv pkg set-mediator -V "${_VR_MAJOR}" "${RESOLVED_IPS_MEDIATOR}" >/dev/null 2>&1 || true
        fi
      else
        _idp_fbsd_cache="${LIBSCRIPT_FREEBSD_PKG_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/freebsd-pkg}"
        if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ] || { [ "${LIBSCRIPT_OFFLINE:-0}" = '1' ] && [ -d "$_idp_fbsd_cache" ]; }; then
          set +f
          if [ -n "$_idp_sysroot" ]; then priv pkg -r "$_idp_sysroot" add "$_idp_fbsd_cache"/*.pkg || _idp_rc=1; else priv pkg add "$_idp_fbsd_cache"/*.pkg || _idp_rc=1; fi
          set -f
        elif [ -n "$_idp_sysroot" ]; then
          priv pkg -r "$_idp_sysroot" install -y ${_idp_missing} || _idp_rc=1
        else
          priv pkg install -y ${_idp_missing} || _idp_rc=1
        fi
      fi
      ;;
    pkgin)
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ]; then
        priv pkgin -y -l install ${_idp_missing} || _idp_rc=1
      else
        priv pkgin -y install ${_idp_missing} || _idp_rc=1
      fi
      ;;
    winget)
      _idp_wg_cache="${LIBSCRIPT_WINGET_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/winget}"
      for _idp_w in $_idp_missing; do
        _idp_wrc=0
        if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ]; then
          if [ -f "${_idp_wg_cache}/${_idp_w}.yaml" ]; then
            winget install --manifest "${_idp_wg_cache}/${_idp_w}.yaml" --accept-package-agreements --accept-source-agreements --disable-interactivity --silent || _idp_wrc=$?
          else
            log_error "Offline WinGet manifest missing for ${_idp_w} in ${_idp_wg_cache}"
            _idp_wrc=1
          fi
        else
          winget install --exact --id "$_idp_w" --accept-package-agreements --accept-source-agreements --disable-interactivity --silent || _idp_wrc=$?
        fi
        if [ "$_idp_wrc" -ne 0 ] && [ "$_idp_wrc" -ne -1978335189 ] && [ "$_idp_wrc" -ne 2316632107 ]; then
          _idp_rc=1
        fi
      done
      ;;
    choco)
      _idp_choco_cache="${LIBSCRIPT_CHOCO_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/choco}"
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ]; then
        choco install --yes --no-progress --source "$_idp_choco_cache" ${_idp_missing} || _idp_rc=1
      else
        choco install --yes --no-progress ${_idp_missing} || _idp_rc=1
      fi
      ;;
    scoop)
      _idp_scoop_cache="${LIBSCRIPT_SCOOP_CACHE:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache}/scoop}"
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ]; then
        SCOOP_CACHE="$_idp_scoop_cache" scoop install --no-update-scoop ${_idp_missing} || _idp_rc=1
      else
        scoop install ${_idp_missing} || _idp_rc=1
      fi
      ;;
    *)
      _idp_rc=1
      ;;
  esac
  PKG_MGR="$_idp_saved_pm"
  export PKG_MGR
  return "$_idp_rc"
}

# ## libscript_prefetch_distro_pkgs
# Prefetches concrete native packages ($4) for platform ($1) and package manager ($2) into offline cache directory ($3).
libscript_prefetch_distro_pkgs() {
  _pdp_plat="$1"
  _pdp_pm="$2"
  _pdp_dir="$3"
  _pdp_pkgs="$4"
  [ -n "$_pdp_pkgs" ] || return 0
  mkdir -p "$_pdp_dir"
  # shellcheck disable=SC2086
  case "$_pdp_plat" in
    debian|ubuntu)
      (cd "$_pdp_dir" && apt-get download $_pdp_pkgs) || priv env DEBIAN_FRONTEND=noninteractive apt-get install -y --download-only -o Dir::Cache::archives="$_pdp_dir" $_pdp_pkgs
      ;;
    alpine)
      apk fetch --recursive -o "$_pdp_dir" $_pdp_pkgs
      ;;
    rocky|rhel|almalinux|fedora)
      dnf download --resolve --alldeps --destdir="$_pdp_dir" $_pdp_pkgs
      ;;
    freebsd)
      priv pkg fetch -y -d -o "$_pdp_dir" $_pdp_pkgs
      priv pkg repo "$_pdp_dir" >/dev/null 2>&1 || true
      ;;
    omnios|sunos|illumos)
      _pdp_rel="${LIBSCRIPT_OMNIOS_RELEASE:-r151052}"
      _pdp_p5p="${_pdp_dir}/repo.p5p"
      for _op in $_pdp_pkgs; do
        case "$_op" in
          ooce/*|pkg:/ooce/*) pkgrecv -s "https://pkg.omnios.org/${_pdp_rel}/extra/" -a -d "$_pdp_p5p" --recursive "$_op" ;;
          *) pkgrecv -s "https://pkg.omnios.org/${_pdp_rel}/core" -a -d "$_pdp_p5p" --recursive "$_op" ;;
        esac
      done
      ;;
    macos|darwin)
      if [ "$_pdp_pm" = 'port' ]; then
        priv port -N fetch $_pdp_pkgs
      else
        _pdp_bottle_tag=''
        [ -n "${LIBSCRIPT_BREW_BOTTLE_TAG:-}" ] && _pdp_bottle_tag="--bottle-tag=${LIBSCRIPT_BREW_BOTTLE_TAG}"
        HOMEBREW_CACHE="$_pdp_dir" libscript_run_brew fetch --deps $_pdp_bottle_tag $_pdp_pkgs
      fi
      ;;
    windows)
      for _wp in $_pdp_pkgs; do
        winget download --exact --id "$_wp" -d "$_pdp_dir" --accept-package-agreements --accept-source-agreements --disable-interactivity
      done
      ;;
  esac
}

# ## libscript_uninstall_distro_pkgs
# Removes concrete native packages ($2) via package manager ($1) when not marked preexisting in install_receipt.json.
libscript_uninstall_distro_pkgs() {
  _udp_pm="$1"
  _udp_pkgs="${2:-}"
  [ -n "$_udp_pkgs" ] || return 0
  if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
    log_info "[DRY-RUN] (${_udp_pm}) uninstall ${_udp_pkgs}"
    return 0
  fi
  # shellcheck disable=SC2086
  case "$_udp_pm" in
    apt|apt-get) priv env DEBIAN_FRONTEND=noninteractive apt-get remove -y ${_udp_pkgs} || true ;;
    apk) priv apk del ${_udp_pkgs} || true ;;
    dnf|yum) priv dnf remove -y ${_udp_pkgs} || true ;;
    brew) libscript_run_brew uninstall --formula ${_udp_pkgs} || true ;;
    port) priv port -N uninstall ${_udp_pkgs} || true ;;
    pkg-ips) priv pkg uninstall ${_udp_pkgs} || true ;;
    pkg-freebsd|pkg)
      if [ "${TARGET_OS:-}" = 'sunos' ] || [ "${UNAME:-}" = 'SunOS' ]; then
        priv pkg uninstall ${_udp_pkgs} || true
      else
        priv pkg delete -y ${_udp_pkgs} || true
      fi
      ;;
    pkgin) priv pkgin -y remove ${_udp_pkgs} || true ;;
    winget)
      for _udp_w in $_udp_pkgs; do
        winget uninstall --exact --id "$_udp_w" --silent --accept-source-agreements --disable-interactivity || true
      done
      ;;
    choco) choco uninstall --yes --no-progress ${_udp_pkgs} || true ;;
    scoop) scoop uninstall ${_udp_pkgs} || true ;;
  esac
  return 0
}

# ## libscript_resolve_gh_token
# Returns GITHUB_TOKEN or GH_TOKEN when available for authenticated GitHub API requests.
libscript_resolve_gh_token() {
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    printf '%s\n' "${GITHUB_TOKEN}"
    return 0
  fi
  if [ -n "${GH_TOKEN:-}" ]; then
    printf '%s\n' "${GH_TOKEN}"
    return 0
  fi
  return 1
}

# ## libscript_download_github_authenticated
# Bypasses unauthenticated github.com web edge rate limits (HTTP 403/429) via gh CLI, GitHub REST API release assets, or codeload.github.com.
libscript_download_github_authenticated() {
  _gda_url="${1:-}"
  _gda_dest="${2:-}"
  _gda_dl_dir="${3:-}"
  case "${_gda_url}" in
    https://github.com/*/*/releases/download/*/*)
      _gda_rest="${_gda_url#https://github.com/}"
      _gda_owner="${_gda_rest%%/*}"
      _gda_rest="${_gda_rest#*/}"
      _gda_repo="${_gda_rest%%/*}"
      _gda_rest="${_gda_rest#*/releases/download/}"
      _gda_tag="${_gda_rest%%/*}"
      _gda_asset="${_gda_rest#*/}"
      _gda_asset="${_gda_asset%%\?*}"
      _gda_tok=$(libscript_resolve_gh_token || true)
      if command -v gh >/dev/null 2>&1; then
        if [ -n "${_gda_tok}" ] || gh auth status >/dev/null 2>&1; then
          rm -f "${_gda_dest}" "${_gda_dl_dir}/${_gda_asset}"
          if GH_TOKEN="${_gda_tok:-${GH_TOKEN:-}}" gh release download "${_gda_tag}" -R "${_gda_owner}/${_gda_repo}" -p "${_gda_asset}" -D "${_gda_dl_dir}" --clobber >/dev/null 2>&1; then
            if [ "${_gda_dl_dir}/${_gda_asset}" != "${_gda_dest}" ] && [ -s "${_gda_dl_dir}/${_gda_asset}" ]; then
              mv -f "${_gda_dl_dir}/${_gda_asset}" "${_gda_dest}"
            fi
            [ -s "${_gda_dest}" ] && return 0
          fi
        fi
      fi
      if [ -n "${_gda_tok}" ] && command -v curl >/dev/null 2>&1; then
        _gda_api_base="${LIBSCRIPT_GITHUB_API_BASE:-https://api.github.com}"
        _gda_rel_json=$(curl -fsSL -A 'libscript/1.0' -H 'Accept: application/vnd.github+json' -H "Authorization: Bearer ${_gda_tok}" "${_gda_api_base}/repos/${_gda_owner}/${_gda_repo}/releases/tags/${_gda_tag}" 2>/dev/null || true)
        if [ -n "${_gda_rel_json}" ]; then
          _gda_asset_api=''
          if command -v jq >/dev/null 2>&1; then
            _gda_asset_api=$(printf '%s\n' "${_gda_rel_json}" | jq -r --arg n "${_gda_asset}" '.assets[]? | select(.name == $n) | .url' 2>/dev/null | head -n 1 || true)
          fi
          if [ -z "${_gda_asset_api}" ]; then
            _gda_asset_api=$(printf '%s\n' "${_gda_rel_json}" | awk -v target="${_gda_asset}" '
              BEGIN { RS="\\{"; last_u="" }
              {
                if (match($0, /"url"[[:space:]]*:[[:space:]]*"[^"]+\/releases\/assets\/[0-9]+"/)) {
                  s = substr($0, RSTART, RLENGTH)
                  sub(/^"url"[[:space:]]*:[[:space:]]*"/, "", s)
                  sub(/"$/, "", s)
                  last_u = s
                }
                if (match($0, /"name"[[:space:]]*:[[:space:]]*"[^"]+"/)) {
                  s = substr($0, RSTART, RLENGTH)
                  sub(/^"name"[[:space:]]*:[[:space:]]*"/, "", s)
                  sub(/"$/, "", s)
                  if (s == target && last_u != "") {
                    print last_u
                    exit
                  }
                }
              }
            ' || true)
          fi
          if [ -n "${_gda_asset_api}" ]; then
            rm -f "${_gda_dest}"
            if curl -fsSL -A 'libscript/1.0' -H 'Accept: application/octet-stream' -H "Authorization: Bearer ${_gda_tok}" -o "${_gda_dest}" "${_gda_asset_api}" && [ -s "${_gda_dest}" ]; then
              return 0
            fi
          fi
        fi
      fi
      ;;
    https://github.com/*/*/archive/*)
      if command -v curl >/dev/null 2>&1; then
        _gda_rest="${_gda_url#https://github.com/}"
        _gda_owner="${_gda_rest%%/*}"
        _gda_rest="${_gda_rest#*/}"
        _gda_repo="${_gda_rest%%/*}"
        _gda_arch="${_gda_rest#*/archive/}"
        _gda_arch="${_gda_arch%%\?*}"
        _gda_codeload=''
        case "${_gda_arch}" in
          *.tar.gz)
            _gda_ref="${_gda_arch%.tar.gz}"
            _gda_codeload="https://codeload.github.com/${_gda_owner}/${_gda_repo}/tar.gz/${_gda_ref}"
            ;;
          *.zip)
            _gda_ref="${_gda_arch%.zip}"
            _gda_codeload="https://codeload.github.com/${_gda_owner}/${_gda_repo}/zip/${_gda_ref}"
            ;;
        esac
        if [ -n "${_gda_codeload}" ]; then
          _gda_tok=$(libscript_resolve_gh_token || true)
          rm -f "${_gda_dest}"
          if [ -n "${_gda_tok}" ]; then
            if curl -fsSL -A 'libscript/1.0' -H "Authorization: Bearer ${_gda_tok}" -o "${_gda_dest}" "${_gda_codeload}" && [ -s "${_gda_dest}" ]; then
              return 0
            fi
          fi
          rm -f "${_gda_dest}"
          if curl -fsSL -A 'libscript/1.0' -o "${_gda_dest}" "${_gda_codeload}" && [ -s "${_gda_dest}" ]; then
            return 0
          fi
        fi
      fi
      ;;
  esac
  return 1
}

# ## libscript_download
# Unified Caching Downloader for remote artifacts.
libscript_download() {
  export url="${1:-}"
  dest="${2:-}"
  provided_checksum="${3:-}"
  auth_header="${4:-${LIBSCRIPT_DOWNLOAD_AUTH_HEADER:-}}"

  if [ -z "$url" ]; then
    printf 'Error: URL required for libscript_download\n' >&2
    return 1
  fi

  if [ -z "$dest" ]; then dest="$(basename "$url")"; fi

  # 1. Checksum Resolution
  checksum_db="${LIBSCRIPT_CHECKSUM_DB:-${LIBSCRIPT_ROOT_DIR}/_lib/checksums.txt}"
  expected_checksum="$provided_checksum"
  checksum_from_db=0

  if [ -z "$expected_checksum" ] && [ -f "$checksum_db" ]; then
    db_match="$(grep -F "$url" "$checksum_db" | head -n 1 | awk '{print $2}' || true)"
    if [ -n "$db_match" ]; then
        expected_checksum="$db_match"
        checksum_from_db=1
    fi
  fi

  # Dynamic Checksum Fetching
  if [ "${LIBSCRIPT_OFFLINE:-0}" != "1" ] && [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" != "1" ]; then
    if [ -z "$expected_checksum" ] && [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/fetch_checksum.sh" ]; then
        fetched_checksum="$("${LIBSCRIPT_ROOT_DIR}/engine/common/fetch_checksum.sh" "$url" || true)"
        if [ -n "$fetched_checksum" ]; then
            expected_checksum="sha-256=$fetched_checksum"
            log_info "Fetched checksum dynamically: $fetched_checksum"
        else
            log_info "Warning: No checksum provided or found in DB/dynamically for $url"
        fi
    fi
  fi

  # 2. Aria2 Export Mode
  if [ -n "${LIBSCRIPT_ARIA2_EXPORT_FILE:-}" ]; then
    if [ ! -f "$LIBSCRIPT_ARIA2_EXPORT_FILE" ] || ! grep -F -x -q "$url" "$LIBSCRIPT_ARIA2_EXPORT_FILE"; then
      printf "%s\n" "$url" >> "$LIBSCRIPT_ARIA2_EXPORT_FILE"
      printf "  out=%s\n" "$(basename "$dest")" >> "$LIBSCRIPT_ARIA2_EXPORT_FILE"
      if [ -n "$expected_checksum" ]; then
        printf "  checksum=sha-256=%s\n" "${expected_checksum#sha-256=}" >> "$LIBSCRIPT_ARIA2_EXPORT_FILE"
      fi
    fi
    return 0
  fi

  # 3. Cache Path Resolution
  dl_dir="${DOWNLOAD_DIR:-}"
  cache_dir="${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache/downloads}"

  if [ -z "$dl_dir" ]; then
      dl_dir="$cache_dir"
      if [ -n "${PACKAGE_NAME:-}" ]; then
        dl_dir="$dl_dir/$PACKAGE_NAME"
      else
        dl_dir="$dl_dir/unknown"
      fi
  fi

  mkdir -p -- "$dl_dir"
  filename="$(basename "$url")"
  case "$filename" in
    *:*|*\?*|*\&*)
      if [ -n "$dest" ]; then
        filename="$(basename "$dest")"
      else
        filename="$(printf '%s\n' "$filename" | tr ':?&' '___')"
      fi
      ;;
  esac
  cache_file="$dl_dir/$filename"

  # 4. Cache Check & Download
  download_needed=1
  if [ -s "$cache_file" ]; then
    log_info "[CACHED] ${url}"
    download_needed=0
  else
    [ -f "$cache_file" ] && rm -f "$cache_file"
    # Check alternate cache directories for pre-hydrated offline bundles
    for _chk_path in "$cache_dir/$filename" \
                     "$cache_dir/runtimes/$filename" \
                     "$cache_dir/databases/$filename" \
                     "$cache_dir/wheels/$filename" \
                     "$cache_dir/npm/$filename" \
                     "$cache_dir/codebase/$filename" \
                     "${LIBSCRIPT_ROOT_DIR}/cache/$filename" \
                     "${LIBSCRIPT_ROOT_DIR}/cache/downloads/$filename"; do
      if [ -s "$_chk_path" ]; then
        log_info "[CACHED] ${url} (found in ${_chk_path})"
        cp -f "$_chk_path" "$cache_file" 2>/dev/null || cache_file="$_chk_path"
        download_needed=0
        break
      fi
    done
  fi

  if [ "$download_needed" -eq 1 ]; then
    if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ] || [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = "1" ]; then
      log_error "Error: [OFFLINE] Cannot download '${url}'. Artifact not found in local cache at '${cache_file}'."
      printf 'Error: [OFFLINE] Cannot download "%s". Artifact not found in local cache at "%s".\n' "$url" "$cache_file" >&2
      if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = "1" ]; then
        printf 'Fatal: LIBSCRIPT_FORCE_OFFLINE=1 strictly prohibits network requests.\n' >&2
        exit 1
      fi
      return 1
    fi

    if { [ "${IS_MSDOS:-0}" = '1' ] || [ "${TARGET_OS:-}" = 'msdos' ]; } && [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/dos32/wattcp_cfg.sh" ]; then
      _pm_wcfg=$("${LIBSCRIPT_ROOT_DIR}/engine/common/dos32/wattcp_cfg.sh" 2>/dev/null || true)
      if [ -n "${_pm_wcfg}" ]; then
        WATTCP_CFG=$(dirname -- "${_pm_wcfg}")
        export WATTCP_CFG
      fi
    fi

    log_info "[DOWNLOADING] ${url}"

    # Ensure tools are available
    if ! command -v aria2c >/dev/null 2>&1 && ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
        [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/curl/setup.sh" ] && "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/curl/setup.sh"
    fi

    download_success=0

    # Strategy A: aria2c
    if [ "$download_success" -eq 0 ] && command -v aria2c >/dev/null 2>&1; then
      case "$url" in
        file://*) ;;
        *)
          rm -f "$cache_file"
          if [ -n "$auth_header" ]; then
            if aria2c --user-agent='libscript/1.0' --max-tries=2 --retry-wait=1 --connect-timeout=15 --timeout=60 --header="$auth_header" -d "$dl_dir" -o "$filename" --allow-overwrite=true --auto-file-renaming=false "$url" && [ -s "$cache_file" ]; then download_success=1; fi
          else
            if aria2c --user-agent='libscript/1.0' --max-tries=2 --retry-wait=1 --connect-timeout=15 --timeout=60 -d "$dl_dir" -o "$filename" --allow-overwrite=true --auto-file-renaming=false "$url" && [ -s "$cache_file" ]; then download_success=1; fi
          fi
          ;;
      esac
    fi

    # Strategy A2: Authenticated GitHub Releases / Archive bypass (rescues shared-NAT HTTP 403 immediately when GH_TOKEN/GITHUB_TOKEN or gh CLI is present)
    if [ "$download_success" -eq 0 ]; then
      case "$url" in
        https://github.com/*)
          if libscript_download_github_authenticated "$url" "$cache_file" "$dl_dir"; then
            download_success=1
          fi
          ;;
      esac
    fi

    # Strategy B: curl (with bounded transient retry/backoff for HTTP/HTTPS)
    if [ "$download_success" -eq 0 ] && command -v curl >/dev/null 2>&1; then
      _pm_max_tries="${LIBSCRIPT_DOWNLOAD_RETRIES:-3}"
      case "$url" in
        file://*) _pm_max_tries=1 ;;
      esac
      _pm_try=1
      while [ "$_pm_try" -le "$_pm_max_tries" ]; do
        rm -f "$cache_file"
        if [ -n "$auth_header" ]; then
          if curl -#fL -A 'libscript/1.0' --connect-timeout 15 -H "$auth_header" -o "$cache_file" "$url" && [ -s "$cache_file" ]; then
            download_success=1
            break
          fi
        else
          if curl -#fL -A 'libscript/1.0' --connect-timeout 15 -o "$cache_file" "$url" && [ -s "$cache_file" ]; then
            download_success=1
            break
          fi
        fi
        if [ "$_pm_try" -lt "$_pm_max_tries" ]; then
          sleep "${LIBSCRIPT_DOWNLOAD_RETRY_DELAY:-${_pm_try}}"
        fi
        _pm_try=$((_pm_try + 1))
      done
    fi

    # Strategy C: wget
    if [ "$download_success" -eq 0 ] && command -v wget >/dev/null 2>&1; then
      rm -f "$cache_file"
      if [ -n "$auth_header" ]; then
        if wget -q --show-progress --header="$auth_header" -O "$cache_file" "$url" && [ -s "$cache_file" ]; then download_success=1; fi
      else
        if wget -q --show-progress -O "$cache_file" "$url" && [ -s "$cache_file" ]; then download_success=1; fi
      fi
    fi

    # Strategy D: nc/tcp fallbacks (HTTP only)
    if [ "$download_success" -eq 0 ] && printf '%s\n' "$url" | grep -q "^http://"; then
        host="${url#*://}"; path="/${host#*/}"; host="${host%%/*}"
        if command -v nc >/dev/null 2>&1; then
          printf "GET %s HTTP/1.0\r\nHost: %s\r\nConnection: close\r\n\r\n" "$path" "$host" | nc "$host" 80 > "${cache_file}.tmp"
          { while IFS= read -r line; do line="$(printf '%s\n' "$line" | tr -d '\r\n')"; [ -z "$line" ] && break; done; cat; } < "${cache_file}.tmp" > "$cache_file"
          rm -f "${cache_file}.tmp"
          download_success=1
        elif [ -e "/dev/tcp/$host/80" ]; then
          tcp_path="/dev/tcp/$host/80"
          if [ -e "$tcp_path" ]; then
            exec 3<>"$tcp_path"
            printf "GET %s HTTP/1.0\r\nHost: %s\r\nConnection: close\r\n\r\n" "$path" "$host" >&3
            { while IFS= read -r line <&3; do line="$(printf '%s\n' "$line" | tr -d '\r\n')"; [ -z "$line" ] && break; done; cat <&3; } > "$cache_file"
            exec 3<&-
            download_success=1
          fi
        fi
    fi

    if [ "$download_success" -eq 0 ]; then
      log_error "Failed to download ${url}"
      return 1
    fi

    # Verify size
    fsize=$(wc -c < "$cache_file" | tr -d ' ' 2>/dev/null || stat -c%s "$cache_file" 2>/dev/null || stat -f%z "$cache_file" 2>/dev/null || printf '%s\n' "1")
    if [ "$fsize" = "0" ]; then
      log_error "Downloaded file ${cache_file} is empty."
      rm -f "$cache_file"
      return 1
    fi
  fi

  if [ ! -s "$cache_file" ]; then
    log_error "Cached file ${cache_file} is missing or empty."
    rm -f "$cache_file"
    return 1
  fi

  # 5. Checksum Validation
  if [ -n "$expected_checksum" ] && [ "$expected_checksum" != "SKIP" ]; then
    actual_checksum=""
    clean_expected="${expected_checksum#sha-256=}"
    if command -v sha256sum >/dev/null 2>&1; then
      actual_checksum=$(sha256sum "$cache_file" | awk '{print $1}')
    elif command -v shasum >/dev/null 2>&1; then
      actual_checksum=$(shasum -a 256 "$cache_file" | awk '{print $1}')
    elif command -v sha256 >/dev/null 2>&1; then
      actual_checksum=$(sha256 -q "$cache_file" 2>/dev/null || sha256 "$cache_file" | awk '{print $NF}')
    elif command -v openssl >/dev/null 2>&1; then
      actual_checksum=$(openssl dgst -sha256 "$cache_file" | awk '{print $NF}')
    fi

    if [ -n "$actual_checksum" ]; then
      if [ "$actual_checksum" != "$clean_expected" ]; then
        log_error "Checksum mismatch for ${url}. Expected: ${clean_expected}, Got: ${actual_checksum}"
        rm -f "$cache_file"
        return 1
      fi
    fi
  elif [ -n "$cache_file" ] && [ "${LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB:-0}" != '1' ] && [ "${LIBSCRIPT_DISABLE_CHECKSUM_TXT_UPDATE:-0}" != '1' ] && [ -f "$cache_file" ]; then
    # Auto-populate checksum DB if missing (excluding local file:// fixtures)
    case "$url" in
      file://*) ;;
      *)
        if ! grep -qF "$url" "$checksum_db" 2>/dev/null; then
          _auto_sha=''
          if command -v sha256sum >/dev/null 2>&1; then
            _auto_sha=$(sha256sum "$cache_file" | awk '{print $1}')
          elif command -v shasum >/dev/null 2>&1; then
            _auto_sha=$(shasum -a 256 "$cache_file" | awk '{print $1}')
          elif command -v sha256 >/dev/null 2>&1; then
            _auto_sha=$(sha256 -q "$cache_file" 2>/dev/null || sha256 "$cache_file" | awk '{print $NF}')
          elif command -v openssl >/dev/null 2>&1; then
            _auto_sha=$(openssl dgst -sha256 "$cache_file" | awk '{print $NF}')
          fi
          if [ -n "$_auto_sha" ]; then
            printf '%s\n' "$url $_auto_sha" >> "$checksum_db"
          fi
        fi
        ;;
    esac
  fi

  # Auto-populate DB with dynamically fetched checksum if we didn't have it in DB (excluding local file:// fixtures)
  if [ "$checksum_from_db" -eq 0 ] && [ -n "$expected_checksum" ] && [ "$expected_checksum" != "SKIP" ]; then
    case "$url" in
      file://*) ;;
      *)
        if [ "${LIBSCRIPT_DISABLE_CHECKSUM_TXT_UPDATE:-0}" != '1' ] && [ "${LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB:-0}" != '1' ]; then
          if ! grep -qF "$url ${expected_checksum#sha-256=}" "$checksum_db" 2>/dev/null; then
            log_info "Updating _lib/checksums.txt with fetched checksum for $url"
            printf '%s\n' "$url ${expected_checksum#sha-256=}" >> "$checksum_db"
          fi
        fi
        ;;
    esac
  fi

  # Signature Verification (guarded against recursive .sig/.asc verification)
  if [ "${_LIBSCRIPT_IN_VERIFY_SIG:-0}" != "1" ] && [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/verify_signature.sh" ]; then
      if ! _LIBSCRIPT_IN_VERIFY_SIG=1 "${LIBSCRIPT_ROOT_DIR}/engine/common/verify_signature.sh" "$cache_file" "$url"; then
          log_error "Signature verification failed for ${url}"
          rm -f "$cache_file"
          return 1
      fi
  fi

  # 6. Final Placement
  if [ -n "$dest" ] && [ "$dest" != "$cache_file" ]; then
    mkdir -p "$(dirname "$dest")"
    if [ "$cache_file" != "$dest" ] && ! cmp -s "$cache_file" "$dest"; then
      cp -f "$cache_file" "$dest"
    fi
    if [ ! -s "$dest" ]; then
      log_error "Failed to place downloaded artifact at ${dest}"
      return 1
    fi
  fi
}

# ## libscript_fetch
# Delegates artifact retrieval to libscript_download.
libscript_fetch() {
  libscript_download "$@"
}

# ## libscript_fetch_stdout
# Fetches the contents of a URL to stdout while respecting offline mode, GitHub API authentication, and curl/wget fallbacks.
libscript_fetch_stdout() {
  _lfs_url="${1:-}"
  [ -n "$_lfs_url" ] || return 1
  if [ "${LIBSCRIPT_OFFLINE:-0}" = "1" ] || [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = "1" ]; then
    return 1
  fi
  _lfs_hdr="${LIBSCRIPT_DOWNLOAD_AUTH_HEADER:-}"
  if [ -z "${_lfs_hdr}" ]; then
    case "${_lfs_url}" in
      https://api.github.com/*)
        _lfs_tok=$(libscript_resolve_gh_token || true)
        if [ -n "${_lfs_tok}" ]; then
          _lfs_hdr="Authorization: Bearer ${_lfs_tok}"
        fi
        ;;
    esac
  fi
  if command -v curl >/dev/null 2>&1; then
    if [ -n "${_lfs_hdr}" ]; then
      if curl -fsSL -A 'libscript/1.0' -H "${_lfs_hdr}" "$_lfs_url" 2>/dev/null; then
        return 0
      fi
    fi
    curl -fsSL -A 'libscript/1.0' "$_lfs_url" 2>/dev/null
    return $?
  elif command -v wget >/dev/null 2>&1; then
    if [ -n "${_lfs_hdr}" ]; then
      if wget -qO- --header="${_lfs_hdr}" "$_lfs_url" 2>/dev/null; then
        return 0
      fi
    fi
    wget -qO- "$_lfs_url" 2>/dev/null
    return $?
  else
    _lfs_tmp=$(mktemp)
    if libscript_download "$_lfs_url" "$_lfs_tmp" "SKIP" >/dev/null 2>&1; then
      cat "$_lfs_tmp"
      rm -f "$_lfs_tmp"
      return 0
    fi
    rm -f "$_lfs_tmp"
    return 1
  fi
}

# ## libscript_uninstall_pkg
# Uninstalls one or more packages via the active OS package manager.
libscript_uninstall_pkg() {
  [ -n "${PKG_MGR:-}" ] || detect_pkg_mgr
  for _up_pkg in "$@"; do
    case "${PKG_MGR}" in
      'apk')     priv apk del "${_up_pkg}" >/dev/null 2>&1 || true ;;
      'apt'|'apt-get') priv apt-get remove -y "${_up_pkg}" >/dev/null 2>&1 || true ;;
      'brew')    brew uninstall "${_up_pkg}" >/dev/null 2>&1 || true ;;
      'dnf')     priv dnf remove -y "${_up_pkg}" >/dev/null 2>&1 || true ;;
      'yum')     priv yum remove -y "${_up_pkg}" >/dev/null 2>&1 || true ;;
      'pacman')  priv pacman -Rns --noconfirm "${_up_pkg}" >/dev/null 2>&1 || true ;;
      'pkg')     priv pkg delete -y "${_up_pkg}" >/dev/null 2>&1 || true ;;
      'zypper')  priv zypper remove -y "${_up_pkg}" >/dev/null 2>&1 || true ;;
    esac
  done
}


# ## libscript_process_aria2_file
# Processes an aria2 input file and downloads listed artifacts with caching.
libscript_process_aria2_file() {
  list_file="${1:-}"
  if [ -z "$list_file" ] || [ ! -f "$list_file" ]; then
    log_error "File not found: ${list_file}"
    return 1
  fi

  export url=""
  out=""
  checksum=""

  # ## process_entry
  # Downloads and verifies the accumulated URL and checksum entry.
  process_entry() {
    if [ -n "$url" ]; then
      log_info "Processing $url ..."
      libscript_download "$url" "$out" "$checksum"
    fi
    export url=""
    out=""
    checksum=""
  }

  while IFS= read -r line || [ -n "$line" ]; do
    # skip empty lines safely
    [ -z "$(printf '%s\n' "$line" | tr -d '[:space:]')" ] && continue

    if printf '%s\n' "$line" | grep -q '^[[:space:]]'; then

      opt="$(printf '%s\n' "$line" | sed 's/^[[:space:]]*//')"
      if printf '%s\n' "$opt" | grep -q '^out='; then
        out="${opt#out=}"
      elif printf '%s\n' "$opt" | grep -q '^checksum='; then
        checksum="${opt#checksum=}"
      fi
    else
      process_entry
      export url="$line"
    fi
  done < "$list_file"
  process_entry
}

# ## libscript_http_post_json
# Sends an HTTP POST JSON request via curl or wget when online.
libscript_http_post_json() {
  _lhp_url="${1:-}"
  _lhp_body="${2:-{}}"
  _lhp_timeout="${3:-120}"
  [ -n "$_lhp_url" ] || return 1
  if command -v curl >/dev/null 2>&1; then
    curl -sS --connect-timeout 5 --max-time "$_lhp_timeout" -H 'Content-Type: application/json' -d "$_lhp_body" "$_lhp_url" >/dev/null 2>&1 || return 1
  elif command -v wget >/dev/null 2>&1; then
    wget -q -T "$_lhp_timeout" --header='Content-Type: application/json' --post-data="$_lhp_body" -O /dev/null "$_lhp_url" >/dev/null 2>&1 || return 1
  fi
  unset _lhp_url _lhp_body _lhp_timeout || true
  return 0
}

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_pmgr_caller_dir:-}" ] && SCRIPT_DIR="$_pmgr_caller_dir"
[ -n "${_pmgr_caller_this:-}" ] && THIS_FILE="$_pmgr_caller_this"
unset SCRIPT_NAME _pmgr_caller_this _pmgr_caller_dir || true
