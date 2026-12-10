#!/bin/sh
# ## Overview
# Tier 0 (T0) unified variant resolver evaluating 8-level precedence, distro package specs, version policies, and FHS paths.
# ## Usage
# Source via SCRIPT_NAME and call libscript_resolve_variant, libscript_resolve_distro_pkg_spec, or libscript_resolve_distro_paths.
set -feu
_vr_caller_this="${THIS_FILE:-}"; _vr_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_vr_caller_this:-}" ] && THIS_FILE="${_vr_caller_this}"
    [ -n "${_vr_caller_dir:-}" ] && SCRIPT_DIR="${_vr_caller_dir}"
    unset SCRIPT_NAME _vr_caller_this _vr_caller_dir || true
    if (return 0 2>/dev/null); then return 0; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR

for _vr_lib in 'engine/common/log.sh' 'engine/common/os_info.sh' 'engine/common/dos_83.sh' 'engine/common/pkg_mapper.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_vr_lib}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME _vr_lib || true

LIBSCRIPT_VARIANT_CATALOG="${LIBSCRIPT_ROOT_DIR}/engine/catalog/official_variants.json"
export LIBSCRIPT_VARIANT_CATALOG

# ## _vr_ensure_jq
# Ensures jq is on PATH by loading _lib/utilities/jq/env.sh when available without mutating caller state.
_vr_ensure_jq() {
  if command -v jq >/dev/null 2>&1; then
    return 0
  fi
  if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
    _vre_this="${THIS_FILE:-}"
    _vre_dir="${SCRIPT_DIR:-}"
    _vre_st="${STACK:-}"
    _vre_ec_this="${_env_caller_this-}"
    _vre_ec_this_set="${_env_caller_this+1}"
    _vre_ec_dir="${_env_caller_dir-}"
    _vre_ec_dir_set="${_env_caller_dir+1}"
    _vre_eb_this="${_EB_CALLER_THIS-}"
    _vre_eb_this_set="${_EB_CALLER_THIS+1}"
    _vre_eb_dir="${_EB_CALLER_DIR-}"
    _vre_eb_dir_set="${_EB_CALLER_DIR+1}"
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
    unset SCRIPT_NAME || true
    THIS_FILE="${_vre_this}"
    SCRIPT_DIR="${_vre_dir}"
    STACK="${_vre_st}"
    export STACK
    if [ "${_vre_ec_this_set:-}" = '1' ]; then _env_caller_this="${_vre_ec_this}"; else unset _env_caller_this || true; fi
    if [ "${_vre_ec_dir_set:-}" = '1' ]; then _env_caller_dir="${_vre_ec_dir}"; else unset _env_caller_dir || true; fi
    if [ "${_vre_eb_this_set:-}" = '1' ]; then _EB_CALLER_THIS="${_vre_eb_this}"; else unset _EB_CALLER_THIS || true; fi
    if [ "${_vre_eb_dir_set:-}" = '1' ]; then _EB_CALLER_DIR="${_vre_eb_dir}"; else unset _EB_CALLER_DIR || true; fi
    unset _vre_this _vre_dir _vre_st _vre_ec_this _vre_ec_this_set _vre_ec_dir _vre_ec_dir_set _vre_eb_this _vre_eb_this_set _vre_eb_dir _vre_eb_dir_set || true
  fi
  command -v jq >/dev/null 2>&1
}

# ## _vr_jq_lf
# Runs jq and strips any Windows CRLF carriage returns cleanly.
_vr_jq_lf() {
  _vjl_out=$(jq "$@") || return $?
  if [ -n "$_vjl_out" ]; then
    printf '%s\n' "$_vjl_out" | tr -d '\r'
  fi
}

# ## libscript_comp_to_upper
# Converts a component short name (e.g. node-js, 7zip) into its canonical uppercase variable prefix.
libscript_comp_to_upper() {
  _vcu_raw=$(printf '%s' "${1:-}" | tr '[:lower:]' '[:upper:]' | tr '-' '_' | tr '.' '_')
  if [ "$_vcu_raw" = '7ZIP' ]; then
    _vcu_raw='SEVENZIP'
  fi
  case "$_vcu_raw" in
    [0-9]*) _vcu_raw="_${_vcu_raw}" ;;
  esac
  printf '%s\n' "$_vcu_raw"
}

# ## libscript_canonical_component
# Normalizes component aliases (e.g. postgresql -> postgres, node -> nodejs, apache2 -> httpd) against official_variants.json.
libscript_canonical_component() {
  _vcc_in=$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')
  case "$_vcc_in" in
    postgresql) printf '%s\n' 'postgres'; return 0 ;;
    node) printf '%s\n' 'nodejs'; return 0 ;;
    python3) printf '%s\n' 'python'; return 0 ;;
    golang) printf '%s\n' 'go'; return 0 ;;
    rustc|cargo) printf '%s\n' 'rust'; return 0 ;;
    openjdk|jdk) printf '%s\n' 'java'; return 0 ;;
    csharp) printf '%s\n' 'dotnet'; return 0 ;;
    sqlite3) printf '%s\n' 'sqlite'; return 0 ;;
    bao) printf '%s\n' 'openbao'; return 0 ;;
    apache|apache2) printf '%s\n' 'httpd'; return 0 ;;
  esac
  printf '%s\n' "$_vcc_in"
}

# ## libscript_normalize_variant_name
# Normalizes user-provided variant tokens and legacy aliases into canonical taxonomy identifiers.
libscript_normalize_variant_name() {
  _vnv_in=$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')
  case "$_vnv_in" in
    libscript|libscript-variant|libscript_native|custom|all-custom|none)
      printf '%s\n' 'libscript'
      ;;
    distro|distro-variant|distro-pkg|official|official-all|system|os-native)
      printf '%s\n' 'distro'
      ;;
    distro-backing|official-backing)
      printf '%s\n' 'distro-backing'
      ;;
    distro-runtimes|official-runtimes)
      printf '%s\n' 'distro-runtimes'
      ;;
    vendor-repo|upstream-repo)
      printf '%s\n' 'vendor-repo'
      ;;
    from-source|source)
      printf '%s\n' 'from-source'
      ;;
    pkg_mgr:*|brew|homebrew|port|macports|winget|choco|chocolatey|scoop|apk|apt|apt-get|dnf|yum|pkg|pkg-ips|pkg-freebsd|pkgin|nix|guix|spack|vcpkg|conan|zypper|pacman|xbps|xbps-install|emerge|rapps)
      printf '%s\n' 'distro'
      ;;
    *)
      printf '%s\n' ''
      ;;
  esac
}

# ## _vr_csv_has
# Returns 0 if a comma-separated list ($1) contains component ($2) or its canonical name ($3).
_vr_csv_has() {
  _vch_csv="${1:-}"
  _vch_raw="${2:-}"
  _vch_can="${3:-}"
  [ -n "$_vch_csv" ] || return 1
  case ",${_vch_csv}," in
    *",${_vch_raw},"*|*",${_vch_can},"*) return 0 ;;
  esac
  for _vch_tok in $(printf '%s' "$_vch_csv" | tr ',' ' '); do
    _vch_tok_can=$(libscript_canonical_component "$_vch_tok")
    if [ "$_vch_tok_can" = "$_vch_can" ] || [ "$_vch_tok_can" = "$_vch_raw" ]; then
      return 0
    fi
  done
  return 1
}

