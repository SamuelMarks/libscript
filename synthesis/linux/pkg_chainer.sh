#!/bin/sh
# ## Overview
# Transactional Linux package chainer, LIFO rollback journal, and shared daemon reference-counter
# for Debian (`.deb`), Red Hat (`.rpm`), and Alpine (`.apk`) deployments — the Linux counterpart
# to `synthesis/msi/src/chainer/` and `synthesis/macos/pkg_chainer.sh`.
#
# ## Usage
# ./synthesis/linux/pkg_chainer.sh --action <install|uninstall|status> --app-id <id> [--packages <list>] [--pkg-dir <dir>] [--state-root <dir>]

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
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

ACTION='install'
APP_ID=''
PACKAGES=''
PKG_DIR="${LIBSCRIPT_ROOT_DIR}/dist/linux"
STATE_ROOT="${LIBSCRIPT_STATE_ROOT:-/var/lib/libscript}"
SIMULATE_FAIL_ON=''
PURGE_DATA=0
DRY_RUN=0
PKG_FORMAT='auto'
REGISTRY_PATH="${SCRIPT_DIR}/linux_receipt_registry.json"

# ## show_help
# Displays CLI usage and flags for the transactional Linux package chainer.
show_help() {
  cat << EOF_HELP
Usage: $(basename "$THIS_FILE") [OPTIONS]

Options:
  --action <act>             Action: install, uninstall, or status (default: install)
  --app-id <id>              Parent stack identifier owning reference receipts (e.g. openedx, my-api)
  --packages <csv_or_list>   Comma- or space-separated component names (e.g. postgres,redis,nginx,python)
  --pkg-dir <dir>            Directory containing standalone component .deb/.rpm/.apk files
  --format <fmt>             Package format hint: auto, deb, rpm, or apk (default: auto)
  --state-root <dir>         State & receipt root (default: /var/lib/libscript)
  --simulate-fail-on <comp>  Trigger deterministic failure on <comp> to test LIFO rollback
  --purge-data               Remove persistent data_dir when refcount reaches 0 during uninstall
  --dry-run                  Log planned operations without mutating system services
  --help, -h                 Show this help text
EOF_HELP
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    install|uninstall|status) ACTION="$1"; shift ;;
    --action) ACTION="$2"; shift 2 ;;
    --action=*) ACTION="${1#*=}"; shift ;;
    --app-id) APP_ID="$2"; shift 2 ;;
    --app-id=*) APP_ID="${1#*=}"; shift ;;
    --packages) PACKAGES="$2"; shift 2 ;;
    --packages=*) PACKAGES="${1#*=}"; shift ;;
    --pkg-dir) PKG_DIR="$2"; shift 2 ;;
    --pkg-dir=*) PKG_DIR="${1#*=}"; shift ;;
    --format) PKG_FORMAT="$2"; shift 2 ;;
    --format=*) PKG_FORMAT="${1#*=}"; shift ;;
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

RECEIPTS_ROOT="${STATE_ROOT}/receipts"
TX_ROOT="${STATE_ROOT}/transactions"
INSTALLED_ROOT="${STATE_ROOT}/installed"
mkdir -p "$RECEIPTS_ROOT" "$TX_ROOT" "$INSTALLED_ROOT"

