#!/bin/sh
# ## Overview
# Format driver for `libscript.sh package-as p5p` (alias `ips`), synthesizing OmniOS/illumos IPS `.p5p`
# package archives and `.p5m` manifests with `--variant=distro` / `--variant=distro-backing` native `ooce/*` dependencies.
#
# ## Usage
# ./libscript.sh package-as p5p [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]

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

# ## show_p5p_format_help
# Prints CLI usage options for the OmniOS IPS .p5p format driver.
show_p5p_format_help() {
  printf '%s\n' 'Usage: libscript.sh package-as p5p [STACK_OR_JSON] [OPTIONS] [COMPONENT VERSION ...]'
  printf '%s\n' 'Options: --variant <libscript|distro|distro-backing|distro-runtimes> | --distro-components <csv> | --libscript-components <csv> | --out <file.p5p> | --out-dir <dir> | --emit-script'
}

# ## _p5p_write_if_changed
# Atomically writes temporary file ($1) to destination ($2) only when bytes differ for 2x idempotency.
_p5p_write_if_changed() {
  _pwc_src="$1"
  _pwc_dst="$2"
  _pwc_dir=$(dirname -- "$_pwc_dst")
  [ -z "$_pwc_dir" ] || mkdir -p "$_pwc_dir"
  if [ -f "$_pwc_dst" ] && cmp -s "$_pwc_src" "$_pwc_dst" 2>/dev/null; then
    rm -f "$_pwc_src"
    return 0
  fi
  mv -f "$_pwc_src" "$_pwc_dst"
}

# ## _p5p_normalize_ips_version
# Normalizes arbitrary semver/string versions into IPS-valid dotted numeric versions (e.g. 1.0.0).
_p5p_normalize_ips_version() {
  _pnv_in=$(printf '%s' "${1:-1.0.0}" | sed 's/^v//; s/[^0-9.].*$//; s/\.\.*/./g; s/^\.//; s/\.$//')
  if [ -z "$_pnv_in" ]; then
    _pnv_in='1.0.0'
  fi
  printf '%s\n' "$_pnv_in"
}

# ## _p5p_emit_script
# Emits a standalone POSIX shell IPS pkgsend/pkgrepo/pkgrecv script to stdout when --emit-script is set.
# shellcheck disable=SC2016
_p5p_emit_script() {
  _pes_meta="$1"
  _pes_out="$2"
  printf '%s\n' '#!/bin/sh'
  printf '%s\n' 'set -eu'
  printf 'FINAL_P5P="%s"\n' "$_pes_out"
  printf '%s\n' 'TMP_REPO=$(mktemp -d "${TMPDIR:-/tmp}/ls_ips_repo.XXXXXX")'
  printf '%s\n' 'pkgrepo create "$TMP_REPO"'
  printf '%s\n' 'pkgrepo set -s "$TMP_REPO" publisher/prefix=libscript'
  printf 'pkgsend -s "file://${TMP_REPO}" publish "%s"\n' "$_pes_meta"
  printf '%s\n' 'rm -f "$FINAL_P5P"'
  printf '%s\n' 'pkgrecv -s "file://${TMP_REPO}" -a -d "$FINAL_P5P" "*"'
  printf '%s\n' 'rm -rf "$TMP_REPO"'
}

case "${1:-}" in
  --help|-h|'/?'|'-?')
    show_p5p_format_help
    if (return 0 2>/dev/null); then return 0; else exit 0; fi
    ;;
esac

export pkg_type='p5p'
_p5p_src_this="${THIS_FILE:-}"
_p5p_src_dir="${SCRIPT_DIR:-}"
for _p5p_mod in 'synthesis/formats/_common_installer_args.sh' 'engine/common/variant_resolver.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_p5p_mod}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME _p5p_mod || true
[ -n "${_p5p_src_this:-}" ] && THIS_FILE="$_p5p_src_this"
[ -n "${_p5p_src_dir:-}" ] && SCRIPT_DIR="$_p5p_src_dir"

STACK_JSON=''
if [ -n "${INSTALLER_PROFILE:-}" ] && [ -f "$INSTALLER_PROFILE" ]; then
  STACK_JSON="$INSTALLER_PROFILE"
elif [ $# -ge 1 ]; then
  case "$1" in
    *.json)
      if [ -f "$1" ]; then
        STACK_JSON="$1"
        shift
      fi
      ;;
    *)
      if [ -d "$1" ] && [ -f "${1%/}/packaging.json" ]; then
        STACK_JSON="${1%/}/packaging.json"
        shift
      elif [ -d "$1" ] && [ -f "${1%/}/libscript.json" ]; then
        STACK_JSON="${1%/}/libscript.json"
        shift
      fi
      ;;
  esac