# ## libscript_resolve_target_platform
# Maps TARGET_OS and DISTRO_ID into one of the 8 canonical catalog platform keys.
libscript_resolve_target_platform() {
  _vrt_explicit="${1:-${LIBSCRIPT_TARGET_DISTRO:-${LIBSCRIPT_TARGET_OS:-}}}"
  _vrt_os=$(printf '%s' "${_vrt_explicit:-${TARGET_OS:-}}" | tr '[:upper:]' '[:lower:]')
  if [ -z "$_vrt_explicit" ]; then
    _vrt_id=$(printf '%s' "${DISTRO_ID:-${ID:-}}" | tr '[:upper:]' '[:lower:]')
    case "$_vrt_id" in
      ubuntu|pop|linuxmint) printf '%s\n' 'ubuntu'; return 0 ;;
      alpine) printf '%s\n' 'alpine'; return 0 ;;
      rocky|rhel|almalinux|centos|fedora|ol) printf '%s\n' 'rocky'; return 0 ;;
      omnios|illumos|smartos) printf '%s\n' 'omnios'; return 0 ;;
      freebsd) printf '%s\n' 'freebsd'; return 0 ;;
      debian|raspbian|kali) printf '%s\n' 'debian'; return 0 ;;
    esac
  fi
  case "$_vrt_os" in
    macos|darwin|osx) printf '%s\n' 'macos'; return 0 ;;
    windows|win32|win64|nt|mingw*|msys*|cygwin*) printf '%s\n' 'windows'; return 0 ;;
    alpine) printf '%s\n' 'alpine'; return 0 ;;
    ubuntu|jammy|noble) printf '%s\n' 'ubuntu'; return 0 ;;
    debian|bookworm|trixie|raspbian) printf '%s\n' 'debian'; return 0 ;;
    rocky|rockylinux|rhel|almalinux|centos|fedora|ol|ubi*) printf '%s\n' 'rocky'; return 0 ;;
    omnios|sunos|illumos|smartos|solaris) printf '%s\n' 'omnios'; return 0 ;;
    freebsd) printf '%s\n' 'freebsd'; return 0 ;;
  esac
  if [ -f '/etc/alpine-release' ]; then
    printf '%s\n' 'alpine'
  elif [ -f '/etc/redhat-release' ]; then
    printf '%s\n' 'rocky'
  elif [ -f '/etc/lsb-release' ] && grep -qi 'ubuntu' '/etc/lsb-release' 2>/dev/null; then
    printf '%s\n' 'ubuntu'
  else
    printf '%s\n' 'debian'
  fi
}

# ## libscript_default_pkg_mgr_for_platform
# Returns the canonical catalog primary package manager key for a target platform.
libscript_default_pkg_mgr_for_platform() {
  _vdp_plat="$1"
  _vdp_ovr="${2:-${LIBSCRIPT_PKG_MGR:-}}"
  if [ -n "$_vdp_ovr" ]; then
    case "$_vdp_ovr" in
      apt|apt-get) printf '%s\n' 'apt-get'; return 0 ;;
      homebrew|brew) printf '%s\n' 'brew'; return 0 ;;
      macports|port) printf '%s\n' 'port'; return 0 ;;
      winget) printf '%s\n' 'winget'; return 0 ;;
      chocolatey|choco) printf '%s\n' 'choco'; return 0 ;;
      scoop) printf '%s\n' 'scoop'; return 0 ;;
      apk) printf '%s\n' 'apk'; return 0 ;;
      dnf|yum) printf '%s\n' 'dnf'; return 0 ;;
      pkgin) printf '%s\n' 'pkgin'; return 0 ;;
      pkg-ips) printf '%s\n' 'pkg-ips'; return 0 ;;
      pkg-freebsd) printf '%s\n' 'pkg-freebsd'; return 0 ;;
      nix|guix|spack|vcpkg|conan|zypper|pacman|xbps|xbps-install|emerge|rapps)
        printf '%s\n' "$_vdp_ovr"
        return 0
        ;;
      pkg)
        if [ "$_vdp_plat" = 'omnios' ]; then
          printf '%s\n' 'pkg-ips'
        else
          printf '%s\n' 'pkg-freebsd'
        fi
        return 0
        ;;
    esac
  fi
  case "$_vdp_plat" in
    macos) printf '%s\n' 'brew' ;;
    windows) printf '%s\n' 'winget' ;;
    alpine) printf '%s\n' 'apk' ;;
    debian|ubuntu) printf '%s\n' 'apt-get' ;;
    rocky) printf '%s\n' 'dnf' ;;
    omnios) printf '%s\n' 'pkg-ips' ;;
    freebsd) printf '%s\n' 'pkg-freebsd' ;;
    *) printf '%s\n' 'apt-get' ;;
  esac
}

# ## _vr_expand_hybrid_policy
# Resolves hybrid policies (distro-backing, distro-runtimes) into concrete distro or libscript for a component.
_vr_expand_hybrid_policy() {
  _veh_policy="$1"
  _veh_comp="$2"
  case "$_veh_policy" in
    distro-backing)
      _veh_is_backing=0
      case "$_veh_comp" in
        postgres|mysql|mariadb|sqlite|redis|valkey|mongodb|meilisearch|rabbitmq|memcached|etcd|minio|openbao|clickhouse|opensearch|cassandra|cockroachdb|influxdb|couchdb|nats)
          _veh_is_backing=1
          ;;
        *)
          if _vr_ensure_jq && [ -f "$LIBSCRIPT_VARIANT_CATALOG" ]; then
            # shellcheck disable=SC2016
            _veh_role=$(_vr_jq_lf -r --arg c "$_veh_comp" '.components[$c].docker_hub.role // ""' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || true)
            # shellcheck disable=SC2016
            _veh_cat=$(_vr_jq_lf -r --arg c "$_veh_comp" '.components[$c].category // ""' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || true)
            if [ "$_veh_role" = 'backing_service' ] || [ "$_veh_cat" = 'databases' ] || [ "$_veh_cat" = 'caches' ] || [ "$_veh_cat" = 'message-brokers' ]; then
              _veh_is_backing=1
            fi
          fi
          ;;
      esac
      if [ "$_veh_is_backing" -eq 1 ]; then
        printf '%s\n' 'distro'
      else
        printf '%s\n' 'libscript'
      fi
      ;;
    distro-runtimes)
      _veh_is_rt=0
      case "$_veh_comp" in
        nodejs|python|go|rust|ruby|java|php|dotnet|bun|deno|cmake|ninja|git|jq|curl)
          _veh_is_rt=1
          ;;
        *)
          if _vr_ensure_jq && [ -f "$LIBSCRIPT_VARIANT_CATALOG" ]; then
            # shellcheck disable=SC2016
            _veh_role=$(_vr_jq_lf -r --arg c "$_veh_comp" '.components[$c].docker_hub.role // ""' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || true)
            # shellcheck disable=SC2016
            _veh_cat=$(_vr_jq_lf -r --arg c "$_veh_comp" '.components[$c].category // ""' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || true)
            if [ "$_veh_role" = 'base_runtime' ] || [ "$_veh_role" = 'toolchain' ] || [ "$_veh_cat" = 'languages' ] || [ "$_veh_cat" = 'toolchains' ]; then
              _veh_is_rt=1
            fi
          fi
          ;;
      esac
      if [ "$_veh_is_rt" -eq 1 ]; then
        printf '%s\n' 'distro'
      else
        printf '%s\n' 'libscript'
      fi
      ;;
    *)
      printf '%s\n' "$_veh_policy"
      ;;
  esac
}

# ## libscript_preferences_file_path
# Prints the active user or system persistent variant preferences.json path.
libscript_preferences_file_path() {
  if [ -n "${LIBSCRIPT_PREFERENCES_FILE:-}" ]; then
    printf '%s\n' "${LIBSCRIPT_PREFERENCES_FILE}"
    return 0
  fi
  if [ -n "${LIBSCRIPT_CONFIG_DIR:-}" ]; then
    printf '%s\n' "${LIBSCRIPT_CONFIG_DIR}/preferences.json"
    return 0
  fi
  _vpf_user="${HOME:-/root}/.config/libscript/preferences.json"
  if [ -f "$_vpf_user" ]; then
    printf '%s\n' "$_vpf_user"
    return 0
  fi
  if [ -f '/etc/libscript/preferences.json' ]; then
    printf '%s\n' '/etc/libscript/preferences.json'
    return 0
  fi
  printf '%s\n' "$_vpf_user"
}

# ## libscript_is_musl_host
# Detects musl libc on Alpine or musl-based Linux targets without invoking raw uname.
libscript_is_musl_host() {
  _vmh_plat=$(libscript_resolve_target_platform "${1:-}")
  if [ "$_vmh_plat" = 'alpine' ]; then
    return 0
  fi
  if [ "${LIBC_TYPE:-}" = 'musl' ] || [ "${LIBSCRIPT_TARGET_LIBC:-}" = 'musl' ]; then
    return 0
  fi
  set +f
  for _vmh_ld in /lib/ld-musl-*.so.1; do
    if [ -e "$_vmh_ld" ]; then
      set -f
      return 0
    fi
  done
  set -f
  return 1
}

