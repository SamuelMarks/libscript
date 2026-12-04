#!/bin/sh
# ## Overview
# Synthesizes declarative WinGet Configuration DSC manifests (`<app>.configuration.dsc.yaml` and `<app>.winget`)
# plus `distro_variant_manifest.json` for `--variant=distro` / `--variant=distro-backing` Windows installers.
#
# ## Usage
# ./synthesis/msi/emit_winget_dsc.sh --out <stem_or_file> [--app-name <name>] [--app-version <ver>] [--manifest <packaging.json>] [COMPONENT VERSION ...]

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

_ewd_this="$THIS_FILE"; _ewd_dir="$SCRIPT_DIR"; _ewd_st="$STACK"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/variant_resolver.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "$SCRIPT_NAME"
unset SCRIPT_NAME || true
THIS_FILE="$_ewd_this"; SCRIPT_DIR="$_ewd_dir"; STACK="$_ewd_st"
export STACK

# ## show_ewd_help
# Prints CLI usage for emit_winget_dsc.sh.
show_ewd_help() {
  printf '%s\n' 'Usage: emit_winget_dsc.sh --out <stem_or_file> [--app-name <name>] [--app-version <ver>] [--manifest <packaging.json>] [COMPONENT VERSION ...]'
}

# ## _ewd_write_if_changed
# Atomically moves temporary file ($1) to destination ($2) only when bytes differ for 2x idempotency.
_ewd_write_if_changed() {
  _ewc_src="$1"
  _ewc_dst="$2"
  _ewc_dir=$(dirname -- "$_ewc_dst")
  [ -z "$_ewc_dir" ] || mkdir -p "$_ewc_dir"
  if [ -f "$_ewc_dst" ] && cmp -s "$_ewc_src" "$_ewc_dst" 2>/dev/null; then
    rm -f "$_ewc_src"
    return 0
  fi
  mv -f "$_ewc_src" "$_ewc_dst"
}

OUT_BASE=''
APP_TITLE='LibScript Deployment'
APP_VER='1.0.0'
MANIFEST_JSON=''
DEPS_PAIRS=''

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_ewd_help; exit 0 ;;
    --out|--out-file|--out-prefix) OUT_BASE="$2"; shift 2 ;;
    --out=*|--out-file=*|--out-prefix=*) OUT_BASE="${1#*=}"; shift ;;
    --app-name) APP_TITLE="$2"; shift 2 ;;
    --app-name=*) APP_TITLE="${1#*=}"; shift ;;
    --app-version) APP_VER="$2"; shift 2 ;;
    --app-version=*) APP_VER="${1#*=}"; shift ;;
    --manifest) MANIFEST_JSON="$2"; shift 2 ;;
    --manifest=*) MANIFEST_JSON="${1#*=}"; shift ;;
    --*) shift ;;
    *)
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
      ;;
  esac
done

[ -n "$OUT_BASE" ] || exit 0

STEM="$OUT_BASE"
case "$STEM" in
  *.msi) STEM="${STEM%.msi}" ;;
  *.exe) STEM="${STEM%.exe}" ;;
  *.wxs) STEM="${STEM%.wxs}" ;;
esac
OUT_DIR=$(dirname -- "$STEM")
mkdir -p "$OUT_DIR"

if [ -z "$DEPS_PAIRS" ] && [ -n "$MANIFEST_JSON" ] && [ -f "$MANIFEST_JSON" ] && _vr_ensure_jq; then
  export LIBSCRIPT_MANIFEST_JSON="$MANIFEST_JSON"
  DEPS_PAIRS=$(_vr_jq_lf -r '
    if (.chained_packages | type) == "array" then
      .chained_packages[] | "\(.component // .id):\(.version // "latest")"
    elif (.deps | type) == "object" then
      .deps | to_entries[] | "\(.key):\(if (.value | type) == "object" then (.value.version // "latest") else (.value | tostring) end)"
    elif (.dependencies | type) == "object" then
      .dependencies | to_entries[] | "\(.key):\(if (.value | type) == "object" then (.value.version // "latest") else (.value | tostring) end)"
    else empty end
  ' "$MANIFEST_JSON" 2>/dev/null | tr '\n' ' ')
fi

_saved_os="${LIBSCRIPT_TARGET_OS:-}"
_saved_distro="${LIBSCRIPT_TARGET_DISTRO:-}"
export LIBSCRIPT_TARGET_OS='windows'
export LIBSCRIPT_TARGET_DISTRO='windows'
_win_pm="${LIBSCRIPT_PKG_MGR:-winget}"
case "$_win_pm" in winget|choco|scoop) ;; *) _win_pm='winget' ;; esac

WINGET_IDS=''
DISTRO_ARR='[]'
LIBSCRIPT_ARR='[]'
HAS_DISTRO=0

