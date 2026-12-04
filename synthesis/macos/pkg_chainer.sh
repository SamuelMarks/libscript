#!/bin/sh
# ## Overview
# Transactional macOS .pkg chainer, rollback journal, and shared component reference-counter
# supporting both isolated LibScript sub-packages and Homebrew/MacPorts distro-variant reuse.
# ## Usage
# ./synthesis/macos/pkg_chainer.sh --action <install|uninstall|status> --app-id <id> [--packages <list>] [--variant <mode>] [--pkg-mgr <brew|port>]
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

_pc_this="${THIS_FILE}"
_pc_dir="${SCRIPT_DIR}"
for _pc_lib in 'engine/common/pkg_mgr.sh' 'engine/common/variant_resolver.sh'; do
  if [ -f "${LIBSCRIPT_ROOT_DIR}/${_pc_lib}" ]; then
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_pc_lib}"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}"
  fi
done
unset SCRIPT_NAME _pc_lib || true
THIS_FILE="${_pc_this}"
SCRIPT_DIR="${_pc_dir}"

ACTION='install'
APP_ID=''
PACKAGES=''
PKG_DIR="${LIBSCRIPT_ROOT_DIR}/dist/pkg"
STATE_ROOT="${LIBSCRIPT_STATE_ROOT:-/Library/Application Support/LibScript}"
SIMULATE_FAIL_ON=''
PURGE_DATA=0
DRY_RUN=0
VARIANT_POLICY="${LIBSCRIPT_VARIANT:-libscript}"
MACOS_PKG_MGR="${LIBSCRIPT_PKG_MGR:-brew}"
REGISTRY_PATH="${SCRIPT_DIR}/pkg_receipt_registry.json"

# ## show_help
# Displays CLI usage and flags for the transactional macOS .pkg chainer.
show_help() {
  cat << EOF_HELP
Usage: $(basename "$THIS_FILE") [OPTIONS]

Options:
  --action <act>             Action: install, uninstall, or status (default: install)
  --app-id <id>              Parent stack identifier owning reference receipts (e.g. openedx, gitea)
  --packages <csv_or_list>   Comma- or space-separated component names (e.g. mysql,redis,python)
  --variant <mode>           Variant policy: libscript, distro, distro-backing, or distro-runtimes
  --pkg-mgr <brew|port>      macOS distro package manager when variant resolves to distro (default: brew)
  --pkg-dir <dir>            Directory containing standalone component .pkg files (default: dist/pkg)
  --state-root <dir>         State & receipt root (default: /Library/Application Support/LibScript)
  --simulate-fail-on <comp>  Trigger deterministic failure on <comp> to test transactional rollback
  --purge-data               Remove persistent data_dir when refcount reaches 0 during uninstall
  --dry-run                  Log planned operations without mutating system services
  --help, -h                 Show this help text
EOF_HELP
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    install|uninstall|status) ACTION="$1"; shift ;;
    --action) ACTION="$2"; shift 2 ;;
    --action=*) ACTION="${1#*=}"; shift ;;
    --app-id) APP_ID="$2"; shift 2 ;;
    --app-id=*) APP_ID="${1#*=}"; shift ;;
    --packages) PACKAGES="$2"; shift 2 ;;
    --packages=*) PACKAGES="${1#*=}"; shift ;;
    --variant) VARIANT_POLICY="$2"; shift 2 ;;
    --variant=*) VARIANT_POLICY="${1#*=}"; shift ;;
    --prefer-distro|--choose-official) VARIANT_POLICY='distro'; shift ;;
    --prefer-libscript) VARIANT_POLICY='libscript'; shift ;;
    --pkg-mgr) MACOS_PKG_MGR="$2"; shift 2 ;;
    --pkg-mgr=*) MACOS_PKG_MGR="${1#*=}"; shift ;;
    --pkg-dir) PKG_DIR="$2"; shift 2 ;;
    --pkg-dir=*) PKG_DIR="${1#*=}"; shift ;;
    --state-root) STATE_ROOT="$2"; shift 2 ;;
    --state-root=*) STATE_ROOT="${1#*=}"; shift ;;
    --simulate-fail-on) SIMULATE_FAIL_ON="$2"; shift 2 ;;
    --simulate-fail-on=*) SIMULATE_FAIL_ON="${1#*=}"; shift ;;
    --purge-data) PURGE_DATA=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