fi

DEPS_PAIRS=''
if [ -n "$STACK_JSON" ] && _vr_ensure_jq; then
  export LIBSCRIPT_MANIFEST_JSON="$STACK_JSON"
  _sj_name=$(_vr_jq_lf -r '.app_id // .name // ""' "$STACK_JSON" 2>/dev/null || true)
  _sj_ver=$(_vr_jq_lf -r '.version // ""' "$STACK_JSON" 2>/dev/null || true)
  [ -n "$_sj_name" ] && [ "$APP_NAME" = 'LibScript Deployment' ] && APP_NAME="$_sj_name"
  [ -n "$_sj_ver" ] && [ "$APP_VERSION" = '1.0.0.0' ] && APP_VERSION="$_sj_ver"
  DEPS_PAIRS=$(_vr_jq_lf -r '
    if (.chained_packages | type) == "array" then
      .chained_packages[] | "\(.component // .id):\(.version // "latest")"
    elif (.deps | type) == "object" then
      .deps | to_entries[] | "\(.key):\(if (.value | type) == "object" then (.value.version // "latest") else (.value | tostring) end)"
    elif (.dependencies | type) == "object" then
      .dependencies | to_entries[] | "\(.key):\(if (.value | type) == "object" then (.value.version // "latest") else (.value | tostring) end)"
    else empty end
  ' "$STACK_JSON" 2>/dev/null | tr '\n' ' ')
fi

if [ $# -gt 0 ]; then
  while [ $# -gt 0 ]; do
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
  done
elif [ -z "$DEPS_PAIRS" ] && [ -f 'libscript.json' ] && _vr_ensure_jq; then
  export LIBSCRIPT_MANIFEST_JSON='libscript.json'
  DEPS_PAIRS=$("${LIBSCRIPT_ROOT_DIR}/engine/solver/resolve_stack.sh" 'libscript.json' 2>/dev/null | jq -r '.selected[] | "\(.name):\(.version // "latest")"' 2>/dev/null | tr '\n' ' ')
fi
[ -z "$DEPS_PAIRS" ] && DEPS_PAIRS='sqlite:latest '

APP_SLUG=$(printf '%s' "$APP_NAME" | tr '[:upper:]_' '[:lower:]-' | sed 's/[^a-z0-9.-]/-/g; s/-\{2,\}/-/g; s/^-//; s/-$//')
[ -z "$APP_SLUG" ] && APP_SLUG='libscript-deployment'
IPS_VER=$(_p5p_normalize_ips_version "$APP_VERSION")

if [ -n "${OUT_DIR:-}" ] && [ "$(basename -- "${OUT_FILE:-}")" = 'LibScriptInstaller' ]; then
  FINAL_P5P="${OUT_DIR}/${APP_SLUG}_${IPS_VER}.p5p"
  TARGET_OUT_DIR="$OUT_DIR"
else
  FINAL_P5P="$OUT_FILE"
  case "$FINAL_P5P" in *.p5p) ;; *) FINAL_P5P="${FINAL_P5P}.p5p" ;; esac
  TARGET_OUT_DIR="${OUT_DIR:-$(dirname -- "$FINAL_P5P")}"
fi
mkdir -p "$TARGET_OUT_DIR"

WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_p5p_build.XXXXXX")
mkdir -p "${WORK_DIR}/manifests" "${WORK_DIR}/payload/opt/libscript" "${WORK_DIR}/archive/publisher/libscript/pkg"

_saved_t_os="${LIBSCRIPT_TARGET_OS:-}"
_saved_t_distro="${LIBSCRIPT_TARGET_DISTRO:-}"
export LIBSCRIPT_TARGET_OS='omnios'
export LIBSCRIPT_TARGET_DISTRO='omnios'
_p5p_pm="${LIBSCRIPT_PKG_MGR:-pkg-ips}"
case "$_p5p_pm" in pkg|ips|pkg-ips) _p5p_pm='pkg-ips' ;; esac

META_DEPENDS_LINES=''
DISTRO_PKGS_JSON='[]'
LIBSCRIPT_COMPS_JSON='[]'
BUILT_COMP_P5MS=''

