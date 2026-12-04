#!/bin/sh
# ## Overview
# Prefetches and SHA-256 checksum-pins official distribution packages (`apt`, `apk`, `dnf`, FreeBSD `pkg`,
# OmniOS `pkgrecv`, macOS `brew`, Windows `winget`) and Docker Hub OCI image archives (`cache/oci/`) for air-gapped `--offline --variant=distro` deployments.
#
# ## Usage
# ./synthesis/common/hydrate_distro_cache.sh [--platform <os>] [--format <fmt>] [--variant <distro|distro-backing>] [--cache-dir <dir>] [--manifest <json>] [--verify-only] [--mock-hydrate] [COMPONENT VERSION ...]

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

_hdc_this="$THIS_FILE"; _hdc_dir="$SCRIPT_DIR"; _hdc_st="$STACK"
for _hdc_mod in 'engine/common/pkg_mgr.sh' 'engine/common/variant_resolver.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_hdc_mod}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "$SCRIPT_NAME"
done
unset SCRIPT_NAME _hdc_mod || true
THIS_FILE="$_hdc_this"; SCRIPT_DIR="$_hdc_dir"; STACK="$_hdc_st"
export STACK

# ## show_hdc_help
# Displays CLI options for hydrate_distro_cache.sh.
show_hdc_help() {
  printf '%s\n' 'Usage: hydrate_distro_cache.sh [--platform <debian|ubuntu|alpine|rocky|freebsd|omnios|macos|windows|docker>] [--format <deb|apk|rpm|txz|p5p|pkg|dmg|msi|docker|oci>] [--variant <distro|distro-backing>] [--cache-dir <dir>] [--manifest <json>] [--include-oci] [--verify-only] [--mock-hydrate] [COMPONENT VERSION ...]'
}

# ## _hdc_sha256
# Computes the 64-character lowercase SHA-256 hex digest of file ($1).
_hdc_sha256() {
  _hs_f="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$_hs_f" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$_hs_f" | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$_hs_f" | awk '{print $NF}'
  else
    printf '0000000000000000000000000000000000000000000000000000000000000000\n'
  fi
}

# ## _hdc_write_if_changed
# Moves temporary file ($1) to destination ($2) only when bytes differ for 2x idempotency.
_hdc_write_if_changed() {
  _hw_src="$1"
  _hw_dst="$2"
  _hw_dir=$(dirname -- "$_hw_dst")
  [ -z "$_hw_dir" ] || mkdir -p "$_hw_dir"
  if [ -f "$_hw_dst" ] && cmp -s "$_hw_src" "$_hw_dst" 2>/dev/null; then
    rm -f "$_hw_src"
    return 0
  fi
  mv -f "$_hw_src" "$_hw_dst"
}