case "$MACOS_PKG_MGR" in
  homebrew|brew) MACOS_PKG_MGR='brew' ;;
  macports|port) MACOS_PKG_MGR='port' ;;
  *) MACOS_PKG_MGR='brew' ;;
esac

RECEIPTS_ROOT="${STATE_ROOT}/receipts"
TX_ROOT="${STATE_ROOT}/transactions"
INSTALLED_ROOT="${STATE_ROOT}/installed"
mkdir -p "$RECEIPTS_ROOT" "$TX_ROOT" "$INSTALLED_ROOT"

# ## resolve_chainer_comp_variant
# Resolves whether component $1 should use 'distro' or 'libscript' under VARIANT_POLICY.
resolve_chainer_comp_variant() {
  _rcc_comp="$1"
  if type libscript_resolve_variant >/dev/null 2>&1; then
    LIBSCRIPT_CLI_VARIANT="$VARIANT_POLICY" LIBSCRIPT_TARGET_OS='macos' libscript_resolve_variant "$_rcc_comp" 'latest' 'package'
    return 0
  fi
  case "$VARIANT_POLICY" in
    distro|official|system) printf '%s\n' 'distro' ;;
    distro-backing|official-backing)
      case "$_rcc_comp" in
        postgres|postgresql|mysql|mariadb|redis|valkey|mongodb|meilisearch|rabbitmq|memcached) printf '%s\n' 'distro' ;;
        *) printf '%s\n' 'libscript' ;;
      esac
      ;;
    distro-runtimes|official-runtimes)
      case "$_rcc_comp" in
        python|nodejs|node|go|rust|ruby|java|php) printf '%s\n' 'distro' ;;
        *) printf '%s\n' 'libscript' ;;
      esac
      ;;
    *) printf '%s\n' 'libscript' ;;
  esac
}

# ## resolve_macos_distro_spec
# Resolves Homebrew formula or MacPorts port name(s) for component $1.
resolve_macos_distro_spec() {
  _rmd_comp="$1"
  if type libscript_resolve_distro_pkg_spec >/dev/null 2>&1; then
    libscript_resolve_distro_pkg_spec "$_rmd_comp" 'latest' 'macos' "$MACOS_PKG_MGR" 2>/dev/null || printf '%s\n' "$_rmd_comp"
  else
    printf '%s\n' "$_rmd_comp"
  fi
}

