#!/bin/sh
# ## Overview
# Shared T3 Docker/Compose spec normalizer, ADD cache resolver, and idempotent writer helpers.
# ## Usage
# Sourced internally by `synthesis/docker/build_dockerfile.sh` and `synthesis/docker/build_compose.sh`.

set -feu; __dc_caller_this="${THIS_FILE:-}"; __dc_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${__dc_caller_dir:-}" ] && SCRIPT_DIR="${__dc_caller_dir}"
    [ -n "${__dc_caller_this:-}" ] && THIS_FILE="${__dc_caller_this}"
    unset SCRIPT_NAME __dc_caller_this __dc_caller_dir || true
    if (return 0 2>/dev/null); then return 0; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR

# ## docker_ensure_jq
# Ensures the jq JSON processor is available on PATH, bootstrapping _lib/utilities/jq if needed.
docker_ensure_jq() {
  if command -v jq >/dev/null 2>&1; then
    return 0
  fi
  if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
    _dej_this="${THIS_FILE:-}"
    _dej_dir="${SCRIPT_DIR:-}"
    _dej_st="${STACK:-}"
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
    unset SCRIPT_NAME || true
    THIS_FILE="$_dej_this"
    SCRIPT_DIR="$_dej_dir"
    STACK="$_dej_st"
    export STACK
  fi
  if ! command -v jq >/dev/null 2>&1; then
    STACK='' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install jq latest >/dev/null 2>&1 || true
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
      _dej_this="${THIS_FILE:-}"
      _dej_dir="${SCRIPT_DIR:-}"
      _dej_st="${STACK:-}"
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
      unset SCRIPT_NAME || true
      THIS_FILE="$_dej_this"
      SCRIPT_DIR="$_dej_dir"
      STACK="$_dej_st"
      export STACK
    fi
  fi
  command -v jq >/dev/null 2>&1
}

# ## docker_normalize_base_image
# Normalizes shorthand OS base image aliases (debian, alpine, ubuntu, rocky, windows) via engine/catalog/official_variants.json.
docker_normalize_base_image() {
  _dnb_img="${1:-debian:bookworm-slim}"
  _dnb_cat="${LIBSCRIPT_ROOT_DIR}/engine/catalog/official_variants.json"
  case "$_dnb_img" in
    '') printf '%s\n' 'debian:bookworm-slim'; return 0 ;;
    debian|bookworm) printf '%s\n' 'debian:bookworm-slim'; return 0 ;;
    trixie|debian:trixie) printf '%s\n' 'debian:trixie-slim'; return 0 ;;
    ubuntu|noble) printf '%s\n' 'ubuntu:24.04'; return 0 ;;
    jammy) printf '%s\n' 'ubuntu:22.04'; return 0 ;;
    alpine) printf '%s\n' 'alpine:3.21'; return 0 ;;
    rocky|rockylinux|rocky9) printf '%s\n' 'rockylinux:9-minimal'; return 0 ;;
    rocky10|rockylinux:10) printf '%s\n' 'rockylinux/rockylinux:10'; return 0 ;;
    windows|nanoserver) printf '%s\n' 'mcr.microsoft.com/windows/nanoserver:ltsc2022'; return 0 ;;
    servercore) printf '%s\n' 'mcr.microsoft.com/windows/servercore:ltsc2022'; return 0 ;;
  esac
  if [ -f "$_dnb_cat" ] && command -v jq >/dev/null 2>&1; then
    _dnb_res=$(jq -r --arg k "$_dnb_img" '
      (.os_base_images[$k].default_image // (
        [ .os_base_images | to_entries[] | select((.value.aliases // []) | index($k) != null) | .value.default_image ][0]
      ) // "")
    ' "$_dnb_cat" 2>/dev/null | tr -d '\r' || true)
    if [ -n "$_dnb_res" ]; then
      printf '%s\n' "$_dnb_res"
      return 0
    fi
  fi
  printf '%s\n' "$_dnb_img"
}

# ## docker_normalize_arch
# Maps CPU architecture identifiers to 'arm64' or 'x64' for catalog lookups.
docker_normalize_arch() {
  case "${1:-x64}" in
    arm64|aarch64) printf '%s\n' 'arm64' ;;
    *) printf '%s\n' 'x64' ;;
  esac
}

# ## docker_oci_arch
# Maps CPU architecture identifiers to OCI TARGETARCH tokens ('arm64' or 'amd64').
docker_oci_arch() {
  case "${1:-amd64}" in
    arm64|aarch64) printf '%s\n' 'arm64' ;;
    *) printf '%s\n' 'amd64' ;;
  esac
}