for _pair in $DEPS_PAIRS; do
  _raw_comp="${_pair%%:*}"
  _req_ver="${_pair#*:}"
  [ -z "$_raw_comp" ] && continue
  _comp=$(libscript_canonical_component "$_raw_comp")
  _resolved_var=$(libscript_resolve_variant "$_comp" "$_req_ver" 'package')
  if [ "$_resolved_var" = 'distro' ]; then
    _pkg_spec=$(libscript_resolve_distro_pkg_spec "$_comp" "$_req_ver" 'omnios' "$_p5p_pm" 2>/dev/null || true)
    if [ -z "$_pkg_spec" ]; then
      _pkg_spec="ooce/${_comp}"
    fi
    for _fmri in $_pkg_spec; do
      _clean_fmri="${_fmri#pkg:/}"
      _clean_fmri="${_clean_fmri#pkg://*/}"
      case "$META_DEPENDS_LINES" in
        *"fmri=pkg:/${_clean_fmri}"*) ;;
        *)
          META_DEPENDS_LINES="${META_DEPENDS_LINES}depend type=require fmri=pkg:/${_clean_fmri}
"
          if _vr_ensure_jq; then
            # shellcheck disable=SC2016
            DISTRO_PKGS_JSON=$(printf '%s\n' "$DISTRO_PKGS_JSON" | _vr_jq_lf --arg c "$_comp" --arg p "pkg:/${_clean_fmri}" '. + [{component: $c, fmri: $p}]')
          fi
          ;;
      esac
    done
  else
    _comp_slug=$(printf '%s' "$_comp" | tr '[:upper:]_' '[:lower:]-' | sed 's/[^a-z0-9.-]/-/g')
    _comp_pkg="${APP_SLUG}-${_comp_slug}"
    _comp_ver=$(_p5p_normalize_ips_version "$_req_ver")
    [ "$_req_ver" = 'latest' ] && _comp_ver="$IPS_VER"
    _comp_p5m="${WORK_DIR}/manifests/${_comp_pkg}.p5m"
    mkdir -p "${WORK_DIR}/payload/opt/libscript/${_comp_slug}"
    cat << EOF_COMP_P5M > "$_comp_p5m"
set name=pkg.fmri value=pkg://libscript/${_comp_pkg}@${_comp_ver}
set name=pkg.summary value="${APP_NAME} - ${_comp} (LibScript variant)"
set name=pkg.description value="Isolated LibScript component package for ${_comp} (${_req_ver})"
set name=info.classification value="org.opensolaris.category.2008:Development/Distribution Tools"
set name=variant.arch value=i386 value=sparc
dir mode=0755 owner=root group=sys path=opt
dir mode=0755 owner=root group=bin path=opt/libscript
dir mode=0755 owner=root group=bin path=opt/libscript/${_comp_slug}
EOF_COMP_P5M
    cp -f "$_comp_p5m" "${TARGET_OUT_DIR}/${_comp_pkg}.p5m.tmp"
    _p5p_write_if_changed "${TARGET_OUT_DIR}/${_comp_pkg}.p5m.tmp" "${TARGET_OUT_DIR}/${_comp_pkg}.p5m"
    _enc_ver=$(printf '%s' "${_comp_ver},5.11-0" | sed 's/,/%2C/g')
    mkdir -p "${WORK_DIR}/archive/publisher/libscript/pkg/${_comp_pkg}"
    cp -f "$_comp_p5m" "${WORK_DIR}/archive/publisher/libscript/pkg/${_comp_pkg}/${_enc_ver}"
    BUILT_COMP_P5MS="${BUILT_COMP_P5MS} ${_comp_p5m}"
    META_DEPENDS_LINES="${META_DEPENDS_LINES}depend type=require fmri=pkg://libscript/${_comp_pkg}@${_comp_ver}
"
    if _vr_ensure_jq; then
      # shellcheck disable=SC2016
      LIBSCRIPT_COMPS_JSON=$(printf '%s\n' "$LIBSCRIPT_COMPS_JSON" | _vr_jq_lf --arg c "$_comp" --arg p "${_comp_pkg}" '. + [{component: $c, package: $p}]')
    fi
  fi
done

if [ -n "$_saved_t_os" ]; then LIBSCRIPT_TARGET_OS="$_saved_t_os"; else unset LIBSCRIPT_TARGET_OS || true; fi
if [ -n "$_saved_t_distro" ]; then LIBSCRIPT_TARGET_DISTRO="$_saved_t_distro"; else unset LIBSCRIPT_TARGET_DISTRO || true; fi

META_P5M_TMP="${WORK_DIR}/manifests/${APP_SLUG}-meta.p5m"
{
  printf 'set name=pkg.fmri value=pkg://libscript/%s-meta@%s\n' "$APP_SLUG" "$IPS_VER"
  printf 'set name=pkg.summary value="%s deployment metapackage"\n' "$APP_NAME"
  printf 'set name=pkg.description value="%s OmniOS IPS metapackage"\n' "$APP_NAME"
  printf 'set name=info.classification value="org.opensolaris.category.2008:System/Administration and Configuration"\n'
  printf 'set name=variant.arch value=i386 value=sparc\n'
  if [ -n "${LIBSCRIPT_OMNIOS_EXTRA_PUBLISHER:-}" ] && [ "${LIBSCRIPT_OMNIOS_EXTRA_PUBLISHER}" = '0' ]; then
    printf 'set name=org.libscript.extra_publisher value="disabled"\n'
  else
    printf 'set name=org.libscript.extra_publisher value="extra.omnios"\n'
  fi
  if [ -n "$META_DEPENDS_LINES" ]; then
    printf '%s' "$META_DEPENDS_LINES"
  fi
} > "$META_P5M_TMP"

