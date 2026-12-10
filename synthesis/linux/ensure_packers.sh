#!/bin/sh
# ## Overview
# Compiles and caches LibScript's zero-dependency ISO C11 cross-OS Linux binary package
# packers (`ls-deb-pack`, `ls-rpm-pack`, `ls-apk-pack`) into `${LIBSCRIPT_HOME}/linux-pkg/bin`.
#
# ## Usage
# ./synthesis/linux/ensure_packers.sh [--bin-dir <dir>] [--rebuild]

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

BIN_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/linux-pkg/bin"
FORCE_REBUILD=0

# ## show_help
# Prints CLI usage for ensure_packers.sh.
show_help() {
  printf '%s\n' 'Usage: ensure_packers.sh [--bin-dir <dir>] [--rebuild] [--help]'
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?')
      show_help
      exit 0
      ;;
    --bin-dir)
      BIN_DIR="$2"
      shift 2
      ;;
    --bin-dir=*)
      BIN_DIR="${1#*=}"
      shift
      ;;
    --rebuild)
      FORCE_REBUILD=1
      shift
      ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

mkdir -p "$BIN_DIR"

# ## resolve_c_compiler
# Finds an available C11 compiler on PATH or bootstraps `_lib/languages/c`.
resolve_c_compiler() {
  for _cand in "${CC:-}" cc clang gcc; do
    [ -n "$_cand" ] || continue
    if command -v "$_cand" >/dev/null 2>&1; then
      printf '%s\n' "$_cand"
      return 0
    fi
  done
  if [ -x "${LIBSCRIPT_ROOT_DIR}/libscript.sh" ]; then
    STACK='' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install c latest >/dev/null 2>&1 || true
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/languages/c/env.sh" ]; then
      _ep_this="$THIS_FILE"; _ep_dir="$SCRIPT_DIR"; _ep_st="$STACK"
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/languages/c/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "$SCRIPT_NAME" >/dev/null 2>&1 || true
      unset SCRIPT_NAME || true
      THIS_FILE="$_ep_this"; SCRIPT_DIR="$_ep_dir"; STACK="$_ep_st"
      export STACK
    fi
  fi
  for _cand in cc clang gcc; do
    if command -v "$_cand" >/dev/null 2>&1; then
      printf '%s\n' "$_cand"
      return 0
    fi
  done
  return 1
}

# ## build_one_packer
# Compiles a single C11 packer source file if the cached binary is missing or older than source.
build_one_packer() {
  _src="$1"
  _bin_name="$2"
  _out="${BIN_DIR}/${_bin_name}"
  if [ "$FORCE_REBUILD" -eq 0 ] && [ -x "$_out" ] && [ -z "$(find "$_src" -newer "$_out" 2>/dev/null)" ]; then
    return 0
  fi
  _cc=$(resolve_c_compiler || true)
  if [ -z "$_cc" ]; then
    printf '[ERROR] No C11 compiler found to build %s\n' "$_bin_name" >&2
    return 1
  fi
  _tmp_out="${_out}.tmp.$$"
  if ! "$_cc" -std=c11 -O2 -Wall -Wextra -o "$_tmp_out" "$_src"; then
    rm -f "$_tmp_out"
    printf '[ERROR] Failed compiling %s from %s\n' "$_bin_name" "$_src" >&2
    return 1
  fi
  chmod 0755 "$_tmp_out"
  mv -f "$_tmp_out" "$_out"
  mkdir -p "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/bin"
  ln -sf "$_out" "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/bin/${_bin_name}" 2>/dev/null || true
}

build_one_packer "${SCRIPT_DIR}/src/deb_packer.c" 'ls-deb-pack'
build_one_packer "${SCRIPT_DIR}/src/rpm_packer.c" 'ls-rpm-pack'
build_one_packer "${SCRIPT_DIR}/src/apk_packer.c" 'ls-apk-pack'

printf '%s\n' "$BIN_DIR"
