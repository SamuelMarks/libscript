#!/bin/sh
# ## Overview
# Persistent user/host variant preference manager and provenance inspector (`libscript config variant`).
# ## Usage
# ./libscript.sh config variant <get|set|pin|unpin|reset|explain|tui> [args...]
set -feu
_cv_caller_this="${THIS_FILE:-}"; _cv_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_cv_caller_this:-}" ] && THIS_FILE="${_cv_caller_this}"
    [ -n "${_cv_caller_dir:-}" ] && SCRIPT_DIR="${_cv_caller_dir}"
    unset SCRIPT_NAME _cv_caller_this _cv_caller_dir || true
    if (return 0 2>/dev/null); then return 0; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR

_cv_self_this="${THIS_FILE}"
_cv_self_dir="${SCRIPT_DIR}"
for _cv_lib in 'engine/common/variant_resolver.sh' 'cli/commands/config/tui_engine.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_cv_lib}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME _cv_lib || true
THIS_FILE="${_cv_self_this}"
SCRIPT_DIR="${_cv_self_dir}"

# ## show_variant_config_help
# Prints usage instructions for the persistent variant preference CLI.
show_variant_config_help() {
  cat << 'EOF_VARIANT_HELP'
Usage: libscript config variant <subcommand> [arguments]

Subcommands:
  get                         Print active persistent preferences.json (or default summary)
  set <variant>               Persist global default_variant (libscript, distro, distro-backing, distro-runtimes, vendor-repo, from-source)
  pin <component> <variant>   Persist a per-component variant pin in preferences.json
  unpin <component>           Remove a per-component variant pin from preferences.json
  reset                       Reset preferences.json to clean built-in defaults
  explain <comp> [version]    Print winning provenance rule, target OS/pkg_mgr, distro package, Docker Hub tag, candidate version, and FHS paths
  tui                         Launch interactive TUI menu to select and persist default variant
EOF_VARIANT_HELP
}

# ## _cv_writable_preferences_path
# Resolves the writable user or custom preferences.json path.
_cv_writable_preferences_path() {
  if [ -n "${LIBSCRIPT_PREFERENCES_FILE:-}" ]; then
    printf '%s\n' "${LIBSCRIPT_PREFERENCES_FILE}"
  elif [ -n "${LIBSCRIPT_CONFIG_DIR:-}" ]; then
    printf '%s\n' "${LIBSCRIPT_CONFIG_DIR}/preferences.json"
  else
    printf '%s\n' "${HOME:-/root}/.config/libscript/preferences.json"
  fi
}

# ## _cv_write_preferences_atomic
# Atomically writes staged JSON ($1) to preferences.json ($2) only when contents change, guaranteeing 2x idempotency.
_cv_write_preferences_atomic() {
  _cwa_src="$1"
  _cwa_dst="$2"
  _cwa_dir=$(dirname -- "$_cwa_dst")
  mkdir -p "$_cwa_dir"
  if [ -f "$_cwa_dst" ] && cmp -s "$_cwa_src" "$_cwa_dst"; then
    rm -f "$_cwa_src"
    return 0
  fi
  mv -f "$_cwa_src" "$_cwa_dst"
}

# ## _cv_ensure_valid_variant
# Validates and normalizes a user-supplied variant name ($1), exiting 1 if invalid.
_cv_ensure_valid_variant() {
  _cev_norm=$(libscript_normalize_variant_name "${1:-}")
  if [ -z "$_cev_norm" ]; then
    printf "Error: Invalid variant '%s'. Expected one of: libscript, distro, distro-backing, distro-runtimes, vendor-repo, from-source.\n" "${1:-}" >&2
    exit 1
  fi
  printf '%s\n' "$_cev_norm"
}

# ## _cv_do_set
# Persists global default_variant ($1) idempotently into preferences.json.
_cv_do_set() {
  _cds_norm=$(_cv_ensure_valid_variant "${1:-}")
  _cds_path=$(_cv_writable_preferences_path)
  _cds_tmp="${_cds_path}.tmp.$$"
  mkdir -p "$(dirname -- "$_cds_path")"
  if [ -f "$_cds_path" ] && _vr_ensure_jq; then
    # shellcheck disable=SC2016
    _vr_jq_lf --arg v "$_cds_norm" '.default_variant = $v | .pins = (.pins // {})' "$_cds_path" > "$_cds_tmp"
  else
    printf '{\n  "default_variant": "%s",\n  "pins": {}\n}\n' "$_cds_norm" > "$_cds_tmp"
  fi
  _cv_write_preferences_atomic "$_cds_tmp" "$_cds_path"
  printf '[OK] Persistent default variant set to "%s" (%s)\n' "$_cds_norm" "$_cds_path"
}