if [ "${EMIT_SCRIPT:-0}" = '1' ]; then
  cp -f "$META_P5M_TMP" "${TARGET_OUT_DIR}/${APP_SLUG}-meta.p5m.tmp"
  _p5p_write_if_changed "${TARGET_OUT_DIR}/${APP_SLUG}-meta.p5m.tmp" "${TARGET_OUT_DIR}/${APP_SLUG}-meta.p5m"
  _p5p_emit_script "${TARGET_OUT_DIR}/${APP_SLUG}-meta.p5m" "$FINAL_P5P"
  rm -rf "$WORK_DIR"
  if (return 0 2>/dev/null); then return 0; else exit 0; fi
fi

cp -f "$META_P5M_TMP" "${TARGET_OUT_DIR}/${APP_SLUG}-meta.p5m.tmp"
_p5p_write_if_changed "${TARGET_OUT_DIR}/${APP_SLUG}-meta.p5m.tmp" "${TARGET_OUT_DIR}/${APP_SLUG}-meta.p5m"

if _vr_ensure_jq; then
  jq -n \
    --arg format 'p5p' \
    --arg platform 'omnios' \
    --arg pkg_mgr "$_p5p_pm" \
    --arg app_slug "$APP_SLUG" \
    --arg version "$IPS_VER" \
    --argjson distro_packages "$DISTRO_PKGS_JSON" \
    --argjson libscript_components "$LIBSCRIPT_COMPS_JSON" \
    '{
      format: $format,
      platform: $platform,
      pkg_mgr: $pkg_mgr,
      app_id: $app_slug,
      version: $version,
      distro_packages: $distro_packages,
      libscript_components: $libscript_components
    }' > "${WORK_DIR}/distro_variant_manifest.json"
  _p5p_write_if_changed "${WORK_DIR}/distro_variant_manifest.json" "${TARGET_OUT_DIR}/distro_variant_manifest.json"
fi

if [ "${UNAME:-}" = 'SunOS' ] && command -v pkgrepo >/dev/null 2>&1 && command -v pkgsend >/dev/null 2>&1 && command -v pkgrecv >/dev/null 2>&1; then
  TMP_REPO="${WORK_DIR}/ips_repo"
  pkgrepo create "$TMP_REPO"
  pkgrepo set -s "$TMP_REPO" publisher/prefix=libscript
  for _cp5m in $BUILT_COMP_P5MS; do
    pkgsend -s "file://${TMP_REPO}" publish -d "${WORK_DIR}/payload" "$_cp5m" >/dev/null
  done
  pkgsend -s "file://${TMP_REPO}" publish -d "${WORK_DIR}/payload" "${TARGET_OUT_DIR}/${APP_SLUG}-meta.p5m" >/dev/null
  pkgrecv -s "file://${TMP_REPO}" -a -d "${WORK_DIR}/out.p5p" '*' >/dev/null
  _p5p_write_if_changed "${WORK_DIR}/out.p5p" "$FINAL_P5P"
else
  _enc_meta_ver=$(printf '%s' "${IPS_VER},5.11-0" | sed 's/,/%2C/g')
  mkdir -p "${WORK_DIR}/archive/publisher/libscript/pkg/${APP_SLUG}-meta"
  cp -f "${TARGET_OUT_DIR}/${APP_SLUG}-meta.p5m" "${WORK_DIR}/archive/publisher/libscript/pkg/${APP_SLUG}-meta/${_enc_meta_ver}"
  cat << 'EOF_PKG5_IMAGE' > "${WORK_DIR}/archive/pkg5.image"
[info]
version = 1
EOF_PKG5_IMAGE
  find "${WORK_DIR}/archive" -exec touch -t 202001010000 {} + 2>/dev/null || true
  (
    cd "${WORK_DIR}/archive"
    COPYFILE_DISABLE=1 tar -cf "${WORK_DIR}/out.p5p" pkg5.image publisher
  )
  _p5p_write_if_changed "${WORK_DIR}/out.p5p" "$FINAL_P5P"
fi

rm -rf "$WORK_DIR"
printf '[OK]       IPS .p5p archive ready: %s\n' "$FINAL_P5P"
if (return 0 2>/dev/null); then return 0; else exit 0; fi