# ## count_refs
# Returns the integer count of *.ref files currently present for component $1.
count_refs() {
  _c="$1"
  _rdir="${RECEIPTS_ROOT}/${_c}"
  if [ ! -d "$_rdir" ]; then
    printf '0\n'
    return 0
  fi
  _n=0
  set +f
  for _rf in "${_rdir}"/*.ref; do
    if [ -f "$_rf" ]; then
      _n=$((_n + 1))
    fi
  done
  set -f
  printf '%s\n' "$_n"
}

# ## is_preexisting_component
# Returns 0 if component $1 (or its Homebrew/MacPorts distro formula when $2=distro) is already installed before this transaction.
is_preexisting_component() {
  _c="$1"
  _eff_var="${2:-libscript}"
  _cnt=$(count_refs "$_c")
  if [ "$_cnt" -gt 0 ]; then
    return 0
  fi
  if [ "$_eff_var" = 'distro' ]; then
    _distro_spec=$(resolve_macos_distro_spec "$_c")
    _distro_first="${_distro_spec%% *}"
    if [ -x "${SCRIPT_DIR}/detect_runtimes.sh" ]; then
      _det_line=$(LIBSCRIPT_PREFER_DISTRO_DETECT=1 "${SCRIPT_DIR}/detect_runtimes.sh" --runtime "$_c" 2>/dev/null || true)
      case "$_det_line" in
        *"found"*"brew"|*"found"*"port")
          if [ "$STATE_ROOT" = '/Library/Application Support/LibScript' ] || [ "${LIBSCRIPT_MOCK_PREEXISTING:-0}" = '1' ]; then
            return 0
          fi
          ;;
      esac
    fi
    if [ "${LIBSCRIPT_MOCK_PREEXISTING:-0}" = '1' ]; then
      return 0
    fi
    if [ "$STATE_ROOT" = '/Library/Application Support/LibScript' ] && [ -n "$_distro_first" ]; then
      if [ "$MACOS_PKG_MGR" = 'brew' ] && type libscript_run_brew >/dev/null 2>&1; then
        if libscript_run_brew list --formula "$_distro_first" >/dev/null 2>&1; then
          return 0
        fi
      elif [ "$MACOS_PKG_MGR" = 'port' ] && command -v port >/dev/null 2>&1; then
        if port installed "$_distro_first" 2>/dev/null | grep -q 'active'; then
          return 0
        fi
      fi
    fi
    return 1
  fi
  if [ "$STATE_ROOT" = '/Library/Application Support/LibScript' ] && command -v pkgutil >/dev/null 2>&1; then
    _pid=$(jq -r --arg c "$_c" '.components[$c].pkg_identifier // ("org.libscript.component." + $c)' "$REGISTRY_PATH" 2>/dev/null || printf 'org.libscript.component.%s' "$_c")
    if pkgutil --pkg-info "$_pid" >/dev/null 2>&1; then
      return 0
    fi
  fi
  return 1
}

# ## remove_component_if_unreferenced
# Stops launchd/brew/port daemon and removes component installation when refcount is 0 and component was not preexisting.
remove_component_if_unreferenced() {
  _c="$1"
  _c_var="${2:-libscript}"
  _c_pm="${3:-$MACOS_PKG_MGR}"
  _c_pkgs="${4:-}"
  _pid=$(jq -r --arg c "$_c" '.components[$c].pkg_identifier // ("org.libscript.component." + $c)' "$REGISTRY_PATH" 2>/dev/null || printf 'org.libscript.component.%s' "$_c")
  _lbl=$(jq -r --arg c "$_c" '.components[$c].launchd_label // empty' "$REGISTRY_PATH" 2>/dev/null || printf '')
  _ddir=$(jq -r --arg c "$_c" '.components[$c].data_dir // empty' "$REGISTRY_PATH" 2>/dev/null || printf '')

  if [ "$DRY_RUN" -eq 0 ]; then
    if [ "$_c_var" = 'distro' ]; then
      if [ "$STATE_ROOT" = '/Library/Application Support/LibScript' ] && [ -n "$_c_pkgs" ]; then
        if [ "$_c_pm" = 'brew' ] && type libscript_run_brew >/dev/null 2>&1; then
          # shellcheck disable=SC2086
          libscript_run_brew services stop ${_c_pkgs%% *} >/dev/null 2>&1 || true
          # shellcheck disable=SC2086
          libscript_run_brew uninstall $_c_pkgs >/dev/null 2>&1 || true
        elif [ "$_c_pm" = 'port' ] && command -v port >/dev/null 2>&1; then
          priv port unload "${_c_pkgs%% *}" >/dev/null 2>&1 || true
          # shellcheck disable=SC2086
          priv port -N uninstall $_c_pkgs >/dev/null 2>&1 || true
        fi
      fi
    elif [ "$STATE_ROOT" = '/Library/Application Support/LibScript' ] && [ "$(id -u 2>/dev/null || printf '1')" = '0' ]; then
      if [ -n "$_lbl" ]; then
        if [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/service_install.sh" ]; then
          SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/service_install.sh"
          export SCRIPT_NAME
          # shellcheck disable=SC1090,SC1091
          . "${SCRIPT_NAME}"
          unset SCRIPT_NAME || true
          LIBSCRIPT_INIT_SYSTEM='launchd' libscript_uninstall_service "$_lbl" 2>/dev/null || true
        fi
        rm -f "/Library/LaunchDaemons/${_lbl}.plist"
      fi
      pkgutil --forget "$_pid" >/dev/null 2>&1 || true
    fi
    rm -rf "${INSTALLED_ROOT:?}/${_c:?}"
    rmdir "${RECEIPTS_ROOT}/${_c}" 2>/dev/null || true
    if [ "$PURGE_DATA" -eq 1 ] && [ -n "$_ddir" ] && [ "$STATE_ROOT" != '/Library/Application Support/LibScript' ]; then
      rm -rf "${STATE_ROOT:?}/data/${_c:?}"
    else
      printf '[DATA-SAFE] Preserved persistent data directory for %s\n' "$_c"
    fi
  fi
  printf '[REMOVED] Component %s uninstalled (variant=%s, refcount=0)\n' "$_c" "$_c_var"
}

# ## rollback_transaction
# Reverses a failed chainer transaction in LIFO order while strictly preserving PREEXISTING=1 components.
rollback_transaction() {
  _tx_file="$1"
  printf '[ROLLBACK] Reversing failed transaction journal: %s\n' "$_tx_file" >&2
  [ -f "$_tx_file" ] || return 0
  _rev_lines=$(awk '{ a[NR] = $0 } END { for (i = NR; i >= 1; i--) print a[i] }' "$_tx_file")
  printf '%s\n' "$_rev_lines" | while IFS='|' read -r _tag _comp _pre _var_info _pkg_info; do
    [ "$_tag" = 'TX_STEP' ] || continue
    rm -f "${RECEIPTS_ROOT}/${_comp}/${APP_ID}.ref"
    if [ "$_pre" = 'PREEXISTING=1' ]; then
      printf '[ROLLBACK-KEEP] Preserving preexisting component %s (%s)\n' "$_comp" "$_pre" >&2
    else
      _rem_refs=$(count_refs "$_comp")
      if [ "$_rem_refs" -eq 0 ]; then
        _rb_var="${_var_info#VARIANT=}"
        _rb_pkgs="${_pkg_info#PKG=}"
        remove_component_if_unreferenced "$_comp" "${_rb_var:-libscript}" "$MACOS_PKG_MGR" "$_rb_pkgs" >&2
      fi
    fi
  done
  printf 'ROLLED_BACK\n' >> "$_tx_file"
}

case "$ACTION" in
  status)
    set +f
    for _d in "${RECEIPTS_ROOT}"/*; do
      [ -d "$_d" ] || continue
      _cn=$(basename "$_d")
      _rc=$(count_refs "$_cn")
      printf '%s\trefcount=%s\n' "$_cn" "$_rc"
    done
    set -f
    exit 0
    ;;
  install)
    if [ -z "$APP_ID" ] || [ -z "$PACKAGES" ]; then
      printf '[ERROR] --app-id and --packages are required for install.\n' >&2
      exit 1
    fi
    TX_ID="${APP_ID}_$(date +%s)_$$"
    TX_FILE="${TX_ROOT}/${TX_ID}.log"
    : > "$TX_FILE"
    _pkg_list=$(printf '%s' "$PACKAGES" | tr ',' ' ')
    for _comp in $_pkg_list; do
      _eff_var=$(resolve_chainer_comp_variant "$_comp")
      _pre='0'
      if is_preexisting_component "$_comp" "$_eff_var"; then
        _pre='1'
      fi

      if [ -n "$SIMULATE_FAIL_ON" ] && [ "$_comp" = "$SIMULATE_FAIL_ON" ]; then
        printf '[ERROR] Simulated failure triggered on component: %s\n' "$_comp" >&2
        rollback_transaction "$TX_FILE"
        exit 1
      fi

      if [ "$_eff_var" = 'distro' ]; then
        _distro_spec=$(resolve_macos_distro_spec "$_comp")
        printf 'TX_STEP|%s|PREEXISTING=%s|VARIANT=distro|PKG=%s\n' "$_comp" "$_pre" "$_distro_spec" >> "$TX_FILE"
        if [ "$DRY_RUN" -eq 1 ]; then
          printf '[DRY-RUN] (%s) install %s (component=%s, preexisting=%s)\n' "$MACOS_PKG_MGR" "$_distro_spec" "$_comp" "$_pre"
        else
          if [ "$_pre" = '0' ]; then
            if [ "$STATE_ROOT" = '/Library/Application Support/LibScript' ] && [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" != '1' ]; then
              if [ "$MACOS_PKG_MGR" = 'brew' ] && type libscript_run_brew >/dev/null 2>&1; then
                # shellcheck disable=SC2086
                if ! libscript_run_brew install $_distro_spec; then
                  rollback_transaction "$TX_FILE"
                  exit 1
                fi
              elif [ "$MACOS_PKG_MGR" = 'port' ] && command -v port >/dev/null 2>&1; then
                # shellcheck disable=SC2086
                if ! priv port -N install $_distro_spec; then
                  rollback_transaction "$TX_FILE"
                  exit 1
                fi
              fi
            fi
          else
            printf '[REUSE] Distro component %s (%s: %s) already installed (PREEXISTING=1); reusing without staging /opt/libscript/%s\n' "$_comp" "$MACOS_PKG_MGR" "$_distro_spec" "$_comp"
          fi
          mkdir -p "${RECEIPTS_ROOT}/${_comp}"
          printf 'app_id=%s\ntx_id=%s\nvariant=distro\npkg_mgr=%s\nnative_packages=%s\npreexisting=%s\n' \
            "$APP_ID" "$TX_ID" "$MACOS_PKG_MGR" "$_distro_spec" "$_pre" > "${RECEIPTS_ROOT}/${_comp}/${APP_ID}.ref"
          if type libscript_write_install_receipt >/dev/null 2>&1; then
            _pre_bool='false'
            [ "$_pre" = '1' ] && _pre_bool='true'
            LIBSCRIPT_DATA_DIR="$STATE_ROOT" libscript_write_install_receipt "$_comp" 'distro' 'latest' "$MACOS_PKG_MGR" "$_distro_spec" '' "$_pre_bool" || true
          fi
        fi
      else
        _cand_pkg=''
        set +f
        for _p in "${PKG_DIR}/libscript-${_comp}-"*.pkg "${PKG_DIR}/${_comp}"*.pkg; do
          if [ -f "$_p" ]; then
            _cand_pkg="$_p"
            break
          fi
        done
        set -f

        printf 'TX_STEP|%s|PREEXISTING=%s|VARIANT=libscript|PKG=%s\n' "$_comp" "$_pre" "${_cand_pkg:-virtual}" >> "$TX_FILE"

        if [ "$DRY_RUN" -eq 0 ]; then
          if [ "$_pre" = '0' ]; then
            if [ "$STATE_ROOT" = '/Library/Application Support/LibScript' ] && [ "$(id -u 2>/dev/null || printf '1')" = '0' ] && [ -n "$_cand_pkg" ] && command -v installer >/dev/null 2>&1; then
              if ! LIBSCRIPT_CALLER_APP_ID="$APP_ID" installer -pkg "$_cand_pkg" -target /; then
                rollback_transaction "$TX_FILE"
                exit 1
              fi
            else
              mkdir -p "${INSTALLED_ROOT}/${_comp}"
              if [ -n "$_cand_pkg" ] && [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/extract.sh" ]; then
                SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/extract.sh"
                export SCRIPT_NAME
                # shellcheck disable=SC1090,SC1091
                . "${SCRIPT_NAME}"
                unset SCRIPT_NAME || true
                libscript_extract_archive "$_cand_pkg" "${INSTALLED_ROOT}/${_comp}" 0 "$_cand_pkg" >/dev/null 2>&1 || true
              fi
              printf 'installed_by=%s\npkg=%s\nvariant=libscript\n' "$APP_ID" "${_cand_pkg:-virtual}" > "${INSTALLED_ROOT}/${_comp}/state.meta"
              mkdir -p "${STATE_ROOT}/data/${_comp}"
            fi
          else
            printf '[REUSE] Component %s is already installed (PREEXISTING=1); incrementing reference count for %s\n' "$_comp" "$APP_ID"
          fi
          mkdir -p "${RECEIPTS_ROOT}/${_comp}"
          printf 'app_id=%s\ntx_id=%s\nvariant=libscript\npreexisting=%s\n' "$APP_ID" "$TX_ID" "$_pre" > "${RECEIPTS_ROOT}/${_comp}/${APP_ID}.ref"
        fi
      fi
      _new_rc=$(count_refs "$_comp")
      printf '[OK] Registered %s -> %s (variant=%s, refcount=%s)\n' "$APP_ID" "$_comp" "$_eff_var" "$_new_rc"
    done
    printf 'COMMITTED\n' >> "$TX_FILE"
    printf '[PASS] Chainer transaction %s committed cleanly.\n' "$TX_ID"
    ;;
  uninstall)
    if [ -z "$APP_ID" ]; then
      printf '[ERROR] --app-id is required for uninstall.\n' >&2
      exit 1
    fi
    if [ -n "$PACKAGES" ]; then
      _u_list=$(printf '%s' "$PACKAGES" | tr ',' ' ')
    else
      _u_list=''
      set +f
      for _rd in "${RECEIPTS_ROOT}"/*; do
        [ -d "$_rd" ] || continue
        if [ -f "${_rd}/${APP_ID}.ref" ]; then
          _u_list="${_u_list} $(basename "$_rd")"
        fi
      done
      set -f
    fi
    for _comp in $_u_list; do
      _ref_file="${RECEIPTS_ROOT}/${_comp}/${APP_ID}.ref"
      _r_var='libscript'
      _r_pm="$MACOS_PKG_MGR"
      _r_pkgs=''
      _r_pre='0'
      if [ -f "$_ref_file" ]; then
        _r_var=$(awk -F= '/^variant=/{print $2}' "$_ref_file" 2>/dev/null || printf 'libscript')
        _r_pm=$(awk -F= '/^pkg_mgr=/{print $2}' "$_ref_file" 2>/dev/null || printf '%s' "$MACOS_PKG_MGR")
        _r_pkgs=$(awk -F= '/^native_packages=/{print $2}' "$_ref_file" 2>/dev/null || true)
        _r_pre=$(awk -F= '/^preexisting=/{print $2}' "$_ref_file" 2>/dev/null || printf '0')
      fi
      rm -f "$_ref_file"
      _rem=$(count_refs "$_comp")
      if [ "$_rem" -gt 0 ]; then
        printf '[KEEP] Shared component %s retained (refcount=%s still active)\n' "$_comp" "$_rem"
      elif [ "$_r_pre" = '1' ] && [ "$_r_var" = 'distro' ]; then
        rmdir "${RECEIPTS_ROOT}/${_comp}" 2>/dev/null || true
        printf '[SAFEGUARD] Preserved preexisting %s distro package (%s) on host.\n' "$_comp" "${_r_pkgs:-$_comp}"
      else
        remove_component_if_unreferenced "$_comp" "${_r_var:-libscript}" "${_r_pm:-brew}" "$_r_pkgs"
      fi
    done
    printf '[PASS] Uninstalled %s component references cleanly.\n' "$APP_ID"
    ;;
  *)
    printf '[ERROR] Unsupported action: %s\n' "$ACTION" >&2
    exit 1
    ;;
esac
