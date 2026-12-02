#!/bin/sh
# ## Overview
# Compiles standalone reusable modular Linux component packages (`libscript-<component>`)
# in `.deb`, `.rpm`, and/or `.apk` formats across `--online`, `--offline`, or `--variant all` modes.
#
# ## Usage
# ./synthesis/linux/build_component_linux_pkg.sh --component <name> [--version <ver>] [--format deb|rpm|apk|all] [--variant online|offline|all] [--out-dir <dir>]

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

COMP_NAME=''
COMP_VER='1.0.0'
TARGET_FMT='all'
VARIANT_SEL='online'
OFFLINE_SRC=''
OUT_DIR="${LIBSCRIPT_ROOT_DIR}/dist/linux"
ARCH_SEL='x86_64'
FORCE_CROSS="${LIBSCRIPT_FORCE_CROSS_LINUX_PKG:-0}"

# ## show_help
# Displays CLI options for build_component_linux_pkg.sh.
show_help() {
  printf 'Usage: %s --component <name> [--version <ver>] [--format deb|rpm|apk|all] [--variant online|offline|all] [--offline-source <dir>] [--out-dir <dir>]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --component) COMP_NAME="$2"; shift 2 ;;
    --component=*) COMP_NAME="${1#*=}"; shift ;;
    --version) COMP_VER="$2"; shift 2 ;;
    --version=*) COMP_VER="${1#*=}"; shift ;;
    --format) TARGET_FMT="$2"; shift 2 ;;
    --format=*) TARGET_FMT="${1#*=}"; shift ;;
    --variant) VARIANT_SEL="$2"; shift 2 ;;
    --variant=*) VARIANT_SEL="${1#*=}"; shift ;;
    --online) VARIANT_SEL='online'; shift ;;
    --offline) VARIANT_SEL='offline'; shift ;;
    --offline-source) OFFLINE_SRC="$2"; shift 2 ;;
    --offline-source=*) OFFLINE_SRC="${1#*=}"; shift ;;
    --out-dir) OUT_DIR="$2"; shift 2 ;;
    --out-dir=*) OUT_DIR="${1#*=}"; shift ;;
    --arch) ARCH_SEL="$2"; shift 2 ;;
    --arch=*) ARCH_SEL="${1#*=}"; shift ;;
    --force-cross) FORCE_CROSS='1'; shift ;;
    --fast-smoke) export LIBSCRIPT_FAST_SMOKE_PAYLOAD='1'; shift ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

if [ -z "$COMP_NAME" ]; then
  printf '[ERROR] --component is required.\n' >&2
  exit 1
fi

mkdir -p "$OUT_DIR"
VAR_LIST="$VARIANT_SEL"
[ "$VARIANT_SEL" = 'all' ] && VAR_LIST='online offline'
FMT_LIST="$TARGET_FMT"
[ "$TARGET_FMT" = 'all' ] && FMT_LIST='deb rpm apk'

for _var in $VAR_LIST; do
  STAGE_WORK=$(mktemp -d "${TMPDIR:-/tmp}/ls_comp_lnx_${COMP_NAME}.XXXXXX")
  set -- --component "$COMP_NAME" --version "$COMP_VER" --stage-dir "$STAGE_WORK" --variant "$_var"
  [ -n "$OFFLINE_SRC" ] && set -- "$@" --offline-source "$OFFLINE_SRC"
  "${SCRIPT_DIR}/template_component_linux_pkg.sh" "$@"

  PKG_BASE="libscript-${COMP_NAME}"
  COMP_TITLE="${COMP_NAME} Service/Runtime"
  PROVIDES_CSV=''
  while IFS='=' read -r _mk _mv; do
    _mvc=$(printf '%s' "$_mv" | sed "s/^'//; s/'$//")
    case "$_mk" in
      PKG_NAME) PKG_BASE="$_mvc" ;;
      COMP_TITLE) COMP_TITLE="$_mvc" ;;
      PROVIDES_CSV) PROVIDES_CSV="$_mvc" ;;
    esac
  done < "${STAGE_WORK}/component_meta.env"

  EFF_NAME="$PKG_BASE"
  if [ "$VARIANT_SEL" = 'all' ] && [ "$_var" = 'offline' ]; then
    EFF_NAME="${PKG_BASE}-offline"
  fi
  PROVIDES_FULL="$PKG_BASE"
  [ -n "$PROVIDES_CSV" ] && PROVIDES_FULL="${PKG_BASE}, ${PROVIDES_CSV}"

  for _fmt in $FMT_LIST; do
    case "$_fmt" in
      deb)
        _deb_arch='amd64'
        case "$ARCH_SEL" in arm64|aarch64) _deb_arch='arm64' ;; all|noarch) _deb_arch='all' ;; esac
        _out_f="${OUT_DIR}/${EFF_NAME}_${COMP_VER}_${_deb_arch}.deb"
        [ "$VARIANT_SEL" = 'all' ] && _out_f="${OUT_DIR}/${PKG_BASE}_${COMP_VER}-${_var}_${_deb_arch}.deb"
        ;;
      rpm)
        _rpm_arch='x86_64'
        case "$ARCH_SEL" in arm64|aarch64) _rpm_arch='aarch64' ;; all|noarch) _rpm_arch='noarch' ;; esac
        _out_f="${OUT_DIR}/${EFF_NAME}-${COMP_VER}-1.${_rpm_arch}.rpm"
        [ "$VARIANT_SEL" = 'all' ] && _out_f="${OUT_DIR}/${PKG_BASE}-${COMP_VER}-${_var}.${_rpm_arch}.rpm"
        ;;
      apk)
        _apk_arch='x86_64'
        case "$ARCH_SEL" in arm64|aarch64) _apk_arch='aarch64' ;; all|noarch) _apk_arch='noarch' ;; esac
        _out_f="${OUT_DIR}/${EFF_NAME}-${COMP_VER}-r1.${_apk_arch}.apk"
        [ "$VARIANT_SEL" = 'all' ] && _out_f="${OUT_DIR}/${PKG_BASE}-${COMP_VER}-${_var}.${_apk_arch}.apk"
        ;;
    esac

    set -- \
      --format "$_fmt" \
      --out "$_out_f" \
      --name "$PKG_BASE" \
      --version "$COMP_VER" \
      --arch "$ARCH_SEL" \
      --summary "LibScript Modular Component: ${COMP_TITLE} (${_var})" \
      --provides "$PROVIDES_FULL" \
      --root-dir "${STAGE_WORK}/root" \
      --hooks-dir "${STAGE_WORK}/hooks"
    [ "$FORCE_CROSS" = '1' ] && set -- "$@" --force-cross
    "${SCRIPT_DIR}/_pack_archive.sh" "$@"
    printf '[OK] Built component %s (%s): %s\n' "$_fmt" "$_var" "$_out_f"
  done
  rm -rf "$STAGE_WORK"
done