# ## _cv_do_pin
# Persists a per-component variant pin ($1 -> $2) idempotently into preferences.json.
_cv_do_pin() {
  _cdp_comp=$(libscript_canonical_component "${1:-}")
  if [ -z "$_cdp_comp" ]; then
    printf '%s\n' 'Error: component name is required for pin.' >&2
    exit 1
  fi
  _cdp_norm=$(_cv_ensure_valid_variant "${2:-}")
  _cdp_path=$(_cv_writable_preferences_path)
  _cdp_tmp="${_cdp_path}.tmp.$$"
  mkdir -p "$(dirname -- "$_cdp_path")"
  _vr_ensure_jq || { printf '%s\n' 'Error: jq is required to update preferences.json.' >&2; exit 1; }
  if [ -f "$_cdp_path" ]; then
    # shellcheck disable=SC2016
    _vr_jq_lf --arg c "$_cdp_comp" --arg v "$_cdp_norm" '.pins = ((.pins // {}) + {($c): $v})' "$_cdp_path" > "$_cdp_tmp"
  else
    # shellcheck disable=SC2016
    _vr_jq_lf -n --arg c "$_cdp_comp" --arg v "$_cdp_norm" '{default_variant: "libscript", pins: {($c): $v}}' > "$_cdp_tmp"
  fi
  _cv_write_preferences_atomic "$_cdp_tmp" "$_cdp_path"
  printf '[OK] Pinned component "%s" to variant "%s" (%s)\n' "$_cdp_comp" "$_cdp_norm" "$_cdp_path"
}

# ## _cv_do_unpin
# Removes a per-component variant pin ($1) idempotently from preferences.json.
_cv_do_unpin() {
  _cdu_raw="${1:-}"
  _cdu_comp=$(libscript_canonical_component "$_cdu_raw")
  if [ -z "$_cdu_comp" ]; then
    printf '%s\n' 'Error: component name is required for unpin.' >&2
    exit 1
  fi
  _cdu_path=$(_cv_writable_preferences_path)
  if [ ! -f "$_cdu_path" ]; then
    printf '[OK] Component "%s" already unpinned (no preferences.json present)\n' "$_cdu_comp"
    return 0
  fi
  _vr_ensure_jq || { printf '%s\n' 'Error: jq is required to update preferences.json.' >&2; exit 1; }
  _cdu_tmp="${_cdu_path}.tmp.$$"
  # shellcheck disable=SC2016
  _vr_jq_lf --arg r "$_cdu_raw" --arg c "$_cdu_comp" 'if .pins then .pins |= del(.[$r], .[$c]) else . end' "$_cdu_path" > "$_cdu_tmp"
  _cv_write_preferences_atomic "$_cdu_tmp" "$_cdu_path"
  printf '[OK] Unpinned component "%s" (%s)\n' "$_cdu_comp" "$_cdu_path"
}