for _pair in $DEPS_PAIRS; do
  _rc="${_pair%%:*}"
  _rv="${_pair#*:}"
  [ -z "$_rc" ] && continue
  _comp=$(libscript_canonical_component "$_rc")
  _var_mode=$(libscript_resolve_variant "$_comp" "$_rv" 'package')
  if [ "$_var_mode" = 'distro' ]; then
    HAS_DISTRO=1
    _wg_spec=$(libscript_resolve_distro_pkg_spec "$_comp" "$_rv" 'windows' 'winget' 2>/dev/null || true)
    _pm_spec=$(libscript_resolve_distro_pkg_spec "$_comp" "$_rv" 'windows' "$_win_pm" 2>/dev/null || true)
    for _wid in $_wg_spec; do
      case " $WINGET_IDS " in
        *" $_wid "*) ;;
        *) WINGET_IDS="${WINGET_IDS}${WINGET_IDS:+ }${_wid}" ;;
      esac
    done
    if _vr_ensure_jq; then
      # shellcheck disable=SC2016
      DISTRO_ARR=$(printf '%s\n' "$DISTRO_ARR" | _vr_jq_lf --arg c "$_comp" --arg wg "$_wg_spec" --arg pm "$_pm_spec" '. + [{component: $c, winget_ids: ($wg | split(" ") | map(select(length > 0))), packages: ($pm | split(" ") | map(select(length > 0)))}]')
    fi
  else
    if _vr_ensure_jq; then
      # shellcheck disable=SC2016
      LIBSCRIPT_ARR=$(printf '%s\n' "$LIBSCRIPT_ARR" | _vr_jq_lf --arg c "$_comp" --arg v "$_rv" '. + [{component: $c, version: $v}]')
    fi
  fi
done

if [ -n "$_saved_os" ]; then LIBSCRIPT_TARGET_OS="$_saved_os"; else unset LIBSCRIPT_TARGET_OS || true; fi
if [ -n "$_saved_distro" ]; then LIBSCRIPT_TARGET_DISTRO="$_saved_distro"; else unset LIBSCRIPT_TARGET_DISTRO || true; fi

if [ "$HAS_DISTRO" -eq 0 ]; then
  exit 0
fi

WORK_TMP=$(mktemp -d "${TMPDIR:-/tmp}/ls_winget_dsc.XXXXXX")
DSC_TMP="${WORK_TMP}/dsc.yaml"
{
  # shellcheck disable=SC2016
  printf '# yaml-language-server: $schema=https://aka.ms/configuration-dsc-schema/0.2\n'
  printf '# Generated by LibScript for %s (%s) -- winget configure --file <this-file> --accept-configuration-agreements\n' "$APP_TITLE" "$APP_VER"
  printf 'properties:\n'
  printf '  configurationVersion: 0.2.0\n'
  printf '  resources:\n'
  for _wid in $WINGET_IDS; do
    _res_id=$(printf '%s' "$_wid" | tr '.' '_')
    printf '    - resource: Microsoft.WinGet.DSC/WinGetPackage\n'
    printf '      id: install_%s\n' "$_res_id"
    printf '      directives:\n'
    printf '        description: Install official %s package via WinGet\n' "$_wid"
    printf '        allowPrerelease: false\n'
    printf '      settings:\n'
    printf '        id: %s\n' "$_wid"
    printf '        source: winget\n'
  done
} > "$DSC_TMP"

cp -f "$DSC_TMP" "${WORK_TMP}/dsc2.yaml"
_ewd_write_if_changed "$DSC_TMP" "${STEM}.configuration.dsc.yaml"
_ewd_write_if_changed "${WORK_TMP}/dsc2.yaml" "${STEM}.winget"

if _vr_ensure_jq; then
  jq -n \
    --arg format 'msi' \
    --arg platform 'windows' \
    --arg pkg_mgr "$_win_pm" \
    --arg app_title "$APP_TITLE" \
    --arg version "$APP_VER" \
    --arg dsc_file "$(basename -- "${STEM}.configuration.dsc.yaml")" \
    --arg winget_file "$(basename -- "${STEM}.winget")" \
    --argjson distro_packages "$DISTRO_ARR" \
    --argjson libscript_components "$LIBSCRIPT_ARR" \
    '{
      format: $format,
      platform: $platform,
      pkg_mgr: $pkg_mgr,
      app_title: $app_title,
      version: $version,
      dsc_configuration: $dsc_file,
      winget_configuration: $winget_file,
      distro_packages: $distro_packages,
      libscript_components: $libscript_components
    }' > "${WORK_TMP}/manifest.json"
  _ewd_write_if_changed "${WORK_TMP}/manifest.json" "${OUT_DIR}/distro_variant_manifest.json"
fi

rm -rf "$WORK_TMP"
exit 0
