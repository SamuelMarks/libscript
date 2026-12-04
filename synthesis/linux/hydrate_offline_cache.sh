#!/bin/sh
# ## Overview
# Hydrates and SHA-256 verifies offline air-gapped Linux runtime, database, wheel, and codebase
# caches from an `offline_bundle.linux.json` manifest (supporting `linux-x64`, `linux-arm64`, `linux-musl-x64`).
#
# ## Usage
# ./synthesis/linux/hydrate_offline_cache.sh --manifest <offline_bundle.linux.json> [--platform linux-x64] [--cache-dir <dir>] [--verify-only] [--mock-hydrate]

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

_sv_this="$THIS_FILE"; _sv_dir="$SCRIPT_DIR"; _sv_st="$STACK"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/pkg_mgr.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "$SCRIPT_NAME"
unset SCRIPT_NAME || true
THIS_FILE="$_sv_this"; SCRIPT_DIR="$_sv_dir"; STACK="$_sv_st"
export STACK

MANIFEST=''
PLATFORM='linux-x64'
CACHE_DIR="${LIBSCRIPT_ROOT_DIR}/cache/linux-x64"
VERIFY_ONLY=0
MOCK_HYDRATE=0

# ## show_help
# Displays CLI options for hydrate_offline_cache.sh.
show_help() {
  printf 'Usage: %s --manifest <offline_bundle.linux.json> [--platform <plat>] [--cache-dir <dir>] [--verify-only] [--mock-hydrate]\n' "$(basename "$THIS_FILE")"
  exit 0
}

for _chk_a in "$@"; do
  case "$_chk_a" in
    --variant=distro*|--prefer-distro|--include-oci|--oci)
      exec "${LIBSCRIPT_ROOT_DIR}/synthesis/common/hydrate_distro_cache.sh" --platform debian "$@"
      ;;
  esac
done

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --manifest) MANIFEST="$2"; shift 2 ;;
    --manifest=*) MANIFEST="${1#*=}"; shift ;;
    --platform) PLATFORM="$2"; shift 2 ;;
    --platform=*) PLATFORM="${1#*=}"; shift ;;
    --cache-dir) CACHE_DIR="$2"; shift 2 ;;
    --cache-dir=*) CACHE_DIR="${1#*=}"; shift ;;
    --verify-only) VERIFY_ONLY=1; shift ;;
    --mock-hydrate) MOCK_HYDRATE=1; shift ;;
    --wheels|--codebase|--npm) shift ;;
    *)
      [ -z "$MANIFEST" ] && MANIFEST="$1"
      shift
      ;;
  esac
done

if [ -z "$MANIFEST" ] || [ ! -f "$MANIFEST" ]; then
  printf '[ERROR] Valid --manifest <offline_bundle.linux.json> is required.\n' >&2
  exit 1
fi

mkdir -p "${CACHE_DIR}/runtimes" "${CACHE_DIR}/databases" "${CACHE_DIR}/wheels" "${CACHE_DIR}/codebase"
PACKER_BIN_DIR=$("${SCRIPT_DIR}/ensure_packers.sh")
APK_PACK="${PACKER_BIN_DIR}/ls-apk-pack"

# ## hydrate_bucket
# Downloads or verifies each entry in bucket $1 (`runtimes` or `databases`) under CACHE_DIR/$1.
hydrate_bucket() {
  _hb_bucket="$1"
  _hb_keys=$(jq -r --arg b "$_hb_bucket" '.[$b] // {} | keys[]' "$MANIFEST" 2>/dev/null || true)
  for _k in $_hb_keys; do
    _fn=$(jq -r --arg b "$_hb_bucket" --arg k "$_k" --arg p "$PLATFORM" '.platforms[$p][$b][$k].filename // .[$b][$k].platforms[$p].filename // .[$b][$k].filename' "$MANIFEST")
    _url=$(jq -r --arg b "$_hb_bucket" --arg k "$_k" --arg p "$PLATFORM" '.platforms[$p][$b][$k].url // .[$b][$k].platforms[$p].url // .[$b][$k].url' "$MANIFEST")
    _sha=$(jq -r --arg b "$_hb_bucket" --arg k "$_k" --arg p "$PLATFORM" '.platforms[$p][$b][$k].sha256 // .[$b][$k].platforms[$p].sha256 // .[$b][$k].sha256' "$MANIFEST")
    _dst="${CACHE_DIR}/${_hb_bucket}/${_fn}"

    if [ ! -f "$_dst" ]; then
      if [ "$VERIFY_ONLY" -eq 1 ]; then
        printf '[FAIL] Missing cached artifact: %s\n' "$_dst" >&2
        return 1
      elif [ "$MOCK_HYDRATE" -eq 1 ]; then
        : > "$_dst"
      else
        libscript_download "$_url" "$_dst" "$_sha"
      fi
    fi

    if [ "$_sha" != 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855' ] || [ "$MOCK_HYDRATE" -eq 1 ]; then
      _got=$("$APK_PACK" --sha256 "$_dst")
      if [ "$_got" != "$_sha" ] && [ "$MOCK_HYDRATE" -eq 0 ]; then
        printf '[FAIL] SHA-256 mismatch for %s (expected %s, got %s)\n' "$_dst" "$_sha" "$_got" >&2
        return 1
      fi
    fi
  done
}

hydrate_bucket 'runtimes'
hydrate_bucket 'databases'

# Hydrate codebase archive
CB_FN=$(jq -r '.codebase.archive_filename // empty' "$MANIFEST")
CB_URL=$(jq -r '.codebase.archive_url // empty' "$MANIFEST")
CB_SHA=$(jq -r '.codebase.archive_sha256 // empty' "$MANIFEST")
if [ -n "$CB_FN" ]; then
  CB_DST="${CACHE_DIR}/codebase/${CB_FN}"
  if [ ! -f "$CB_DST" ]; then
    if [ "$VERIFY_ONLY" -eq 1 ]; then
      printf '[FAIL] Missing cached codebase archive: %s\n' "$CB_DST" >&2
      exit 1
    elif [ "$MOCK_HYDRATE" -eq 1 ]; then
      : > "$CB_DST"
    else
      libscript_download "$CB_URL" "$CB_DST" "$CB_SHA"
    fi
  fi
fi

# Hydrate wheels if declared
WHL_CNT=$(jq '(.wheels.packages // []) | length' "$MANIFEST")
_wi=0
while [ "$_wi" -lt "$WHL_CNT" ]; do
  _wfn=$(jq -r ".wheels.packages[$_wi].filename" "$MANIFEST")
  _wurl=$(jq -r ".wheels.packages[$_wi].url" "$MANIFEST")
  _wsha=$(jq -r ".wheels.packages[$_wi].sha256" "$MANIFEST")
  _wdst="${CACHE_DIR}/wheels/${_wfn}"
  if [ ! -f "$_wdst" ]; then
    if [ "$VERIFY_ONLY" -eq 1 ]; then
      printf '[FAIL] Missing cached wheel: %s\n' "$_wdst" >&2
      exit 1
    elif [ "$MOCK_HYDRATE" -eq 1 ]; then
      : > "$_wdst"
    else
      libscript_download "$_wurl" "$_wdst" "$_wsha"
    fi
  fi
  _wi=$((_wi + 1))
done

printf '[PASS] Linux offline cache hydrated and verified (%s): %s\n' "$PLATFORM" "$CACHE_DIR"