# ## docker_is_valid_sha256
# Returns 0 iff the given string is a verified non-placeholder 64-character hex SHA-256 digest.
docker_is_valid_sha256() {
  _dvs_hex=$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')
  case "$_dvs_hex" in
    ''|skip|e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855|0000000000000000000000000000000000000000000000000000000000000000)
      return 1
      ;;
  esac
  printf '%s\n' "$_dvs_hex" | grep -Eq '^[0-9a-f]{64}$'
}

# ## docker_csv_contains
# Returns 0 if a comma-separated list ($1) contains an exact component identifier ($2).
docker_csv_contains() {
  _dcc_list="${1:-}"
  _dcc_item="${2:-}"
  [ -n "$_dcc_list" ] || return 1
  [ -n "$_dcc_item" ] || return 1
  case ",${_dcc_list}," in
    *",${_dcc_item},"*) return 0 ;;
    *) return 1 ;;
  esac
}

# ## docker_should_use_official_image
# Decides whether component ($1) should reuse an official upstream OCI image (0) or build a custom LibScript Dockerfile (1).
docker_should_use_official_image() {
  _dsu_comp="$1"
  _dsu_strategy="${2:-official-backing}"
  _dsu_offline="${3:-0}"
  _dsu_reuse_exp="${4:-0}"
  _dsu_off_csv="${5:-}"
  _dsu_cust_csv="${6:-}"
  _dsu_t0="${LIBSCRIPT_ROOT_DIR}/engine/catalog/official_variants.json"
  _dsu_reg="${LIBSCRIPT_ROOT_DIR}/synthesis/docker/official_images.json"

  if docker_csv_contains "$_dsu_cust_csv" "$_dsu_comp"; then
    return 1
  fi
  _dsu_cat=''
  if [ -f "$_dsu_t0" ]; then
    _dsu_cat=$(jq -r --arg c "$_dsu_comp" '.components[$c].docker_hub.role // ""' "$_dsu_t0" 2>/dev/null | tr -d '\r' || printf '')
  fi
  if [ -z "$_dsu_cat" ] && [ -f "$_dsu_reg" ]; then
    _dsu_cat=$(jq -r --arg c "$_dsu_comp" '.images[$c].category // ""' "$_dsu_reg" 2>/dev/null | tr -d '\r' || printf '')
  fi
  if [ -z "$_dsu_cat" ]; then
    return 1
  fi
  if docker_csv_contains "$_dsu_off_csv" "$_dsu_comp"; then
    return 0
  fi
  if [ "$_dsu_offline" = '1' ] && [ "$_dsu_reuse_exp" != '1' ]; then
    return 1
  fi
  case "$_dsu_strategy" in
    all-custom|none|libscript) return 1 ;;
    official-all|distro) return 0 ;;
    official-runtimes|distro-runtimes)
      if [ "$_dsu_cat" = 'base_runtime' ] || [ "$_dsu_cat" = 'toolchain' ]; then
        return 0
      fi
      return 1
      ;;
    official-backing|distro-backing|*)
      if [ "$_dsu_cat" = 'backing_service' ]; then
        return 0
      fi
      return 1
      ;;
  esac
}