# ## count_refs
# Returns the integer count of *.ref files currently present for component $1.
count_refs() {
  _c="$1"
  _rdir="${RECEIPTS_ROOT}/${_c}"
  [ -d "$_rdir" ] || { printf '0\n'; return 0; }
  _n=0
  set +f
  for _rf in "${_rdir}"/*.ref; do
    [ -f "$_rf" ] && _n=$((_n + 1))
  done
  set -f
  printf '%s\n' "$_n"
}

# ## resolve_pkg_name
# Resolves the canonical Linux package name (`libscript-<comp>`) from linux_receipt_registry.json.
resolve_pkg_name() {
  _rc_comp="$1"
  if command -v jq >/dev/null 2>&1 && [ -f "$REGISTRY_PATH" ]; then
    jq -r --arg c "$_rc_comp" '.components[$c].pkg_name // ("libscript-" + $c)' "$REGISTRY_PATH" 2>/dev/null || printf 'libscript-%s\n' "$_rc_comp"
  else
    printf 'libscript-%s\n' "$_rc_comp"
  fi
}

# ## is_preexisting_component
# Returns 0 if component $1 is already installed on the host before this transaction.
is_preexisting_component() {
  _c="$1"
  _cnt=$(count_refs "$_c")
  if [ "$_cnt" -gt 0 ]; then
    return 0
  fi
  if [ "$STATE_ROOT" = '/var/lib/libscript' ]; then
    _pname=$(resolve_pkg_name "$_c")
    if command -v dpkg-query >/dev/null 2>&1; then
      if dpkg-query -W -f='${Status}' "$_pname" 2>/dev/null | grep -q 'install ok installed'; then
        return 0
      fi
    fi
    if command -v rpm >/dev/null 2>&1; then
      if rpm -q "$_pname" >/dev/null 2>&1; then
        return 0
      fi
    fi
    if command -v apk >/dev/null 2>&1; then
      if apk info -e "$_pname" >/dev/null 2>&1; then
        return 0
      fi
    fi
  fi
  return 1
}

# ## find_candidate_pkg
# Searches PKG_DIR for a matching standalone component .deb, .rpm, or .apk archive.
find_candidate_pkg() {
  _fcp_comp="$1"
  _fcp_pname=$(resolve_pkg_name "$_fcp_comp")
  set +f
  for _cand in \
    "${PKG_DIR}/${_fcp_pname}_"*.deb \
    "${PKG_DIR}/${_fcp_pname}-"*.rpm \
    "${PKG_DIR}/${_fcp_pname}-"*.apk \
    "${PKG_DIR}/deb/${_fcp_pname}_"*.deb \
    "${PKG_DIR}/rpm/${_fcp_pname}-"*.rpm \
    "${PKG_DIR}/apk/${_fcp_pname}-"*.apk; do
    if [ -f "$_cand" ]; then
      case "$PKG_FORMAT" in
        deb) case "$_cand" in *.deb) printf '%s\n' "$_cand"; set -f; return 0 ;; esac ;;
        rpm) case "$_cand" in *.rpm) printf '%s\n' "$_cand"; set -f; return 0 ;; esac ;;
        apk) case "$_cand" in *.apk) printf '%s\n' "$_cand"; set -f; return 0 ;; esac ;;
        *) printf '%s\n' "$_cand"; set -f; return 0 ;;
      esac
    fi
  done
  set -f
  return 1
}

# ## remove_component_if_unreferenced
# Stops systemd/OpenRC daemon and removes component installation when refcount reaches 0,
# preserving persistent data directory unless --purge-data was explicitly requested.
remove_component_if_unreferenced() {
  _c="$1"
  _pname=$(resolve_pkg_name "$_c")
  _unit=''
  _orc=''
  _ddir=''
  if command -v jq >/dev/null 2>&1 && [ -f "$REGISTRY_PATH" ]; then
    _unit=$(jq -r --arg c "$_c" '.components[$c].systemd_unit // empty' "$REGISTRY_PATH" 2>/dev/null || printf '')
    _orc=$(jq -r --arg c "$_c" '.components[$c].openrc_service // empty' "$REGISTRY_PATH" 2>/dev/null || printf '')
    _ddir=$(jq -r --arg c "$_c" '.components[$c].data_dir // empty' "$REGISTRY_PATH" 2>/dev/null || printf '')
  fi

  if [ "$DRY_RUN" -eq 0 ]; then
    if [ "$STATE_ROOT" = '/var/lib/libscript' ] && [ "$(id -u 2>/dev/null || printf '1')" = '0' ]; then
      if [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/service_install.sh" ]; then
        _sv_this="$THIS_FILE"; _sv_dir="$SCRIPT_DIR"; _sv_st="$STACK"
        SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/service_install.sh"
        export SCRIPT_NAME
        # shellcheck disable=SC1090,SC1091
        . "${SCRIPT_NAME}"
        unset SCRIPT_NAME || true
        THIS_FILE="$_sv_this"; SCRIPT_DIR="$_sv_dir"; STACK="$_sv_st"
        export STACK
        if [ -n "$_unit" ]; then
          libscript_uninstall_service "${_unit%.service}" 2>/dev/null || true
        elif [ -n "$_orc" ]; then
          libscript_uninstall_service "$_orc" 2>/dev/null || true
        fi
      fi
      if command -v dpkg >/dev/null 2>&1 && dpkg -s "$_pname" >/dev/null 2>&1; then
        if [ "$PURGE_DATA" -eq 1 ]; then
          LIBSCRIPT_SKIP_CHAINER_REENTRY=1 dpkg --purge "$_pname" >/dev/null 2>&1 || true
        else
          LIBSCRIPT_SKIP_CHAINER_REENTRY=1 dpkg -r "$_pname" >/dev/null 2>&1 || true
        fi
      elif command -v rpm >/dev/null 2>&1 && rpm -q "$_pname" >/dev/null 2>&1; then
        LIBSCRIPT_SKIP_CHAINER_REENTRY=1 rpm -e "$_pname" >/dev/null 2>&1 || true
      elif command -v apk >/dev/null 2>&1 && apk info -e "$_pname" >/dev/null 2>&1; then
        LIBSCRIPT_SKIP_CHAINER_REENTRY=1 apk del "$_pname" >/dev/null 2>&1 || true
      fi
    fi
    rm -rf "${INSTALLED_ROOT:?}/${_c:?}"
    rmdir "${RECEIPTS_ROOT}/${_c}" 2>/dev/null || true
    if [ "$PURGE_DATA" -eq 1 ]; then
      if [ "$STATE_ROOT" = '/var/lib/libscript' ] && [ -n "$_ddir" ]; then
        rm -rf "${_ddir:?}"
      else
        rm -rf "${STATE_ROOT:?}/data/${_c:?}"
      fi
      printf '[PURGED] Removed persistent data directory for %s\n' "$_c"
    else
      printf '[DATA-SAFE] Preserved persistent data directory for %s\n' "$_c"
    fi
  fi
  printf '[REMOVED] Component %s uninstalled (refcount=0)\n' "$_c"
}

# ## rollback_transaction
# Reverses a failed chainer transaction in LIFO order while strictly preserving PREEXISTING=1 components.
rollback_transaction() {
  _tx_file="$1"
  printf '[ROLLBACK] Reversing failed transaction journal: %s\n' "$_tx_file" >&2
  [ -f "$_tx_file" ] || return 0
  _rev_lines=$(awk '{ a[NR] = $0 } END { for (i = NR; i >= 1; i--) print a[i] }' "$_tx_file")
  printf '%s\n' "$_rev_lines" | while IFS='|' read -r _tag _comp _pre _rest; do
    [ "$_tag" = 'TX_STEP' ] || continue
    rm -f "${RECEIPTS_ROOT}/${_comp}/${APP_ID}.ref"
    if [ "$_pre" = 'PREEXISTING=1' ]; then
      printf '[ROLLBACK-KEEP] Preserving preexisting component %s (%s)\n' "$_comp" "$_pre" >&2
    else
      _rem_refs=$(count_refs "$_comp")
      if [ "$_rem_refs" -eq 0 ]; then
        remove_component_if_unreferenced "$_comp" >&2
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
      _pre='0'
      if is_preexisting_component "$_comp"; then
        _pre='1'
      fi

      if [ -n "$SIMULATE_FAIL_ON" ] && [ "$_comp" = "$SIMULATE_FAIL_ON" ]; then
        printf '[ERROR] Simulated failure triggered on component: %s\n' "$_comp" >&2
        rollback_transaction "$TX_FILE"
        exit 1
      fi

      _cand_pkg=$(find_candidate_pkg "$_comp" || true)
      printf 'TX_STEP|%s|PREEXISTING=%s|PKG=%s\n' "$_comp" "$_pre" "${_cand_pkg:-virtual}" >> "$TX_FILE"

      if [ "$DRY_RUN" -eq 0 ]; then
        if [ "$_pre" = '0' ]; then
          if [ "$STATE_ROOT" = '/var/lib/libscript' ] && [ "$(id -u 2>/dev/null || printf '1')" = '0' ] && [ -n "$_cand_pkg" ]; then
            _inst_ok=1
            case "$_cand_pkg" in
              *.deb)
                if ! LIBSCRIPT_CALLER_APP_ID="$APP_ID" DEBIAN_FRONTEND=noninteractive AGREE_ALL_LICENSES=1 dpkg -i "$_cand_pkg"; then _inst_ok=0; fi
                ;;
              *.rpm)
                if ! LIBSCRIPT_CALLER_APP_ID="$APP_ID" AGREE_ALL_LICENSES=1 rpm -Uvh --replacepkgs "$_cand_pkg"; then _inst_ok=0; fi
                ;;
              *.apk)
                if ! LIBSCRIPT_CALLER_APP_ID="$APP_ID" AGREE_ALL_LICENSES=1 apk add --allow-untrusted "$_cand_pkg"; then _inst_ok=0; fi
                ;;
            esac
            if [ "$_inst_ok" -eq 0 ]; then
              rollback_transaction "$TX_FILE"
              exit 1
            fi
          else
            mkdir -p "${INSTALLED_ROOT}/${_comp}" "${STATE_ROOT}/data/${_comp}"
            if [ -n "$_cand_pkg" ] && [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/extract.sh" ]; then
              _sv_this="$THIS_FILE"; _sv_dir="$SCRIPT_DIR"; _sv_st="$STACK"
              SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/extract.sh"
              export SCRIPT_NAME
              # shellcheck disable=SC1090,SC1091
              . "${SCRIPT_NAME}"
              unset SCRIPT_NAME || true
              THIS_FILE="$_sv_this"; SCRIPT_DIR="$_sv_dir"; STACK="$_sv_st"
              export STACK
              libscript_extract_archive "$_cand_pkg" "${INSTALLED_ROOT}/${_comp}" 0 "$_cand_pkg" >/dev/null 2>&1 || true
            fi
            printf 'installed_by=%s\npkg=%s\n' "$APP_ID" "${_cand_pkg:-virtual}" > "${INSTALLED_ROOT}/${_comp}/state.meta"
          fi
        else
          printf '[REUSE] Component %s is already installed (PREEXISTING=1); incrementing reference count for %s\n' "$_comp" "$APP_ID"
        fi
        mkdir -p "${RECEIPTS_ROOT}/${_comp}"
        printf 'app_id=%s\ntx_id=%s\npreexisting=%s\n' "$APP_ID" "$TX_ID" "$_pre" > "${RECEIPTS_ROOT}/${_comp}/${APP_ID}.ref"
      fi
      _new_rc=$(count_refs "$_comp")
      printf '[OK] Registered %s -> %s (refcount=%s)\n' "$APP_ID" "$_comp" "$_new_rc"
    done
    printf 'COMMITTED\n' >> "$TX_FILE"
    printf '[PASS] Linux chainer transaction %s committed cleanly.\n' "$TX_ID"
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
        [ -f "${_rd}/${APP_ID}.ref" ] && _u_list="${_u_list} $(basename "$_rd")"
      done
      set -f
    fi
    for _comp in $_u_list; do
      rm -f "${RECEIPTS_ROOT}/${_comp}/${APP_ID}.ref"
      _rem=$(count_refs "$_comp")
      if [ "$_rem" -gt 0 ]; then
        printf '[KEEP] Shared component %s retained (refcount=%s still active)\n' "$_comp" "$_rem"
      else
        remove_component_if_unreferenced "$_comp"
      fi
    done
    printf '[PASS] Uninstalled %s component references cleanly.\n' "$APP_ID"
    ;;
  *)
    printf '[ERROR] Unsupported action: %s\n' "$ACTION" >&2
    exit 1
    ;;
esac