# ## libscript_resolve_variant
# Evaluates the 8-level deterministic variant precedence chain for <component> [requested_version] [context].
libscript_resolve_variant() {
  _vrv_raw_comp="${1:-}"
  _vrv_req_ver="${2:-latest}"
  _vrv_ctx="${3:-cli}"
  _vrv_comp=$(libscript_canonical_component "$_vrv_raw_comp")
  _vrv_upper=$(libscript_comp_to_upper "$_vrv_comp")
  _vrv_raw_upper=$(libscript_comp_to_upper "$_vrv_raw_comp")
  _vrv_plat=$(libscript_resolve_target_platform '')
  if [ "$_vrv_ctx" = 'docker' ] || [ "$_vrv_ctx" = 'docker-compose' ] || [ "$_vrv_ctx" = 'compose' ]; then
    _vrd_plat_look='docker'
  else
    _vrd_plat_look="$_vrv_plat"
  fi

  _vrv_win_raw=''
  _vrv_prov=''

  # Level 1: Per-component CLI override
  _vrv_l1=$(printenv "LIBSCRIPT_CLI_COMPONENT_VARIANT_${_vrv_upper}" 2>/dev/null || printenv "LIBSCRIPT_CLI_COMPONENT_VARIANT_${_vrv_raw_upper}" 2>/dev/null || true)
  if [ -n "$_vrv_l1" ]; then
    _vrv_win_raw=$(libscript_normalize_variant_name "$_vrv_l1")
    _vrv_prov='1:cli-component-flag'
  elif _vr_csv_has "${LIBSCRIPT_DISTRO_COMPONENTS:-}" "$_vrv_raw_comp" "$_vrv_comp"; then
    _vrv_win_raw='distro'
    _vrv_prov='1:cli-distro-components'
  elif _vr_csv_has "${LIBSCRIPT_LIBSCRIPT_COMPONENTS:-}" "$_vrv_raw_comp" "$_vrv_comp"; then
    _vrv_win_raw='libscript'
    _vrv_prov='1:cli-libscript-components'
  fi

  # Level 2: Per-component environment variable (<COMP>_VARIANT, <COMP>_INSTALL_METHOD, <COMP>_PKG_MGR)
  if [ -z "$_vrv_win_raw" ]; then
    _vrv_l2_v=$(printenv "${_vrv_upper}_VARIANT" 2>/dev/null || printenv "${_vrv_raw_upper}_VARIANT" 2>/dev/null || true)
    if [ -n "$_vrv_l2_v" ]; then
      _vrv_win_raw=$(libscript_normalize_variant_name "$_vrv_l2_v")
      _vrv_prov="2:env:${_vrv_upper}_VARIANT"
    else
      _vrv_l2_im=$(printenv "${_vrv_upper}_INSTALL_METHOD" 2>/dev/null || printenv "${_vrv_raw_upper}_INSTALL_METHOD" 2>/dev/null || true)
      if [ -n "$_vrv_l2_im" ]; then
        _vrv_win_raw=$(libscript_normalize_variant_name "$_vrv_l2_im")
        _vrv_prov="2:env:${_vrv_upper}_INSTALL_METHOD"
      else
        _vrv_l2_pm=$(printenv "${_vrv_upper}_PKG_MGR" 2>/dev/null || printenv "${_vrv_raw_upper}_PKG_MGR" 2>/dev/null || true)
        if [ -n "$_vrv_l2_pm" ]; then
          _vrv_win_raw=$(libscript_normalize_variant_name "$_vrv_l2_pm")
          _vrv_prov="2:env:${_vrv_upper}_PKG_MGR"
        fi
      fi
    fi
  fi

  # Determine candidate manifest file if available
  _vrv_mf="${LIBSCRIPT_MANIFEST_FILE:-}"
  if [ -z "$_vrv_mf" ] && [ -f 'libscript.json' ]; then
    case "$_vrv_ctx" in
      manifest|install-deps|package|docker|docker-compose|compose|deploy|explain)
        _vrv_mf='libscript.json'
        ;;
    esac
  fi

  # Level 3: Per-dependency manifest field (deps.<comp>.variant or chained_packages[].variant)
  if [ -z "$_vrv_win_raw" ] && [ -n "$_vrv_mf" ] && [ -f "$_vrv_mf" ] && _vr_ensure_jq; then
    # shellcheck disable=SC2016
    _vrv_l3=$(_vr_jq_lf -r --arg r "$_vrv_raw_comp" --arg c "$_vrv_comp" '
      if ((.deps[$r] | type) == "object" and (.deps[$r].variant // "") != "") then .deps[$r].variant
      elif ((.deps[$c] | type) == "object" and (.deps[$c].variant // "") != "") then .deps[$c].variant
      elif ((.deps[$r] | type) == "object" and .deps[$r].build_custom == true) then "libscript"
      elif ((.deps[$c] | type) == "object" and .deps[$c].build_custom == true) then "libscript"
      elif ((.chained_packages // []) | map(select(.name == $r or .name == $c or .component == $r or .component == $c)) | .[0].variant // "") != "" then
        ((.chained_packages // []) | map(select(.name == $r or .name == $c or .component == $r or .component == $c)) | .[0].variant)
      else "" end
    ' "$_vrv_mf" 2>/dev/null || true)
    if [ -n "$_vrv_l3" ]; then
      _vrv_win_raw=$(libscript_normalize_variant_name "$_vrv_l3")
      _vrv_prov="3:manifest-dep:${_vrv_mf}"
    fi
  fi

  # Level 4: Global CLI flag (--variant, --prefer-distro, --prefer-libscript)
  if [ -z "$_vrv_win_raw" ] && [ -n "${LIBSCRIPT_CLI_VARIANT:-}" ]; then
    _vrv_win_raw=$(libscript_normalize_variant_name "${LIBSCRIPT_CLI_VARIANT}")
    _vrv_prov='4:cli-global-flag'
  fi

  # Level 5: Stack/profile manifest default (variant_policy.per_platform.<os> + variant_policy.default_variant)
  if [ -z "$_vrv_win_raw" ] && [ -n "$_vrv_mf" ] && [ -f "$_vrv_mf" ] && _vr_ensure_jq; then
    # shellcheck disable=SC2016
    _vrv_l5=$(_vr_jq_lf -r --arg p "$_vrd_plat_look" --arg p2 "$_vrv_plat" --arg r "$_vrv_raw_comp" --arg c "$_vrv_comp" '
      if ((.variant_policy.distro_components // []) | index($r) != null or index($c) != null) then "distro"
      elif ((.variant_policy.libscript_components // []) | index($r) != null or index($c) != null) then "libscript"
      elif (.variant_policy.per_platform[$p] // "") != "" then .variant_policy.per_platform[$p]
      elif (.variant_policy.per_platform[$p2] // "") != "" then .variant_policy.per_platform[$p2]
      elif (.variant_policy.default_variant // "") != "" then .variant_policy.default_variant
      else "" end
    ' "$_vrv_mf" 2>/dev/null || true)
    if [ -n "$_vrv_l5" ]; then
      _vrv_win_raw=$(libscript_normalize_variant_name "$_vrv_l5")
      _vrv_prov="5:manifest-policy:${_vrv_mf}"
    fi
  fi

  # Level 6: Global environment variable (LIBSCRIPT_VARIANT harmonized with LIBSCRIPT_DEFAULT_INSTALL_METHOD)
  if [ -z "$_vrv_win_raw" ]; then
    if [ -n "${LIBSCRIPT_VARIANT:-}" ]; then
      _vrv_win_raw=$(libscript_normalize_variant_name "${LIBSCRIPT_VARIANT}")
      _vrv_prov='6:env:LIBSCRIPT_VARIANT'
    elif [ -n "${LIBSCRIPT_DEFAULT_INSTALL_METHOD:-${LIBSCRIPT_GLOBAL_INSTALL_METHOD:-}}" ]; then
      _vrv_dim="${LIBSCRIPT_DEFAULT_INSTALL_METHOD:-${LIBSCRIPT_GLOBAL_INSTALL_METHOD:-}}"
      _vrv_win_raw=$(libscript_normalize_variant_name "$_vrv_dim")
      _vrv_prov='6:env:LIBSCRIPT_DEFAULT_INSTALL_METHOD'
    fi
  fi

  # Level 7: Host/user persistent config (preferences.json)
  if [ -z "$_vrv_win_raw" ]; then
    _vrv_pref=$(libscript_preferences_file_path)
    if [ -f "$_vrv_pref" ] && _vr_ensure_jq; then
      # shellcheck disable=SC2016
      _vrv_l7=$(_vr_jq_lf -r --arg r "$_vrv_raw_comp" --arg c "$_vrv_comp" --arg p "$_vrv_plat" '
        if (.pins[$r] // "") != "" then .pins[$r]
        elif (.pins[$c] // "") != "" then .pins[$c]
        elif (.per_platform[$p] // "") != "" then .per_platform[$p]
        elif (.default_variant // "") != "" then .default_variant
        else "" end
      ' "$_vrv_pref" 2>/dev/null || true)
      if [ -n "$_vrv_l7" ]; then
        _vrv_win_raw=$(libscript_normalize_variant_name "$_vrv_l7")
        _vrv_prov="7:preferences:${_vrv_pref}"
      fi
    fi
  fi

  # Level 8: Built-in non-breaking default (+ Alpine musl safety check)
  if [ -z "$_vrv_win_raw" ]; then
    case "$_vrv_ctx" in
      docker-compose|compose)
        _vrv_win_raw='distro-backing'
        _vrv_prov='8:default:compose-official-backing'
        ;;
      *)
        _vrv_win_raw='libscript'
        _vrv_prov='8:default:libscript'
        if libscript_is_musl_host "$_vrv_plat" && _vr_ensure_jq && [ -f "$LIBSCRIPT_VARIANT_CATALOG" ]; then
          # shellcheck disable=SC2016
          _vrv_musl_ok=$(_vr_jq_lf -r --arg c "$_vrv_comp" '.components[$c].musl_prebuilt_available // true' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || printf 'true')
          # shellcheck disable=SC2016
          _vrv_apk_ok=$(_vr_jq_lf -r --arg c "$_vrv_comp" '.components[$c].platforms.alpine.supported // false' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || printf 'false')
          if [ "$_vrv_musl_ok" = 'false' ] && [ "$_vrv_apk_ok" = 'true' ]; then
            if ! grep -Eq "/${_vrv_comp}[-_].*musl" "${LIBSCRIPT_ROOT_DIR}/_lib/checksums.txt" 2>/dev/null; then
              if [ "${LIBSCRIPT_STRICT_VARIANT:-0}" != '1' ] && [ "${LIBSCRIPT_ALPINE_PREFER_APK_ON_GLIBC_ONLY:-1}" = '1' ]; then
                _vrv_win_raw='distro'
                _vrv_prov='8:default:alpine-musl-native-apk'
              fi
            fi
          fi
        fi
        ;;
    esac
  fi

  LIBSCRIPT_WINNING_POLICY="${_vrv_win_raw}"
  LIBSCRIPT_WINNING_VARIANT=$(_vr_expand_hybrid_policy "$_vrv_win_raw" "$_vrv_comp")
  LIBSCRIPT_WINNING_PROVENANCE="${_vrv_prov}"
  export LIBSCRIPT_WINNING_POLICY LIBSCRIPT_WINNING_VARIANT LIBSCRIPT_WINNING_PROVENANCE
  printf '%s\n' "${LIBSCRIPT_WINNING_VARIANT}"
  unset _vrv_raw_comp _vrv_req_ver _vrv_ctx _vrv_comp _vrv_upper _vrv_raw_upper _vrv_plat _vrd_plat_look _vrv_win_raw _vrv_prov _vrv_mf || true
  return 0
}

# ## _vr_extract_ver_tokens
# Splits a requested version string ($1) into _VR_CLEAN_VER, _VR_MAJOR, _VR_MAJOR_MINOR, and _VR_MAJOR_NODOT.
_vr_extract_ver_tokens() {
  _vev_in="${1:-}"
  _VR_CLEAN_VER=$(printf '%s' "$_vev_in" | sed 's/^v//')
  case "$_VR_CLEAN_VER" in
    ''|latest|lts|stable|default|system|distro)
      _VR_CLEAN_VER=''
      _VR_MAJOR=''
      _VR_MAJOR_MINOR=''
      _VR_MAJOR_NODOT=''
      return 0
      ;;
  esac
  _VR_MAJOR="${_VR_CLEAN_VER%%.*}"
  _vev_rest="${_VR_CLEAN_VER#*.}"
  if [ "$_vev_rest" != "$_VR_CLEAN_VER" ]; then
    _vev_min="${_vev_rest%%.*}"
    _vev_min="${_vev_min%%-*}"
    _VR_MAJOR_MINOR="${_VR_MAJOR}.${_vev_min}"
    _VR_MAJOR_NODOT="${_VR_MAJOR}${_vev_min}"
  else
    _VR_MAJOR_MINOR="${_VR_MAJOR}"
    _VR_MAJOR_NODOT="${_VR_MAJOR}"
  fi
}

# ## _vr_interpolate_template
# Replaces {VERSION}, {MAJOR}, {MAJOR_MINOR}, and {MAJOR_NODOT} tokens in a catalog template string.
_vr_interpolate_template() {
  _vit_tpl="$1"
  _vit_ver="${2:-}"
  _vr_extract_ver_tokens "$_vit_ver"
  _vit_maj="${_VR_MAJOR:-}"
  _vit_mm="${_VR_MAJOR_MINOR:-}"
  _vit_mnd="${_VR_MAJOR_NODOT:-}"
  _vit_cv="${_VR_CLEAN_VER:-}"
  printf '%s\n' "$_vit_tpl" | awk -v v="$_vit_cv" -v mj="$_vit_maj" -v mm="$_vit_mm" -v mnd="$_vit_mnd" '{
    if (v != "") gsub(/\{VERSION\}/, v)
    if (mj != "") gsub(/\{MAJOR\}/, mj)
    if (mm != "") gsub(/\{MAJOR_MINOR\}/, mm)
    if (mnd != "") gsub(/\{MAJOR_NODOT\}/, mnd)
    print
  }'
}

# ## libscript_resolve_distro_pkg_spec
# Emits space-separated native package names for <component> <version> <target_os> <pkg_mgr> and exports stream/channel metadata.
libscript_resolve_distro_pkg_spec() {
  _vrd_raw_comp="$1"
  _vrd_ver="${2:-latest}"
  _vrd_os="${3:-}"
  _vrd_pm_in="${4:-}"
  _vrd_comp=$(libscript_canonical_component "$_vrd_raw_comp")
  _vrd_plat=$(libscript_resolve_target_platform "$_vrd_os")
  _vrd_pm=$(libscript_default_pkg_mgr_for_platform "$_vrd_plat" "$_vrd_pm_in")

  RESOLVED_DNF_MODULE_STREAM=''
  RESOLVED_IPS_MEDIATOR=''
  RESOLVED_REQUIRES_EPEL='0'
  RESOLVED_REQUIRES_EXTRA_PUB='0'
  RESOLVED_CHANNEL=''

  # Check manifest per-dependency distro_package_override first
  if [ -n "${LIBSCRIPT_MANIFEST_FILE:-}" ] && [ -f "${LIBSCRIPT_MANIFEST_FILE}" ] && _vr_ensure_jq; then
    # shellcheck disable=SC2016
    _vrd_ovr=$(_vr_jq_lf -r --arg r "$_vrd_raw_comp" --arg c "$_vrd_comp" '
      (.deps[$r].distro_package_override // .deps[$c].distro_package_override // "")
    ' "${LIBSCRIPT_MANIFEST_FILE}" 2>/dev/null || true)
    if [ -n "$_vrd_ovr" ]; then
      export RESOLVED_DNF_MODULE_STREAM RESOLVED_IPS_MEDIATOR RESOLVED_REQUIRES_EPEL RESOLVED_REQUIRES_EXTRA_PUB RESOLVED_CHANNEL
      printf '%s\n' "$_vrd_ovr"
      return 0
    fi
  fi

  _vr_extract_ver_tokens "$_vrd_ver"

  if _vr_ensure_jq && [ -f "$LIBSCRIPT_VARIANT_CATALOG" ]; then
    # shellcheck disable=SC2016
    _vrd_json=$(_vr_jq_lf -c --arg c "$_vrd_comp" --arg p "$_vrd_plat" --arg pm "$_vrd_pm" '
      (.components[$c].platforms[$p]) as $pd
      | if $pd == null then null
        elif $pd.pkg_mgr == $pm then $pd
        elif ($pd.alt_pkg_mgrs[$pm] != null) then ($pd + $pd.alt_pkg_mgrs[$pm] + {pkg_mgr: $pm})
        else $pd end
    ' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || printf 'null')

    if [ "$_vrd_json" != 'null' ] && [ -n "$_vrd_json" ]; then
      _vrd_sup=$(printf '%s\n' "$_vrd_json" | _vr_jq_lf -r 'if .supported == false then "0" else "1" end')
      if [ "$_vrd_sup" = '0' ]; then
        export RESOLVED_DNF_MODULE_STREAM RESOLVED_IPS_MEDIATOR RESOLVED_REQUIRES_EPEL RESOLVED_REQUIRES_EXTRA_PUB RESOLVED_CHANNEL
        return 1
      fi

      RESOLVED_CHANNEL=$(printf '%s\n' "$_vrd_json" | _vr_jq_lf -r '.channel // ""')
      _vrd_epel=$(printf '%s\n' "$_vrd_json" | _vr_jq_lf -r 'if .requires_epel == true then "1" else "0" end')
      _vrd_extra_pub=$(printf '%s\n' "$_vrd_json" | _vr_jq_lf -r 'if .requires_extra_publisher == true then "1" else "0" end')
      RESOLVED_REQUIRES_EPEL="$_vrd_epel"
      RESOLVED_REQUIRES_EXTRA_PUB="$_vrd_extra_pub"
      RESOLVED_IPS_MEDIATOR=$(printf '%s\n' "$_vrd_json" | _vr_jq_lf -r '.ips_mediator // ""')
      _vrd_mod_tpl=$(printf '%s\n' "$_vrd_json" | _vr_jq_lf -r '.dnf_module_stream // ""')
      if [ -n "$_vrd_mod_tpl" ] && [ -n "$_VR_MAJOR" ]; then
        RESOLVED_DNF_MODULE_STREAM=$(_vr_interpolate_template "$_vrd_mod_tpl" "$_vrd_ver")
      fi

      _vrd_pkgs=''
      if [ -n "$_VR_CLEAN_VER" ]; then
        # shellcheck disable=SC2016
        _vrd_pkgs=$(printf '%s\n' "$_vrd_json" | _vr_jq_lf -r \
          --arg cv "$_VR_CLEAN_VER" \
          --arg mm "$_VR_MAJOR_MINOR" \
          --arg mj "$_VR_MAJOR" '
          (.versioned_packages // {}) as $vp
          | if ($vp[$cv] // "") != "" then $vp[$cv]
            elif ($mm != "" and ($vp[$mm] // "") != "") then $vp[$mm]
            elif ($mj != "" and ($vp[$mj] // "") != "") then $vp[$mj]
            elif ($vp.template // "") != "" then $vp.template
            else "" end
        ')
        if [ -n "$_vrd_pkgs" ]; then
          _vrd_pkgs=$(_vr_interpolate_template "$_vrd_pkgs" "$_vrd_ver")
        fi
      fi

      if [ -z "$_vrd_pkgs" ]; then
        _vrd_pkgs=$(printf '%s\n' "$_vrd_json" | _vr_jq_lf -r '(.default_packages // []) | join(" ")')
      fi

      export RESOLVED_DNF_MODULE_STREAM RESOLVED_IPS_MEDIATOR RESOLVED_REQUIRES_EPEL RESOLVED_REQUIRES_EXTRA_PUB RESOLVED_CHANNEL
      if [ -z "$_vrd_pkgs" ] || [ "$_vrd_pkgs" = '__UNSUPPORTED__' ]; then
        return 1
      fi
      printf '%s\n' "$_vrd_pkgs"
      return 0
    fi
  fi

  # Fallback to pkg_mapper.sh (pkg_map.tsv)
  export RESOLVED_DNF_MODULE_STREAM RESOLVED_IPS_MEDIATOR RESOLVED_REQUIRES_EPEL RESOLVED_REQUIRES_EXTRA_PUB RESOLVED_CHANNEL
  _vrd_map_pm="$_vrd_pm"
  case "$_vrd_map_pm" in
    pkg-ips|pkg-freebsd) _vrd_map_pm='pkg' ;;
  esac
  if [ "$_vrd_plat" = 'omnios' ]; then
    PKG_MGR="$_vrd_map_pm" TARGET_OS='sunos' map_package "$_vrd_comp"
  else
    PKG_MGR="$_vrd_map_pm" TARGET_OS="$_vrd_plat" map_package "$_vrd_comp"
  fi
}

# ## libscript_probe_distro_candidate_version
# Queries live or mocked repository metadata to return the candidate version shipped by <pkg_mgr> for <component>.
libscript_probe_distro_candidate_version() {
  _vpc_comp=$(libscript_canonical_component "$1")
  _vpc_pm="$2"
  _vpc_spec="${3:-}"
  _vpc_upper=$(libscript_comp_to_upper "$_vpc_comp")

  # Support deterministic mock candidate versions for offline unit tests
  _vpc_mock=$(printenv "LIBSCRIPT_MOCK_CANDIDATE_VERSION_${_vpc_upper}" 2>/dev/null || printenv 'LIBSCRIPT_MOCK_CANDIDATE_VERSION' 2>/dev/null || true)
  if [ -n "$_vpc_mock" ]; then
    printf '%s\n' "$_vpc_mock"
    return 0
  fi

  if [ "${LIBSCRIPT_FORCE_OFFLINE:-0}" = '1' ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
    return 1
  fi

  if [ -z "$_vpc_spec" ]; then
    _vpc_plat=$(libscript_resolve_target_platform '')
    _vpc_spec=$(libscript_resolve_distro_pkg_spec "$_vpc_comp" 'latest' "$_vpc_plat" "$_vpc_pm" 2>/dev/null || true)
  fi
  _vpc_first="${_vpc_spec%% *}"
  [ -n "$_vpc_first" ] || return 1

  _vpc_cand=''
  case "$_vpc_pm" in
    apt-get|apt)
      if command -v apt-cache >/dev/null 2>&1; then
        _vpc_cand=$(apt-cache policy "$_vpc_first" 2>/dev/null | awk '/Candidate:/ { if ($2 != "(none)") print $2; exit }')
      fi
      ;;
    apk)
      if command -v apk >/dev/null 2>&1; then
        _vpc_cand=$(apk policy "$_vpc_first" 2>/dev/null | awk 'NR==2 { gsub(/:$/, "", $1); print $1; exit }')
      fi
      ;;
    dnf|yum)
      if command -v dnf >/dev/null 2>&1; then
        _vpc_cand=$(dnf info -q "$_vpc_first" 2>/dev/null | awk -F': ' '/^Version[[:space:]]*:/ { gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2); print $2; exit }')
      fi
      ;;
    pkg-freebsd)
      if command -v pkg >/dev/null 2>&1 && [ "${LIBSCRIPT_OFFLINE:-0}" != '1' ]; then
        _vpc_cand=$(pkg rquery '%v' "$_vpc_first" 2>/dev/null | head -n 1 || true)
      fi
      ;;
    pkg-ips)
      if command -v pkg >/dev/null 2>&1 && [ "${LIBSCRIPT_OFFLINE:-0}" != '1' ]; then
        _vpc_cand=$(pkg info -r "$_vpc_first" 2>/dev/null | awk -F': ' '/^[[:space:]]*Version:/ { gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2); print $2; exit }')
      fi
      ;;
    brew)
      if command -v brew >/dev/null 2>&1 && _vr_ensure_jq; then
        _vpc_cand=$(brew info --json=v2 "$_vpc_first" 2>/dev/null | _vr_jq_lf -r '.formulae[0].versions.stable // empty' 2>/dev/null || true)
      fi
      ;;
    port)
      if command -v port >/dev/null 2>&1; then
        _vpc_cand=$(port info --version "$_vpc_first" 2>/dev/null | awk '{ print $2; exit }')
      fi
      ;;
    winget)
      if command -v winget >/dev/null 2>&1 && [ "${LIBSCRIPT_OFFLINE:-0}" != '1' ]; then
        _vpc_cand=$(winget show --exact --id "$_vpc_first" --accept-source-agreements 2>/dev/null | awk -F': ' '/^Version:/ { gsub(/\r/, "", $2); print $2; exit }')
      fi
      ;;
  esac

  if [ -n "$_vpc_cand" ]; then
    printf '%s\n' "$_vpc_cand"
    return 0
  fi
  return 1
}

# ## _vr_normalize_pkg_ver
# Strips Debian epochs, package revisions, and leading 'v' from OS package version strings (e.g. 1:20.18.0-1ubuntu1 -> 20.18.0).
_vr_normalize_pkg_ver() {
  printf '%s\n' "${1:-}" | sed -e 's/^[0-9][0-9]*://' -e 's/^v//' -e 's/[-+~_].*$//'
}

# ## libscript_resolve_version_policy
# Resolves the effective version-satisfaction policy (exact | major | distro-default) for <component>.
libscript_resolve_version_policy() {
  _vr_pol_comp=$(libscript_canonical_component "${1:-}")
  _vr_pol_ver="${2:-latest}"
  _vr_pol_upper=$(libscript_comp_to_upper "$_vr_pol_comp")

  _vr_pol_val=$(printenv "${_vr_pol_upper}_VERSION_POLICY" 2>/dev/null || true)
  if [ -z "$_vr_pol_val" ] && [ -n "${LIBSCRIPT_CLI_VERSION_POLICY:-}" ]; then
    _vr_pol_val="${LIBSCRIPT_CLI_VERSION_POLICY}"
  fi
  if [ -z "$_vr_pol_val" ] && [ -n "${LIBSCRIPT_MANIFEST_FILE:-}" ] && [ -f "${LIBSCRIPT_MANIFEST_FILE}" ] && _vr_ensure_jq; then
    # shellcheck disable=SC2016
    _vr_pol_val=$(_vr_jq_lf -r --arg c "$_vr_pol_comp" '(.deps[$c].version_policy // .variant_policy.version_policy // "")' "${LIBSCRIPT_MANIFEST_FILE}" 2>/dev/null || true)
  fi
  if [ -z "$_vr_pol_val" ] && [ -n "${LIBSCRIPT_VERSION_POLICY:-}" ]; then
    _vr_pol_val="${LIBSCRIPT_VERSION_POLICY}"
  fi
  if [ -z "$_vr_pol_val" ]; then
    case "$_vr_pol_ver" in
      ''|latest|lts|stable|default|system|distro) _vr_pol_val='distro-default' ;;
      *) _vr_pol_val='major' ;;
    esac
  fi
  printf '%s\n' "$_vr_pol_val"
}

# ## libscript_resolve_fallback_policy
# Resolves the effective fallback behavior (libscript | error) when a distro variant cannot satisfy a request.
libscript_resolve_fallback_policy() {
  if [ "${LIBSCRIPT_STRICT_VARIANT:-0}" = '1' ] || [ "${LIBSCRIPT_CLI_VARIANT_FALLBACK:-}" = 'error' ]; then
    printf '%s\n' 'error'
    return 0
  fi
  if [ -n "${LIBSCRIPT_CLI_VARIANT_FALLBACK:-}" ]; then
    printf '%s\n' "${LIBSCRIPT_CLI_VARIANT_FALLBACK}"
    return 0
  fi
  if [ -n "${LIBSCRIPT_MANIFEST_FILE:-}" ] && [ -f "${LIBSCRIPT_MANIFEST_FILE}" ] && _vr_ensure_jq; then
    _vrf_mf=$(_vr_jq_lf -r '.variant_policy.fallback // ""' "${LIBSCRIPT_MANIFEST_FILE}" 2>/dev/null || true)
    if [ -n "$_vrf_mf" ]; then
      printf '%s\n' "$_vrf_mf"
      return 0
    fi
  fi
  printf '%s\n' "${LIBSCRIPT_VARIANT_FALLBACK:-libscript}"
}

# ## libscript_check_version_policy
# Verifies whether <candidate_version> satisfies <requested_version> under <version_policy>; returns 0 on match, 2 on fallback to libscript, or exits/returns 65 on strict error.
libscript_check_version_policy() {
  _vcv_comp=$(libscript_canonical_component "$1")
  _vcv_req="${2:-latest}"
  _vcv_cand="${3:-}"
  _vcv_pol="${4:-$(libscript_resolve_version_policy "$_vcv_comp" "$_vcv_req")}"
  _vcv_fb="${5:-$(libscript_resolve_fallback_policy)}"

  if [ "$_vcv_cand" = '__UNSUPPORTED__' ]; then
    if [ "$_vcv_fb" = 'error' ]; then
      log_error "Distro variant for '${_vcv_comp}' is unsupported on this platform and --strict-variant (fallback=error) is active."
      return 65
    fi
    log_warn "Distro variant for '${_vcv_comp}' is not available in official OS repositories; falling back to 'libscript' variant."
    LIBSCRIPT_WINNING_VARIANT='libscript'
    export LIBSCRIPT_WINNING_VARIANT
    return 2
  fi

  case "$_vcv_req" in
    ''|latest|lts|stable|default|system|distro) return 0 ;;
  esac
  if [ "$_vcv_pol" = 'distro-default' ] || [ -z "$_vcv_cand" ]; then
    return 0
  fi

  _vcv_norm_req=$(_vr_normalize_pkg_ver "$_vcv_req")
  _vcv_norm_cand=$(_vr_normalize_pkg_ver "$_vcv_cand")

  _vcv_ok=0
  case "$_vcv_pol" in
    exact)
      case "$_vcv_norm_cand" in
        "${_vcv_norm_req}"|"${_vcv_norm_req}".*) _vcv_ok=1 ;;
      esac
      ;;
    major|*)
      _vr_extract_ver_tokens "$_vcv_norm_req"
      _vcv_req_maj="$_VR_MAJOR"
      _vcv_req_mm="$_VR_MAJOR_MINOR"
      _vr_extract_ver_tokens "$_vcv_norm_cand"
      _vcv_cand_maj="$_VR_MAJOR"
      _vcv_cand_mm="$_VR_MAJOR_MINOR"
      case "$_vcv_comp" in
        python|ruby|php|go)
          if [ "$_vcv_req_mm" != "$_vcv_req_maj" ]; then
            [ "$_vcv_cand_mm" = "$_vcv_req_mm" ] && _vcv_ok=1
          else
            [ "$_vcv_cand_maj" = "$_vcv_req_maj" ] && _vcv_ok=1
          fi
          ;;
        *)
          [ "$_vcv_cand_maj" = "$_vcv_req_maj" ] && _vcv_ok=1
          ;;
      esac
      ;;
  esac

  if [ "$_vcv_ok" -eq 1 ]; then
    return 0
  fi

  if [ "$_vcv_fb" = 'error' ]; then
    log_error "Version policy '${_vcv_pol}' failed for '${_vcv_comp}': requested '${_vcv_req}', distro candidate is '${_vcv_cand}' (exit 65)."
    return 65
  fi

  log_warn "Distro candidate '${_vcv_cand}' for '${_vcv_comp}' does not satisfy requested '${_vcv_req}' (policy=${_vcv_pol}); falling back to 'libscript' variant."
  LIBSCRIPT_WINNING_VARIANT='libscript'
  export LIBSCRIPT_WINNING_VARIANT
  return 2
}

# ## libscript_resolve_distro_paths
# Resolves FHS BIN_DIR, CONF_DIR, DATA_DIR, LOG_DIR, and SERVICE_UNIT for <component> <target_os> <pkg_mgr> [version].
libscript_resolve_distro_paths() {
  _vrp_comp=$(libscript_canonical_component "$1")
  _vrp_plat=$(libscript_resolve_target_platform "${2:-}")
  _vrp_pm=$(libscript_default_pkg_mgr_for_platform "$_vrp_plat" "${3:-}")
  _vrp_ver="${4:-}"

  DISTRO_BIN_DIR='/usr/bin'
  DISTRO_CONF_DIR='/etc'
  DISTRO_DATA_DIR='/var/lib'
  DISTRO_LOG_DIR='/var/log'
  DISTRO_SERVICE_UNIT=''
  DISTRO_SERVICE_RCVAR=''
  DISTRO_INITDB_CMD=''

  if _vr_ensure_jq && [ -f "$LIBSCRIPT_VARIANT_CATALOG" ]; then
    # shellcheck disable=SC2016
    _vrp_doc=$(_vr_jq_lf -c --arg c "$_vrp_comp" --arg p "$_vrp_plat" --arg pm "$_vrp_pm" '
      (.components[$c].platforms[$p]) as $pd
      | if $pd == null then null
        elif ($pd.pkg_mgr != $pm and $pd.alt_pkg_mgrs[$pm] != null) then
          ($pd + $pd.alt_pkg_mgrs[$pm])
        else $pd end
    ' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || printf 'null')

    if [ "$_vrp_doc" != 'null' ] && [ -n "$_vrp_doc" ]; then
      DISTRO_BIN_DIR=$(printf '%s\n' "$_vrp_doc" | _vr_jq_lf -r '.paths.bin_dir // "/usr/bin"')
      DISTRO_CONF_DIR=$(printf '%s\n' "$_vrp_doc" | _vr_jq_lf -r '.paths.conf_dir // "/etc"')
      DISTRO_DATA_DIR=$(printf '%s\n' "$_vrp_doc" | _vr_jq_lf -r '.paths.data_dir // "/var/lib"')
      DISTRO_LOG_DIR=$(printf '%s\n' "$_vrp_doc" | _vr_jq_lf -r '.paths.log_dir // "/var/log"')
      DISTRO_SERVICE_UNIT=$(printf '%s\n' "$_vrp_doc" | _vr_jq_lf -r '.service.unit // ""')
      DISTRO_SERVICE_RCVAR=$(printf '%s\n' "$_vrp_doc" | _vr_jq_lf -r '.service.rcvar // ""')
      DISTRO_INITDB_CMD=$(printf '%s\n' "$_vrp_doc" | _vr_jq_lf -r '.service.initdb_cmd // ""')

      if [ -n "$_vrp_ver" ] && [ "$_vrp_ver" != 'latest' ]; then
        DISTRO_BIN_DIR=$(_vr_interpolate_template "$DISTRO_BIN_DIR" "$_vrp_ver")
        DISTRO_CONF_DIR=$(_vr_interpolate_template "$DISTRO_CONF_DIR" "$_vrp_ver")
        DISTRO_DATA_DIR=$(_vr_interpolate_template "$DISTRO_DATA_DIR" "$_vrp_ver")
        DISTRO_LOG_DIR=$(_vr_interpolate_template "$DISTRO_LOG_DIR" "$_vrp_ver")
        if [ -n "$DISTRO_SERVICE_UNIT" ]; then
          DISTRO_SERVICE_UNIT=$(_vr_interpolate_template "$DISTRO_SERVICE_UNIT" "$_vrp_ver")
        fi
      else
        # Strip unresolved {MAJOR}/{VERSION} placeholders cleanly using sensible defaults
        DISTRO_BIN_DIR=$(printf '%s\n' "$DISTRO_BIN_DIR" | sed -e 's|@{MAJOR}||g' -e 's|@{VERSION}||g' -e 's|/{MAJOR}||g' -e 's|-{MAJOR}|-16|g' -e 's|\\{MAJOR}|\\16|g')
        DISTRO_CONF_DIR=$(printf '%s\n' "$DISTRO_CONF_DIR" | sed -e 's|@{MAJOR}||g' -e 's|/{MAJOR}|/16|g' -e 's|-{MAJOR}|-16|g' -e 's|\\{MAJOR}|\\16|g')
        DISTRO_DATA_DIR=$(printf '%s\n' "$DISTRO_DATA_DIR" | sed -e 's|@{MAJOR}||g' -e 's|/{MAJOR}|/16|g' -e 's|-{MAJOR}|-16|g' -e 's|{MAJOR}|16|g')
      fi
    fi
  fi

  # Handle macOS Intel /usr/local Homebrew prefix fallback when /opt/homebrew is absent
  if [ "$_vrp_plat" = 'macos' ] && [ "$_vrp_pm" = 'brew' ] && [ ! -d '/opt/homebrew' ] && [ -d '/usr/local/Homebrew' ]; then
    DISTRO_BIN_DIR=$(printf '%s\n' "$DISTRO_BIN_DIR" | sed 's|^/opt/homebrew|/usr/local|')
    DISTRO_CONF_DIR=$(printf '%s\n' "$DISTRO_CONF_DIR" | sed 's|^/opt/homebrew|/usr/local|')
    DISTRO_DATA_DIR=$(printf '%s\n' "$DISTRO_DATA_DIR" | sed 's|^/opt/homebrew|/usr/local|')
    DISTRO_LOG_DIR=$(printf '%s\n' "$DISTRO_LOG_DIR" | sed 's|^/opt/homebrew|/usr/local|')
  fi

  FHS_BIN_DIR="$DISTRO_BIN_DIR"
  FHS_CONF_DIR="$DISTRO_CONF_DIR"
  FHS_DATA_DIR="$DISTRO_DATA_DIR"
  FHS_LOG_DIR="$DISTRO_LOG_DIR"
  SERVICE_UNIT="$DISTRO_SERVICE_UNIT"
  export DISTRO_BIN_DIR DISTRO_CONF_DIR DISTRO_DATA_DIR DISTRO_LOG_DIR DISTRO_SERVICE_UNIT DISTRO_SERVICE_RCVAR DISTRO_INITDB_CMD FHS_BIN_DIR FHS_CONF_DIR FHS_DATA_DIR FHS_LOG_DIR SERVICE_UNIT
  return 0
}

# ## libscript_receipt_path
# Returns the canonical installation receipt JSON path for <component> (mapping to strict FAT16 8.3 DATA/RECEIPTS/<COMP83>/RECEIPT.JSN on MS-DOS).
libscript_receipt_path() {
  _lrp_comp=$(libscript_canonical_component "${1:-}")
  if type libscript_dos83_enabled >/dev/null 2>&1 && libscript_dos83_enabled; then
    _lrp_d83=$(libscript_dos83_comp "$_lrp_comp")
    _lrp_data="${LIBSCRIPT_DATA_DIR:-${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/DATA}"
    printf '%s\n' "${_lrp_data}/RECEIPTS/${_lrp_d83}/RECEIPT.JSN"
    return 0
  fi
  _lrp_data="${LIBSCRIPT_DATA_DIR:-${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/data}"
  printf '%s\n' "${_lrp_data}/receipts/${_lrp_comp}/install_receipt.json"
}

# ## libscript_read_receipt_field
# Reads a top-level scalar or array field ($2) from <component>'s ($1) install_receipt.json.
libscript_read_receipt_field() {
  _rrf_file=$(libscript_receipt_path "${1:-}")
  _rrf_key="${2:-}"
  [ -f "$_rrf_file" ] || return 1
  if _vr_ensure_jq; then
    # shellcheck disable=SC2016
    _rrf_val=$(_vr_jq_lf -r --arg k "$_rrf_key" '
      (.[$k]) as $v
      | if $v == null then ""
        elif ($v | type) == "array" then ($v | join(" "))
        else ($v | tostring) end
    ' "$_rrf_file" 2>/dev/null || true)
    if [ -n "$_rrf_val" ]; then
      printf '%s\n' "$_rrf_val"
      return 0
    fi
    return 1
  fi
  _rrf_val=$(awk -v key="\"${_rrf_key}\"" '
    index($0, key) > 0 {
      line = $0
      sub(/^[^:]*:[[:space:]]*/, "", line)
      sub(/,[[:space:]]*$/, "", line)
      gsub(/^"|"$/, "", line)
      print line
      exit
    }
  ' "$_rrf_file" 2>/dev/null || true)
  if [ -n "$_rrf_val" ]; then
    printf '%s\n' "$_rrf_val"
    return 0
  fi
  return 1
}

# ## libscript_write_install_receipt
# Atomically records an idempotent install_receipt.json for <comp> <variant> <version> <pkg_mgr> <native_pkgs> <service_unit> <preexisting>.
libscript_write_install_receipt() {
  _wir_comp=$(libscript_canonical_component "${1:-}")
  [ -n "$_wir_comp" ] || return 0
  _wir_var="${2:-libscript}"
  _wir_ver="${3:-latest}"
  _wir_pm="${4:-libscript}"
  _wir_pkgs="${5:-}"
  _wir_svc="${6:-}"
  _wir_pre="${7:-false}"

  _wir_dst=$(libscript_receipt_path "$_wir_comp")
  _wir_dir=$(dirname -- "$_wir_dst")
  mkdir -p "$_wir_dir"

  # Preserve preexisting flag on idempotent re-runs of the same variant
  if [ -f "$_wir_dst" ]; then
    _wir_old_var=$(libscript_read_receipt_field "$_wir_comp" 'variant' 2>/dev/null || true)
    if [ "$_wir_old_var" = "$_wir_var" ]; then
      _wir_old_pre=$(libscript_read_receipt_field "$_wir_comp" 'preexisting' 2>/dev/null || true)
      if [ "$_wir_old_pre" = 'true' ] || [ "$_wir_old_pre" = 'false' ]; then
        _wir_pre="$_wir_old_pre"
      fi
    fi
  fi

  [ "$_wir_pre" = '1' ] && _wir_pre='true'
  [ "$_wir_pre" = '0' ] && _wir_pre='false'
  [ "$_wir_pre" != 'true' ] && _wir_pre='false'

  if type libscript_dos83_enabled >/dev/null 2>&1 && libscript_dos83_enabled; then
    _wir_tmp="${_wir_dir}/RECEIPT.TMP"
  else
    _wir_tmp="${_wir_dst}.tmp.$$"
  fi
  if _vr_ensure_jq; then
    # shellcheck disable=SC2016
    _vr_jq_lf -n \
      --arg comp "$_wir_comp" \
      --arg var "$_wir_var" \
      --arg ver "$_wir_ver" \
      --arg pm "$_wir_pm" \
      --arg pkgs "$_wir_pkgs" \
      --arg svc "$_wir_svc" \
      --argjson pre "$_wir_pre" \
      '{
        component: $comp,
        variant: $var,
        version: $ver,
        pkg_mgr: $pm,
        native_packages: (if $pkgs == "" then [] else ($pkgs | split(" ") | map(select(length > 0))) end),
        service_unit: $svc,
        preexisting: $pre
      }' > "$_wir_tmp"
  else
    _wir_arr=''
    for _wp in $_wir_pkgs; do
      _wir_arr="${_wir_arr}${_wir_arr:+, }\"${_wp}\""
    done
    cat <<EOF_RECEIPT > "$_wir_tmp"
{
  "component": "${_wir_comp}",
  "variant": "${_wir_var}",
  "version": "${_wir_ver}",
  "pkg_mgr": "${_wir_pm}",
  "native_packages": [${_wir_arr}],
  "service_unit": "${_wir_svc}",
  "preexisting": ${_wir_pre}
}
EOF_RECEIPT
  fi

  if [ -f "$_wir_dst" ] && cmp -s "$_wir_tmp" "$_wir_dst"; then
    rm -f "$_wir_tmp"
    return 0
  fi
  mv -f "$_wir_tmp" "$_wir_dst"
}

# ## libscript_distro_use
# Switches active version for a distro-variant component via OS mediators/alternatives/keg shims or emits a single-version diagnostic.
libscript_distro_use() {
  _ldu_comp=$(libscript_canonical_component "${1:-}")
  _ldu_ver="${2:-latest}"
  _ldu_plat=$(libscript_resolve_target_platform '')
  _ldu_pm=$(libscript_default_pkg_mgr_for_platform "$_ldu_plat" '')
  _ldu_pkgs=$(libscript_resolve_distro_pkg_spec "$_ldu_comp" "$_ldu_ver" "$_ldu_plat" "$_ldu_pm" 2>/dev/null || true)
  libscript_resolve_distro_paths "$_ldu_comp" "$_ldu_plat" "$_ldu_pm" "$_ldu_ver"
  _vr_extract_ver_tokens "$_ldu_ver"
  _ldu_maj="${_VR_MAJOR:-}"
  _ldu_mm="${_VR_MAJOR_MINOR:-}"

  case "$_ldu_pm" in
    pkg-ips)
      if [ -n "${RESOLVED_IPS_MEDIATOR:-}" ] && [ -n "$_ldu_maj" ]; then
        if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
          log_info "[DRY-RUN] (pkg-ips) pkg set-mediator -V ${_ldu_maj} ${RESOLVED_IPS_MEDIATOR}"
        elif command -v pkg >/dev/null 2>&1; then
          priv pkg set-mediator -V "$_ldu_maj" "${RESOLVED_IPS_MEDIATOR}" 2>/dev/null || log_warn "Could not set IPS mediator ${RESOLVED_IPS_MEDIATOR} to ${_ldu_maj}; aligning LIBSCRIPT_HOME shims."
        fi
      fi
      ;;
    apt-get|dnf)
      _ldu_alt_bin="$_ldu_comp"
      [ "$_ldu_comp" = 'nodejs' ] && _ldu_alt_bin='node'
      [ "$_ldu_comp" = 'python' ] && _ldu_alt_bin='python3'
      [ "$_ldu_comp" = 'java' ] && _ldu_alt_bin='java'
      if [ -n "$_ldu_maj" ] && [ -x "${DISTRO_BIN_DIR}/${_ldu_alt_bin}" ]; then
        if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
          log_info "[DRY-RUN] (${_ldu_pm}) update-alternatives --set ${_ldu_alt_bin} ${DISTRO_BIN_DIR}/${_ldu_alt_bin}"
        elif command -v update-alternatives >/dev/null 2>&1 && update-alternatives --list "$_ldu_alt_bin" >/dev/null 2>&1; then
          priv update-alternatives --set "$_ldu_alt_bin" "${DISTRO_BIN_DIR}/${_ldu_alt_bin}" 2>/dev/null || true
        fi
      fi
      ;;
    port)
      if [ -n "$_ldu_maj" ]; then
        _ldu_port_group=''
        case "$_ldu_comp" in
          python) _ldu_port_group="python python$(printf '%s' "$_ldu_mm" | tr -d '.')" ;;
          nodejs) _ldu_port_group="nodejs nodejs${_ldu_maj}" ;;
          postgres) _ldu_port_group="postgresql postgresql${_ldu_maj}" ;;
          php) _ldu_port_group="php php$(printf '%s' "$_ldu_mm" | tr -d '.')" ;;
        esac
        if [ -n "$_ldu_port_group" ]; then
          if [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
            log_info "[DRY-RUN] (port) port select --set ${_ldu_port_group}"
          elif command -v port >/dev/null 2>&1; then
            # shellcheck disable=SC2086
            priv port select --set $_ldu_port_group 2>/dev/null || true
          fi
        fi
      fi
      ;;
    brew)
      _ldu_first_pkg="${_ldu_pkgs%% *}"
      if [ -n "$_ldu_first_pkg" ]; then
        for _ldu_bp in "/opt/homebrew/opt/${_ldu_first_pkg}/bin" "/usr/local/opt/${_ldu_first_pkg}/bin"; do
          if [ -d "$_ldu_bp" ]; then
            DISTRO_BIN_DIR="$_ldu_bp"
            break
          fi
        done
      fi
      ;;
  esac

  _ldu_home="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}"
  _ldu_tag="${_ldu_ver:-distro}"
  [ "$_ldu_tag" = 'latest' ] && _ldu_tag='distro'
  if [ -d "$DISTRO_BIN_DIR" ]; then
    mkdir -p "${_ldu_home}/${_ldu_comp}/${_ldu_tag}/bin" "${_ldu_home}/bin"
    _ldu_bins=''
    if _vr_ensure_jq && [ -f "$LIBSCRIPT_VARIANT_CATALOG" ]; then
      # shellcheck disable=SC2016
      _ldu_bins=$(_vr_jq_lf -r --arg c "$_ldu_comp" '(.components[$c].binary_names // [])[]' "$LIBSCRIPT_VARIANT_CATALOG" 2>/dev/null || true)
    fi
    [ -z "$_ldu_bins" ] && _ldu_bins="$_ldu_comp"
    for _ldu_b in $_ldu_bins; do
      if [ -x "${DISTRO_BIN_DIR}/${_ldu_b}" ]; then
        ln -sf "${DISTRO_BIN_DIR}/${_ldu_b}" "${_ldu_home}/${_ldu_comp}/${_ldu_tag}/bin/${_ldu_b}"
        ln -sf "${DISTRO_BIN_DIR}/${_ldu_b}" "${_ldu_home}/bin/${_ldu_b}"
      fi
    done
    (cd "${_ldu_home}/${_ldu_comp}" && ln -sfn "$_ldu_tag" 'default' 2>/dev/null || ln -sf "$_ldu_tag" 'default' 2>/dev/null || true)
  fi
  log_info "Active distro variant for '${_ldu_comp}' (${_ldu_ver}) aligned via ${_ldu_pm} (FHS bin: ${DISTRO_BIN_DIR})."
  return 0
}

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_vr_caller_dir:-}" ] && SCRIPT_DIR="${_vr_caller_dir}"
[ -n "${_vr_caller_this:-}" ] && THIS_FILE="${_vr_caller_this}"
unset SCRIPT_NAME _vr_caller_this _vr_caller_dir || true