# ## docker_resolve_official_image_ref
# Resolves the concrete upstream image:tag string for component ($1) and requested version ($2).
docker_resolve_official_image_ref() {
  _dro_comp="$1"
  _dro_ver="${2:-latest}"
  _dro_fam="${3:-}"
  _dro_t0="${LIBSCRIPT_ROOT_DIR}/engine/catalog/official_variants.json"
  _dro_reg="${LIBSCRIPT_ROOT_DIR}/synthesis/docker/official_images.json"
  if [ -f "$_dro_t0" ]; then
    _dro_out=$(jq -r --arg c "$_dro_comp" --arg v "$_dro_ver" --arg f "$_dro_fam" '
      (.components[$c].docker_hub) as $e
      | if $e == null then ""
        elif ($v == "" or $v == "latest" or $v == "lts" or $v == "stable" or $v == "null") then
          if ($f != "" and ($e.tag_templates[$f] // "") != "") then
            ($e.default_tag | split("-")[0]) as $dv
            | $e.image_repo + ":" + ($e.tag_templates[$f] | gsub("\\{VERSION\\}"; $dv))
          else
            $e.image_repo + ":" + $e.default_tag
          end
        else
          ($v | sub("^v"; "")) as $clean_v
          | (($f != "" and ($e.tag_templates[$f] // "") != "") | if . then $e.tag_templates[$f] else $e.tag_template end) as $tpl
          | $e.image_repo + ":" + ($tpl | gsub("\\{VERSION\\}"; $clean_v))
        end
    ' "$_dro_t0" 2>/dev/null | tr -d '\r' || true)
    if [ -n "$_dro_out" ]; then
      printf '%s\n' "$_dro_out"
      return 0
    fi
  fi
  jq -r --arg c "$_dro_comp" --arg v "$_dro_ver" '
    (.images[$c]) as $e
    | if $e == null then ""
      elif ($v == "" or $v == "latest" or $v == "lts" or $v == "stable" or $v == "null") then
        $e.image_repo + ":" + $e.default_tag
      else
        ($v | sub("^v"; "")) as $clean_v
        | $e.image_repo + ":" + ($e.tag_template | gsub("\\{VERSION\\}"; $clean_v))
      end
  ' "$_dro_reg" | tr -d '\r'
}

# ## docker_format_add_line
# Formats a Dockerfile ADD instruction, optionally injecting BuildKit --checksum=sha256:<digest>.
docker_format_add_line() {
  _dfa_url_expr="$1"
  _dfa_dest="$2"
  _dfa_sha="${3:-}"
  _dfa_use_cs="${4:-0}"
  if [ "$_dfa_use_cs" = '1' ] && docker_is_valid_sha256 "$_dfa_sha"; then
    _dfa_low=$(printf '%s' "$_dfa_sha" | tr '[:upper:]' '[:lower:]')
    printf 'ADD --checksum=sha256:%s %s %s\n' "$_dfa_low" "$_dfa_url_expr" "$_dfa_dest"
  else
    printf 'ADD %s %s\n' "$_dfa_url_expr" "$_dfa_dest"
  fi
}

# ## docker_ensure_manifests_catalog
# Returns the path to the cached _lib manifest catalog JSON array, generating it if absent.
docker_ensure_manifests_catalog() {
  _dmc_work="$1"
  _dmc_cache="${LIBSCRIPT_ROOT_DIR}/cache/manifests_catalog_v2.json"
  if [ -s "$_dmc_cache" ] && jq -e 'type == "array" and length > 0' "$_dmc_cache" >/dev/null 2>&1; then
    printf '%s\n' "$_dmc_cache"
    return 0
  fi
  _dmc_tmp="${_dmc_work}/manifests_catalog.json"
  find "${LIBSCRIPT_ROOT_DIR}/_lib" -name 'manifest.json' -exec jq '.' {} + 2>/dev/null | jq -s '.' > "$_dmc_tmp" 2>/dev/null || printf '[]\n' > "$_dmc_tmp"
  printf '%s\n' "$_dmc_tmp"
}

# ## docker_build_spec_json
# Normalizes CLI triples, libscript.json, packaging.json, or workload directories into $WORK_DIR/spec.json.
docker_build_spec_json() {
  _dbs_work="$1"
  _dbs_arch="$2"
  _dbs_app_name="$3"
  _dbs_app_ver="$4"
  _dbs_with_caddy="${5:-0}"
  shift 5

  docker_ensure_jq
  _dbs_mode='cli'
  _dbs_wdir=''
  _dbs_input_json="${_dbs_work}/empty_obj.json"
  _dbs_res_json="${_dbs_work}/empty_res.json"
  _dbs_bundle_json="${_dbs_work}/null_bundle.json"
  _dbs_cli_file="${_dbs_work}/cli_triples.tsv"
  printf '{}\n' > "$_dbs_input_json"
  printf '{"selected":[]}\n' > "$_dbs_res_json"
  printf 'null\n' > "$_dbs_bundle_json"
  : > "$_dbs_cli_file"

  if [ $# -eq 1 ]; then
    _dbs_t1="$1"
    if [ "$_dbs_t1" = 'openedx' ] || [ "$_dbs_t1" = 'workloads/apps/openedx' ] || [ "${_dbs_t1%/}" = "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx" ] || [ "$_dbs_t1" = "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/packaging.json" ] || [ "$_dbs_t1" = 'workloads/apps/openedx/packaging.json' ]; then
      _dbs_mode='openedx'
      _dbs_wdir='workloads/apps/openedx'
      _dbs_input_json="${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/packaging.json"
      if [ -f "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/offline_bundle.linux.json" ]; then
        _dbs_bundle_json="${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/offline_bundle.linux.json"
      elif [ -f "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/offline_bundle.json" ]; then
        _dbs_bundle_json="${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/offline_bundle.json"
      fi
    elif [ -d "$_dbs_t1" ] && [ -f "${_dbs_t1%/}/packaging.json" ]; then
      _dbs_mode='packaging'
      _dbs_abs_d=$(cd -- "$_dbs_t1" && pwd)
      _dbs_wdir="${_dbs_abs_d#"${LIBSCRIPT_ROOT_DIR}"/}"
      [ "$_dbs_wdir" = "$_dbs_abs_d" ] && _dbs_wdir=''
      _dbs_input_json="${_dbs_abs_d}/packaging.json"
      if [ -f "${_dbs_abs_d}/offline_bundle.linux.json" ]; then
        _dbs_bundle_json="${_dbs_abs_d}/offline_bundle.linux.json"
      elif [ -f "${_dbs_abs_d}/offline_bundle.json" ]; then
        _dbs_bundle_json="${_dbs_abs_d}/offline_bundle.json"
      fi
    elif [ -f "$_dbs_t1" ] && printf '%s\n' "$_dbs_t1" | grep -Eq '\.json$'; then
      if jq -e '.upgrade_code != null or .chained_packages != null or .linux_package != null' "$_dbs_t1" >/dev/null 2>&1; then
        _dbs_mode='packaging'
        _dbs_input_json="$_dbs_t1"
        _dbs_pkg_dir=$(cd -- "$(dirname -- "$_dbs_t1")" && pwd)
        _dbs_stem=$(basename -- "$_dbs_t1" .packaging.json)
        if [ -f "${_dbs_pkg_dir}/${_dbs_stem}.offline_bundle.linux.json" ]; then
          _dbs_bundle_json="${_dbs_pkg_dir}/${_dbs_stem}.offline_bundle.linux.json"
        elif [ -f "${_dbs_pkg_dir}/offline_bundle.linux.json" ]; then
          _dbs_bundle_json="${_dbs_pkg_dir}/offline_bundle.linux.json"
        elif [ -f "${_dbs_pkg_dir}/offline_bundle.json" ]; then
          _dbs_bundle_json="${_dbs_pkg_dir}/offline_bundle.json"
        fi
        if [ "$_dbs_stem" = 'openedx' ] || [ "$(jq -r '.name // ""' "$_dbs_t1" 2>/dev/null)" = 'openedx' ]; then
          _dbs_mode='openedx'
          _dbs_wdir='workloads/apps/openedx'
        fi
      else
        _dbs_mode='libscript'
        _dbs_input_json="$_dbs_t1"
        STACK='' "${LIBSCRIPT_ROOT_DIR}/engine/solver/resolve_stack.sh" "$_dbs_t1" > "$_dbs_res_json" 2>/dev/null || printf '{"selected":[]}\n' > "$_dbs_res_json"
      fi
    fi
  elif [ $# -eq 0 ] && [ -f 'libscript.json' ]; then
    _dbs_mode='libscript'
    _dbs_input_json='libscript.json'
    STACK='' "${LIBSCRIPT_ROOT_DIR}/engine/solver/resolve_stack.sh" 'libscript.json' > "$_dbs_res_json" 2>/dev/null || printf '{"selected":[]}\n' > "$_dbs_res_json"
  fi

  if [ "$_dbs_mode" = 'cli' ]; then
    while [ $# -gt 0 ]; do
      _c_pkg="$1"
      _c_ver='latest'
      _c_url=''
      if [ $# -ge 2 ] && printf '%s\n' "${2:-}" | grep -Eq '^https?://'; then
        _c_url="$2"
        shift 2
      elif [ $# -ge 2 ] && printf '%s\n' "${2:-}" | grep -Eq '^([0-9]|v[0-9]|latest$|lts$|stable$|nightly$|main$|master$|release/|open-release/|verawood|quince|redwood|sumac|teak)'; then
        _c_ver="$2"
        if [ $# -ge 3 ] && printf '%s\n' "${3:-}" | grep -Eq '^https?://'; then
          _c_url="$3"
          shift 3
        else
          shift 2
        fi
      else
        shift
      fi
      printf '%s\t%s\t%s\n' "$_c_pkg" "$_c_ver" "$_c_url" >> "$_dbs_cli_file"
      if [ "$_c_pkg" = 'openedx' ] && [ ! -f "$_dbs_bundle_json" ]; then
        if [ -f "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/offline_bundle.linux.json" ]; then
          _dbs_bundle_json="${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/offline_bundle.linux.json"
        fi
      fi
    done
    if grep -q '^openedx	' "$_dbs_cli_file" 2>/dev/null && [ -f "${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/offline_bundle.linux.json" ]; then
      _dbs_bundle_json="${LIBSCRIPT_ROOT_DIR}/workloads/apps/openedx/offline_bundle.linux.json"
    fi
  fi

  _dbs_mf_cat=$(docker_ensure_manifests_catalog "$_dbs_work")
  _dbs_cs_file="${LIBSCRIPT_ROOT_DIR}/_lib/checksums.txt"
  if [ ! -f "$_dbs_cs_file" ]; then
    _dbs_cs_file="${_dbs_work}/empty_cs.txt"
    : > "$_dbs_cs_file"
  fi

  _dbs_t0_cat="${LIBSCRIPT_ROOT_DIR}/engine/catalog/official_variants.json"
  if [ ! -f "$_dbs_t0_cat" ]; then
    _dbs_t0_cat="${_dbs_work}/empty_t0_cat.json"
    printf '{"components":{}}\n' > "$_dbs_t0_cat"
  fi

  jq -n \
    --slurpfile variants_catalog "$_dbs_t0_cat" \
    --slurpfile official "${LIBSCRIPT_ROOT_DIR}/synthesis/docker/official_images.json" \
    --slurpfile catalog "${LIBSCRIPT_ROOT_DIR}/synthesis/docker/artifact_catalog.json" \
    --rawfile checksums "$_dbs_cs_file" \
    --slurpfile manifests "$_dbs_mf_cat" \
    --slurpfile bundle "$_dbs_bundle_json" \
    --slurpfile input_doc "$_dbs_input_json" \
    --slurpfile resolved_doc "$_dbs_res_json" \
    --rawfile cli_raw "$_dbs_cli_file" \
    --arg mode "$_dbs_mode" \
    --arg target_arch "$(docker_normalize_arch "$_dbs_arch")" \
    --arg app_name_ovr "$_dbs_app_name" \
    --arg app_ver_ovr "$_dbs_app_ver" \
    --arg workload_dir "$_dbs_wdir" \
    --arg with_caddy "$_dbs_with_caddy" \
    -f "${LIBSCRIPT_ROOT_DIR}/synthesis/docker/normalize_spec.jq" > "${_dbs_work}/spec.json"
}

# ## docker_write_file_idempotent
# Writes a staged file ($1) to destination ($2) atomically only when contents differ, preserving 2x idempotency.
docker_write_file_idempotent() {
  _dwf_src="$1"
  _dwf_dst="$2"
  _dwf_parent=$(dirname -- "$_dwf_dst")
  [ -z "$_dwf_parent" ] || mkdir -p "$_dwf_parent"
  if [ -f "$_dwf_dst" ] && cmp -s "$_dwf_src" "$_dwf_dst"; then
    rm -f "$_dwf_src"
    return 0
  fi
  cp -f "$_dwf_src" "$_dwf_dst"
  rm -f "$_dwf_src"
}

# ## docker_emit_dockerignore
# Emits a deterministic .dockerignore file inside $1 so build contexts exclude transient caches and VCS dirs.
docker_emit_dockerignore() {
  _ded_dir="$1"
  _ded_tmp="${_ded_dir}/.dockerignore.tmp.$$"
  mkdir -p "$_ded_dir"
  cat << 'EOF_DI' > "$_ded_tmp"
.git
.vagrant
node_modules
tests_tmp
build
dist
*.log
EOF_DI
  docker_write_file_idempotent "$_ded_tmp" "${_ded_dir}/.dockerignore"
}

# ## docker_emit_env_example
# Emits an idempotent <app_id>.env.example companion seed file inside $1 from spec.json ($2).
docker_emit_env_example() {
  _dee_dir="$1"
  _dee_spec="$2"
  _dee_app=$(jq -r '.app_id // "libscript-app"' "$_dee_spec")
  _dee_tmp="${_dee_dir}/${_dee_app}.env.example.tmp.$$"
  mkdir -p "$_dee_dir"
  {
    printf '# LibScript Container Environment Seed (%s)\n' "$_dee_app"
    printf 'APP_ID=%s\n' "$_dee_app"
    printf 'APP_VERSION=%s\n' "$(jq -r '.app_version // "1.0.0"' "$_dee_spec")"
    if jq -e '.components[] | select(.name == "postgres")' "$_dee_spec" >/dev/null 2>&1; then
      printf 'POSTGRES_DB=%s\nPOSTGRES_USER=postgres\nPOSTGRES_PASSWORD=change_me_postgres\n' "$_dee_app"
    fi
    if jq -e '.components[] | select(.name == "mysql")' "$_dee_spec" >/dev/null 2>&1; then
      printf 'MYSQL_DATABASE=%s\nMYSQL_USER=edxapp\nMYSQL_PASSWORD=change_me_mysql\nMYSQL_ROOT_PASSWORD=change_me_root\n' "$_dee_app"
    fi
  } > "$_dee_tmp"
  docker_write_file_idempotent "$_dee_tmp" "${_dee_dir}/${_dee_app}.env.example"
}

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${__dc_caller_dir:-}" ] && SCRIPT_DIR="${__dc_caller_dir}"
[ -n "${__dc_caller_this:-}" ] && THIS_FILE="${__dc_caller_this}"
unset SCRIPT_NAME __dc_caller_this __dc_caller_dir || true