# ## _cv_do_explain
# Explains the resolved variant, provenance level, native package spec, Docker Hub tag, candidate version, and FHS paths.
_cv_do_explain() {
  _cde_raw="${1:-}"
  _cde_ver="${2:-latest}"
  if [ -z "$_cde_raw" ]; then
    printf '%s\n' 'Error: component name is required for explain.' >&2
    exit 1
  fi
  _cde_comp=$(libscript_canonical_component "$_cde_raw")
  _cde_plat=$(libscript_resolve_target_platform '')
  _cde_pm=$(libscript_default_pkg_mgr_for_platform "$_cde_plat" '')
  libscript_resolve_variant "$_cde_raw" "$_cde_ver" 'explain' >/dev/null
  _cde_win="${LIBSCRIPT_WINNING_VARIANT}"
  _cde_pol="${LIBSCRIPT_WINNING_POLICY:-$_cde_win}"
  _cde_prov="${LIBSCRIPT_WINNING_PROVENANCE:-8:default:libscript}"
  _cde_ver_pol=$(libscript_resolve_version_policy "$_cde_comp" "$_cde_ver")
  _cde_fb=$(libscript_resolve_fallback_policy)
  _cde_pkgs=$(libscript_resolve_distro_pkg_spec "$_cde_comp" "$_cde_ver" "$_cde_plat" "$_cde_pm" 2>/dev/null || printf '(unsupported)')
  _cde_cand=$(libscript_probe_distro_candidate_version "$_cde_comp" "$_cde_pm" "$_cde_pkgs" 2>/dev/null || printf '(not-probed/offline)')
  libscript_resolve_distro_paths "$_cde_comp" "$_cde_plat" "$_cde_pm" "$_cde_ver"

  _cde_dh='(none)'
  if _vr_ensure_jq && [ -f "$LIBSCRIPT_VARIANT_CATALOG" ]; then
    # shellcheck disable=SC2016
    _cde_dh=$(_vr_jq_lf -r --arg c "$_cde_comp" --arg v "$_cde_ver" '
      (.components[$c].docker_hub) as $d
      | if $d == null then "(none)"
        elif ($v == "" or $v == "latest" or $v == "lts" or $v == "stable") then ($d.image_repo + ":" + $d.default_tag)
        else ($d.image_repo + ":" + ($d.tag_template | gsub("\\{VERSION\\}"; ($v | sub("^v"; ""))))) end
    ' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || printf '(none)')
  fi

  printf 'component:          %s (canonical: %s)\n' "$_cde_raw" "$_cde_comp"
  printf 'requested_version:  %s\n' "$_cde_ver"
  printf 'winning_variant:    %s (policy: %s)\n' "$_cde_win" "$_cde_pol"
  printf 'provenance_rule:    %s\n' "$_cde_prov"
  printf 'version_policy:     %s (fallback: %s)\n' "$_cde_ver_pol" "$_cde_fb"
  printf 'target_platform:    %s (pkg_mgr: %s)\n' "$_cde_plat" "$_cde_pm"
  printf 'distro_packages:    %s\n' "$_cde_pkgs"
  [ -n "${RESOLVED_CHANNEL:-}" ] && printf 'distro_channel:     %s\n' "${RESOLVED_CHANNEL}"
  [ -n "${RESOLVED_DNF_MODULE_STREAM:-}" ] && printf 'dnf_module_stream:  %s\n' "${RESOLVED_DNF_MODULE_STREAM}"
  [ -n "${RESOLVED_IPS_MEDIATOR:-}" ] && printf 'ips_mediator:       %s\n' "${RESOLVED_IPS_MEDIATOR}"
  printf 'docker_hub_image:   %s\n' "$_cde_dh"
  printf 'candidate_version:  %s\n' "$_cde_cand"
  printf 'fhs_bin_dir:        %s\n' "${DISTRO_BIN_DIR}"
  printf 'fhs_conf_dir:       %s\n' "${DISTRO_CONF_DIR}"
  printf 'fhs_data_dir:       %s\n' "${DISTRO_DATA_DIR}"
  printf 'fhs_log_dir:        %s\n' "${DISTRO_LOG_DIR}"
  printf 'service_unit:       %s\n' "${DISTRO_SERVICE_UNIT:-(none)}"
}

while [ $# -gt 0 ] && { [ "$1" = 'config' ] || [ "$1" = 'variant' ]; }; do
  shift
done

V_ACT="${1:-tui}"
[ $# -gt 0 ] && shift

case "$V_ACT" in
  --help|-h|'/?'|'-?'|help)
    show_variant_config_help
    exit 0
    ;;
  get|show)
    _p=$(libscript_preferences_file_path)
    if [ -f "$_p" ]; then
      cat "$_p"
    else
      printf '{\n  "default_variant": "libscript",\n  "pins": {},\n  "preferences_file": "%s"\n}\n' "$_p"
    fi
    ;;
  set)
    _cv_do_set "${1:-}"
    ;;
  pin)
    _cv_do_pin "${1:-}" "${2:-}"
    ;;
  unpin)
    _cv_do_unpin "${1:-}"
    ;;
  reset)
    _rp=$(_cv_writable_preferences_path)
    _rtmp="${_rp}.tmp.$$"
    mkdir -p "$(dirname -- "$_rp")"
    printf '{\n  "default_variant": "libscript",\n  "pins": {}\n}\n' > "$_rtmp"
    _cv_write_preferences_atomic "$_rtmp" "$_rp"
    printf '[OK] Reset variant preferences to defaults (%s)\n' "$_rp"
    ;;
  explain)
    _cv_do_explain "${1:-}" "${2:-latest}"
    ;;
  tui)
    _sel=$(tui_menu 'LibScript Variant Policy' 'Select persistent default variant policy:' \
      '1' 'libscript (Isolated side-by-side versions in LIBSCRIPT_HOME)' \
      '2' 'distro (Official OS package manager / Docker Hub official images)' \
      '3' 'distro-backing (Distro/official DBs + isolated LibScript runtimes)' \
      '4' 'distro-runtimes (Distro/official runtimes + isolated LibScript DBs)' \
      '5' 'vendor-repo (Opt-in upstream vendor OS repos: PGDG, NodeSource)' \
      '6' 'from-source (Compile from source tarballs locally)')
    case "$_sel" in
      1|libscript) _cv_do_set 'libscript' ;;
      2|distro) _cv_do_set 'distro' ;;
      3|distro-backing) _cv_do_set 'distro-backing' ;;
      4|distro-runtimes) _cv_do_set 'distro-runtimes' ;;
      5|vendor-repo) _cv_do_set 'vendor-repo' ;;
      6|from-source) _cv_do_set 'from-source' ;;
      *) printf '%s\n' '[INFO] No selection made; preferences unchanged.' ;;
    esac
    ;;
  *)
    printf "Error: Unknown 'config variant' subcommand '%s'.\n" "$V_ACT" >&2
    show_variant_config_help >&2
    exit 1
    ;;
esac

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_cv_caller_dir:-}" ] && SCRIPT_DIR="${_cv_caller_dir}"
[ -n "${_cv_caller_this:-}" ] && THIS_FILE="${_cv_caller_this}"
unset SCRIPT_NAME _cv_caller_this _cv_caller_dir || true