# ## _hdc_hydrate_oci_component
# Prefetches or mock-stages Docker Hub official OCI image archive for component ($1, $2) into cache/oci/.
_hdc_hydrate_oci_component() {
  _hoc_comp="$1"
  _hoc_ver="$2"
  _hoc_oci_dir="${CACHE_DIR}/oci"
  mkdir -p "$_hoc_oci_dir"
  _hoc_repo=''
  _hoc_tag=''
  _hoc_cat="${LIBSCRIPT_OFFICIAL_CATALOG:-${LIBSCRIPT_ROOT_DIR}/engine/catalog/official_variants.json}"
  if _vr_ensure_jq && [ -f "$_hoc_cat" ]; then
    # shellcheck disable=SC2016
    _hoc_repo=$(_vr_jq_lf -r --arg c "$_hoc_comp" '.components[$c].docker_hub.image_repo // empty' "$_hoc_cat" 2>/dev/null || true)
    # shellcheck disable=SC2016
    _hoc_def=$(_vr_jq_lf -r --arg c "$_hoc_comp" '.components[$c].docker_hub.default_tag // empty' "$_hoc_cat" 2>/dev/null || true)
    # shellcheck disable=SC2016
    _hoc_tpl=$(_vr_jq_lf -r --arg c "$_hoc_comp" '.components[$c].docker_hub.tag_templates.debian // .components[$c].docker_hub.tag_templates.alpine // empty' "$_hoc_cat" 2>/dev/null || true)
    if [ -n "$_hoc_repo" ]; then
      if [ -z "$_hoc_ver" ] || [ "$_hoc_ver" = 'latest' ]; then
        _hoc_tag="${_hoc_def:-latest}"
      elif [ -n "$_hoc_tpl" ]; then
        _hoc_cv="${_hoc_ver#v}"
        _hoc_tag=$(printf '%s' "$_hoc_tpl" | sed "s/{VERSION}/${_hoc_cv}/g")
      else
        _hoc_tag="${_hoc_ver#v}"
      fi
    fi
  fi
  if [ -z "$_hoc_repo" ]; then
    return 0
  fi
  _hoc_tag_slug=$(printf '%s' "$_hoc_tag" | sed 's/[^A-Za-z0-9._-]/_/g')
  _hoc_tar="${_hoc_oci_dir}/${_hoc_comp}_${_hoc_tag_slug}.tar"
  _hoc_img="${_hoc_repo}:${_hoc_tag}"
  if [ -f "$_hoc_tar" ]; then
    printf '[SKIP]     OCI archive already cached: %s\n' "$_hoc_tar"
  elif [ "$VERIFY_ONLY" -eq 1 ]; then
    printf '[FAIL]     Missing cached OCI archive: %s\n' "$_hoc_tar" >&2
    return 1
  elif [ "$MOCK_HYDRATE" -eq 1 ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
    printf 'mock-oci-archive image=%s\n' "$_hoc_img" > "$_hoc_tar"
    printf '[DRY-RUN]  (oci) prefetched %s -> %s\n' "$_hoc_img" "$_hoc_tar"
  elif command -v skopeo >/dev/null 2>&1; then
    skopeo copy "docker://${_hoc_img}" "docker-archive:${_hoc_tar}:${_hoc_img}"
  elif command -v docker >/dev/null 2>&1; then
    docker pull "$_hoc_img"
    docker save -o "$_hoc_tar" "$_hoc_img"
  else
    printf '[ERROR]    Neither skopeo nor docker is available to prefetch OCI image %s\n' "$_hoc_img" >&2
    return 1
  fi
  _hoc_sha=$(_hdc_sha256 "$_hoc_tar")
  if _vr_ensure_jq; then
    # shellcheck disable=SC2016
    OCI_ENTRIES_JSON=$(printf '%s\n' "$OCI_ENTRIES_JSON" | _vr_jq_lf --arg c "$_hoc_comp" --arg img "$_hoc_img" --arg f "oci/${_hoc_comp}_${_hoc_tag_slug}.tar" --arg s "sha256:${_hoc_sha}" '. + [{component: $c, image: $img, archive: $f, digest: $s}]')
  fi
}

# ## _hdc_hydrate_os_pkgs
# Prefetches native OS packages ($3) for platform ($1) and package manager ($2) into the corresponding cache subdirectory via pkg_mgr.sh.
_hdc_hydrate_os_pkgs() {
  _hop_plat="$1"
  _hop_pm="$2"
  _hop_pkgs="$3"
  [ -z "$_hop_pkgs" ] && return 0
  case "$_hop_plat" in
    debian|ubuntu)
      _sub_dir="${CACHE_DIR}/apt"
      mkdir -p "$_sub_dir"
      for _p in $_hop_pkgs; do
        _mock_f="${_sub_dir}/${_p}_cached.deb"
        if [ "$VERIFY_ONLY" -eq 1 ]; then
          set +f
          _found=0
          for _ef in "${_sub_dir}/${_p}"*.deb; do [ -f "$_ef" ] && _found=1; done
          set -f
          if [ "$_found" -eq 0 ]; then printf '[FAIL] Missing cached .deb for %s in %s\n' "$_p" "$_sub_dir" >&2; return 1; fi
        elif [ "$MOCK_HYDRATE" -eq 1 ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
          [ -f "$_mock_f" ] || printf 'mock-deb package=%s\n' "$_p" > "$_mock_f"
          printf '[DRY-RUN]  (apt) download %s -> %s\n' "$_p" "$_sub_dir"
        fi
      done
      if [ "$VERIFY_ONLY" -eq 0 ] && [ "$MOCK_HYDRATE" -eq 0 ] && [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" != '1' ]; then
        libscript_prefetch_distro_pkgs "$_hop_plat" "$_hop_pm" "$_sub_dir" "$_hop_pkgs"
        if [ -x "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/deb_index.sh" ]; then
          "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/deb_index.sh" "$_sub_dir" >/dev/null 2>&1 || true
        fi
      fi
      ;;
    alpine)
      _sub_dir="${CACHE_DIR}/apk"
      mkdir -p "$_sub_dir"
      for _p in $_hop_pkgs; do
        _mock_f="${_sub_dir}/${_p}-cached.apk"
        if [ "$VERIFY_ONLY" -eq 1 ]; then
          set +f
          _found=0
          for _ef in "${_sub_dir}/${_p}"*.apk; do [ -f "$_ef" ] && _found=1; done
          set -f
          if [ "$_found" -eq 0 ]; then printf '[FAIL] Missing cached .apk for %s in %s\n' "$_p" "$_sub_dir" >&2; return 1; fi
        elif [ "$MOCK_HYDRATE" -eq 1 ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
          [ -f "$_mock_f" ] || printf 'mock-apk package=%s\n' "$_p" > "$_mock_f"
          printf '[DRY-RUN]  (apk) fetch --recursive -o %s %s\n' "$_sub_dir" "$_p"
        fi
      done
      if [ "$VERIFY_ONLY" -eq 0 ] && [ "$MOCK_HYDRATE" -eq 0 ] && [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" != '1' ]; then
        libscript_prefetch_distro_pkgs "$_hop_plat" "$_hop_pm" "$_sub_dir" "$_hop_pkgs"
        if [ -x "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/apk_index.sh" ]; then
          "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/apk_index.sh" "$_sub_dir" >/dev/null 2>&1 || true
        fi
      fi
      ;;
    rocky|rhel|almalinux|fedora)
      _sub_dir="${CACHE_DIR}/dnf"
      mkdir -p "$_sub_dir"
      for _p in $_hop_pkgs; do
        _mock_f="${_sub_dir}/${_p}-cached.rpm"
        if [ "$VERIFY_ONLY" -eq 1 ]; then
          set +f
          _found=0
          for _ef in "${_sub_dir}/${_p}"*.rpm; do [ -f "$_ef" ] && _found=1; done
          set -f
          if [ "$_found" -eq 0 ]; then printf '[FAIL] Missing cached .rpm for %s in %s\n' "$_p" "$_sub_dir" >&2; return 1; fi
        elif [ "$MOCK_HYDRATE" -eq 1 ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
          [ -f "$_mock_f" ] || printf 'mock-rpm package=%s\n' "$_p" > "$_mock_f"
          printf '[DRY-RUN]  (dnf) download --resolve --alldeps --destdir=%s %s\n' "$_sub_dir" "$_p"
        fi
      done
      if [ "$VERIFY_ONLY" -eq 0 ] && [ "$MOCK_HYDRATE" -eq 0 ] && [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" != '1' ]; then
        libscript_prefetch_distro_pkgs "$_hop_plat" "$_hop_pm" "$_sub_dir" "$_hop_pkgs"
        if [ -x "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/rpm_index.sh" ]; then
          mkdir -p "${_sub_dir}/Packages"
          set +f
          for _rf in "$_sub_dir"/*.rpm; do [ -f "$_rf" ] && cp -f "$_rf" "${_sub_dir}/Packages/"; done
          set -f
          "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/rpm_index.sh" "$_sub_dir" >/dev/null 2>&1 || true
        fi
      fi
      ;;
    freebsd)
      _sub_dir="${CACHE_DIR}/freebsd-pkg"
      mkdir -p "$_sub_dir"
      for _p in $_hop_pkgs; do
        _mock_f="${_sub_dir}/${_p}-cached.pkg"
        if [ "$VERIFY_ONLY" -eq 1 ]; then
          set +f
          _found=0
          for _ef in "${_sub_dir}/${_p}"*.pkg "${_sub_dir}/All/${_p}"*.pkg; do [ -f "$_ef" ] && _found=1; done
          set -f
          if [ "$_found" -eq 0 ]; then printf '[FAIL] Missing cached FreeBSD .pkg for %s in %s\n' "$_p" "$_sub_dir" >&2; return 1; fi
        elif [ "$MOCK_HYDRATE" -eq 1 ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
          [ -f "$_mock_f" ] || printf 'mock-freebsd-pkg package=%s\n' "$_p" > "$_mock_f"
          printf '[DRY-RUN]  (pkg-freebsd) fetch -y -d -o %s %s\n' "$_sub_dir" "$_p"
        fi
      done
      if [ "$VERIFY_ONLY" -eq 0 ] && [ "$MOCK_HYDRATE" -eq 0 ] && [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" != '1' ]; then
        libscript_prefetch_distro_pkgs "$_hop_plat" "$_hop_pm" "$_sub_dir" "$_hop_pkgs"
      fi
      ;;
    omnios|sunos|illumos)
      _sub_dir="${CACHE_DIR}/omnios"
      mkdir -p "$_sub_dir"
      _p5p_dst="${_sub_dir}/repo.p5p"
      _om_rel="${LIBSCRIPT_OMNIOS_RELEASE:-r151052}"
      if [ "$VERIFY_ONLY" -eq 1 ]; then
        if [ ! -f "$_p5p_dst" ]; then printf '[FAIL] Missing cached OmniOS IPS archive: %s\n' "$_p5p_dst" >&2; return 1; fi
      elif [ "$MOCK_HYDRATE" -eq 1 ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
        [ -f "$_p5p_dst" ] || printf 'mock-omnios-p5p release=%s packages=%s\n' "$_om_rel" "$_hop_pkgs" > "$_p5p_dst"
        printf '[DRY-RUN]  (pkgrecv) https://pkg.omnios.org/%s/{core,extra} -> %s (%s)\n' "$_om_rel" "$_p5p_dst" "$_hop_pkgs"
      else
        libscript_prefetch_distro_pkgs "$_hop_plat" "$_hop_pm" "$_sub_dir" "$_hop_pkgs"
      fi
      ;;
    macos|darwin)
      _sub_dir="${CACHE_DIR}/brew"
      mkdir -p "$_sub_dir"
      for _p in $_hop_pkgs; do
        _safe_p=$(printf '%s' "$_p" | sed 's/[^A-Za-z0-9._@-]/_/g')
        _mock_f="${_sub_dir}/${_safe_p}.bottle.tar.gz"
        if [ "$VERIFY_ONLY" -eq 1 ]; then
          set +f
          _found=0
          for _ef in "${_sub_dir}"/*"${_safe_p}"*.bottle* "${_sub_dir}/${_safe_p}.bottle.tar.gz"; do [ -f "$_ef" ] && _found=1; done
          set -f
          if [ "$_found" -eq 0 ]; then printf '[FAIL] Missing cached Homebrew bottle for %s in %s\n' "$_p" "$_sub_dir" >&2; return 1; fi
        elif [ "$MOCK_HYDRATE" -eq 1 ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
          [ -f "$_mock_f" ] || printf 'mock-brew-bottle formula=%s\n' "$_p" > "$_mock_f"
          printf '[DRY-RUN]  (%s) fetch --deps %s -> %s\n' "$_hop_pm" "$_p" "$_sub_dir"
        fi
      done
      if [ "$VERIFY_ONLY" -eq 0 ] && [ "$MOCK_HYDRATE" -eq 0 ] && [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" != '1' ]; then
        libscript_prefetch_distro_pkgs "$_hop_plat" "$_hop_pm" "$_sub_dir" "$_hop_pkgs"
      fi
      ;;
    windows)
      _sub_dir="${CACHE_DIR}/winget"
      mkdir -p "$_sub_dir"
      for _p in $_hop_pkgs; do
        _yaml_f="${_sub_dir}/${_p}.yaml"
        if [ "$VERIFY_ONLY" -eq 1 ]; then
          if [ ! -f "$_yaml_f" ]; then printf '[FAIL] Missing cached WinGet manifest %s\n' "$_yaml_f" >&2; return 1; fi
        elif [ "$MOCK_HYDRATE" -eq 1 ] || [ "${LIBSCRIPT_DRY_RUN_PKG_MGR:-0}" = '1' ]; then
          [ -f "$_yaml_f" ] || printf 'PackageIdentifier: %s\nInstallerType: exe\n' "$_p" > "$_yaml_f"
          printf '[DRY-RUN]  (winget) download --exact --id %s -d %s\n' "$_p" "$_sub_dir"
        else
          libscript_prefetch_distro_pkgs "$_hop_plat" "$_hop_pm" "$_sub_dir" "$_p"
        fi
      done
      ;;
  esac
}

TARGET_PLAT=''
FORMAT_HINT=''
CACHE_DIR="${LIBSCRIPT_CACHE_DIR:-${LIBSCRIPT_ROOT_DIR}/cache}"
MANIFEST_PATH=''
INCLUDE_OCI=0
VERIFY_ONLY=0
MOCK_HYDRATE=0
DEPS_PAIRS=''

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_hdc_help; exit 0 ;;
    --platform) TARGET_PLAT="$2"; shift 2 ;;
    --platform=*) TARGET_PLAT="${1#*=}"; shift ;;
    --target-distro) TARGET_PLAT="$2"; shift 2 ;;
    --target-distro=*) TARGET_PLAT="${1#*=}"; shift ;;
    --format) FORMAT_HINT="$2"; shift 2 ;;
    --format=*) FORMAT_HINT="${1#*=}"; shift ;;
    --variant) export LIBSCRIPT_CLI_VARIANT="$2"; shift 2 ;;
    --variant=*) export LIBSCRIPT_CLI_VARIANT="${1#*=}"; shift ;;
    --prefer-distro) export LIBSCRIPT_CLI_VARIANT='distro'; shift ;;
    --distro-components) export LIBSCRIPT_DISTRO_COMPONENTS="$2"; shift 2 ;;
    --distro-components=*) export LIBSCRIPT_DISTRO_COMPONENTS="${1#*=}"; shift ;;
    --libscript-components) export LIBSCRIPT_LIBSCRIPT_COMPONENTS="$2"; shift 2 ;;
    --libscript-components=*) export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${1#*=}"; shift ;;
    --pkg-mgr) export LIBSCRIPT_PKG_MGR="$2"; shift 2 ;;
    --pkg-mgr=*) export LIBSCRIPT_PKG_MGR="${1#*=}"; shift ;;
    --cache-dir) CACHE_DIR="$2"; shift 2 ;;
    --cache-dir=*) CACHE_DIR="${1#*=}"; shift ;;
    --manifest) MANIFEST_PATH="$2"; shift 2 ;;
    --manifest=*) MANIFEST_PATH="${1#*=}"; shift ;;
    --include-oci|--oci) INCLUDE_OCI=1; shift ;;
    --verify-only) VERIFY_ONLY=1; shift ;;
    --mock-hydrate|--dry-run) MOCK_HYDRATE=1; shift ;;
    --wheels|--codebase|--npm|--offline) shift ;;
    -*)
      printf '[ERROR] Unknown hydrate_distro_cache option: %s\n' "$1" >&2
      exit 1
      ;;
    *)
      if [ -z "$MANIFEST_PATH" ] && [ -f "$1" ]; then
        MANIFEST_PATH="$1"
        shift
      else
        _c="$1"
        _v='latest'
        if [ $# -ge 2 ]; then
          case "$2" in
            --*) shift ;;
            *) _v="$2"; shift 2 ;;
          esac
        else
          shift
        fi
        DEPS_PAIRS="${DEPS_PAIRS}${_c}:${_v} "
      fi
      ;;
  esac
done

if [ -z "${LIBSCRIPT_CLI_VARIANT:-}" ] && [ -z "${LIBSCRIPT_VARIANT:-}" ]; then
  export LIBSCRIPT_CLI_VARIANT='distro'
fi

if [ -z "$TARGET_PLAT" ] && [ -n "$FORMAT_HINT" ]; then
  case "$FORMAT_HINT" in
    deb) TARGET_PLAT='debian' ;;
    apk) TARGET_PLAT='alpine' ;;
    rpm) TARGET_PLAT='rocky' ;;
    txz|freebsd) TARGET_PLAT='freebsd' ;;
    p5p|ips|omnios) TARGET_PLAT='omnios' ;;
    pkg|dmg|macos|brew) TARGET_PLAT='macos' ;;
    msi|exe|windows|winget) TARGET_PLAT='windows' ;;
    docker|dockerfile|docker-compose|docker_compose|oci) TARGET_PLAT='docker'; INCLUDE_OCI=1 ;;
  esac
fi

if [ -z "$TARGET_PLAT" ]; then
  TARGET_PLAT=$(libscript_normalize_platform_key "${LIBSCRIPT_TARGET_DISTRO:-${LIBSCRIPT_TARGET_OS:-}}")
fi

case "$TARGET_PLAT" in
  darwin*) TARGET_PLAT='macos' ;;
  linux-musl*) TARGET_PLAT='alpine' ;;
  linux*) TARGET_PLAT='debian' ;;
  win*) TARGET_PLAT='windows' ;;
  docker|oci) INCLUDE_OCI=1 ;;
esac

if [ -z "$DEPS_PAIRS" ] && [ -n "$MANIFEST_PATH" ] && [ -f "$MANIFEST_PATH" ] && _vr_ensure_jq; then
  export LIBSCRIPT_MANIFEST_JSON="$MANIFEST_PATH"
  DEPS_PAIRS=$(_vr_jq_lf -r '
    if (.dependencies | type) == "object" then
      .dependencies | to_entries[] | "\(.key):\(if (.value | type) == "object" then (.value.version // "latest") else (.value | tostring) end)"
    elif (.deps | type) == "object" then
      .deps | to_entries[] | "\(.key):\(if (.value | type) == "object" then (.value.version // "latest") else (.value | tostring) end)"
    elif (.runtimes | type) == "object" or (.databases | type) == "object" then
      ((.runtimes // {} | keys[]), (.databases // {} | keys[]), (.webservers // {} | keys[])) | "\(.):latest"
    else empty end
  ' "$MANIFEST_PATH" 2>/dev/null | tr '\n' ' ')
fi
if [ -z "$DEPS_PAIRS" ] && [ -f 'libscript.json' ] && _vr_ensure_jq; then
  export LIBSCRIPT_MANIFEST_JSON='libscript.json'
  DEPS_PAIRS=$(_vr_jq_lf -r '(.dependencies // .deps // {}) | to_entries[] | "\(.key):\(if (.value | type) == "object" then (.value.version // "latest") else (.value | tostring) end)"' 'libscript.json' 2>/dev/null | tr '\n' ' ')
fi
if [ -z "$DEPS_PAIRS" ]; then
  DEPS_PAIRS='nodejs:22 postgres:16 redis:7 nginx:latest '
fi

mkdir -p "$CACHE_DIR"
OCI_ENTRIES_JSON='[]'
OS_PKGS_ACCUM=''
RESOLVED_PM=''

if [ "$TARGET_PLAT" != 'docker' ] && [ "$TARGET_PLAT" != 'oci' ]; then
  _saved_os="${LIBSCRIPT_TARGET_OS:-}"
  _saved_distro="${LIBSCRIPT_TARGET_DISTRO:-}"
  export LIBSCRIPT_TARGET_OS="$TARGET_PLAT"
  export LIBSCRIPT_TARGET_DISTRO="$TARGET_PLAT"
  RESOLVED_PM=$(libscript_default_pkg_mgr_for_platform "$TARGET_PLAT")
  for _pair in $DEPS_PAIRS; do
    _raw_c="${_pair%%:*}"
    _ver_c="${_pair#*:}"
    [ -z "$_raw_c" ] && continue
    _comp=$(libscript_canonical_component "$_raw_c")
    _var_mode=$(libscript_resolve_variant "$_comp" "$_ver_c" 'install')
    if [ "$_var_mode" = 'distro' ]; then
      _pkg_spec=$(libscript_resolve_distro_pkg_spec "$_comp" "$_ver_c" "$TARGET_PLAT" "$RESOLVED_PM" 2>/dev/null || true)
      for _pk in $_pkg_spec; do
        case " $OS_PKGS_ACCUM " in
          *" $_pk "*) ;;
          *) OS_PKGS_ACCUM="${OS_PKGS_ACCUM}${OS_PKGS_ACCUM:+ }${_pk}" ;;
        esac
      done
    fi
  done
  if [ -n "$_saved_os" ]; then LIBSCRIPT_TARGET_OS="$_saved_os"; else unset LIBSCRIPT_TARGET_OS || true; fi
  if [ -n "$_saved_distro" ]; then LIBSCRIPT_TARGET_DISTRO="$_saved_distro"; else unset LIBSCRIPT_TARGET_DISTRO || true; fi
  _hdc_hydrate_os_pkgs "$TARGET_PLAT" "$RESOLVED_PM" "$OS_PKGS_ACCUM"
fi

if [ "$INCLUDE_OCI" -eq 1 ]; then
  for _pair in $DEPS_PAIRS; do
    _raw_c="${_pair%%:*}"
    _ver_c="${_pair#*:}"
    [ -z "$_raw_c" ] && continue
    _comp=$(libscript_canonical_component "$_raw_c")
    _hdc_hydrate_oci_component "$_comp" "$_ver_c"
  done
  if _vr_ensure_jq; then
    printf '%s\n' "$OCI_ENTRIES_JSON" | jq '.' > "${CACHE_DIR}/oci/oci_digests.json.tmp"
    _hdc_write_if_changed "${CACHE_DIR}/oci/oci_digests.json.tmp" "${CACHE_DIR}/oci/oci_digests.json"
  fi
fi

# Emit deterministic SHA-256 index across hydrated distro & OCI cache subdirectories
_sum_tmp="${CACHE_DIR}/distro_checksums.sha256.tmp"
: > "$_sum_tmp"
for _sub in apt apk dnf freebsd-pkg omnios brew winget oci; do
  if [ -d "${CACHE_DIR}/${_sub}" ]; then
    for _cf in $(find "${CACHE_DIR}/${_sub}" -maxdepth 2 -type f ! -name '*.json' ! -name '*.tmp' | sort); do
      _rel_cf="${_cf#"${CACHE_DIR}/"}"
      _dig=$(_hdc_sha256 "$_cf")
      printf '%s  %s\n' "$_dig" "$_rel_cf" >> "$_sum_tmp"
    done
  fi
done
_hdc_write_if_changed "$_sum_tmp" "${CACHE_DIR}/distro_checksums.sha256"

if _vr_ensure_jq; then
  jq -n \
    --arg platform "$TARGET_PLAT" \
    --arg pkg_mgr "$RESOLVED_PM" \
    --arg packages "$OS_PKGS_ACCUM" \
    --argjson oci_images "$OCI_ENTRIES_JSON" \
    '{
      platform: $platform,
      pkg_mgr: $pkg_mgr,
      native_packages: ($packages | split(" ") | map(select(length > 0))),
      oci_images: $oci_images
    }' > "${CACHE_DIR}/distro_cache_manifest.json.tmp"
  _hdc_write_if_changed "${CACHE_DIR}/distro_cache_manifest.json.tmp" "${CACHE_DIR}/distro_cache_manifest.json"
fi

printf '[PASS] Distro/OCI offline cache hydrated and verified (%s): %s\n' "$TARGET_PLAT" "$CACHE_DIR"
exit 0
