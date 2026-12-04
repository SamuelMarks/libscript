#!/bin/sh
# ## Overview
# Synthesizes a single monolithic / mega-Dockerfile from CLI component pairs, libscript.json,
# packaging.json, or multi-daemon workloads (such as Open edX), featuring ADD download layer
# caching prior to COPY, air-gapped --offline support, and multi-daemon container supervision.
#
# ## Usage
# ./synthesis/docker/build_dockerfile.sh [--online|--offline] [--base <img_tag>] [--add-checksum] [--out <file>] [--out-dir <dir>] [target_or_components...]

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
    if (return 0 2>/dev/null); then return 0; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR

_bdf_this="${THIS_FILE}"
_bdf_dir="${SCRIPT_DIR}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/synthesis/docker/_docker_common.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="$_bdf_this"
SCRIPT_DIR="$_bdf_dir"

# ## show_dockerfile_help
# Displays CLI options for the monolithic / mega-Dockerfile synthesizer.
show_dockerfile_help() {
  cat << 'EOF_HELP'
Usage: build_dockerfile.sh [OPTIONS] [<workload_or_json> | <component> [version] [url] ...]

Options:
  --online                  Emit ADD remote download-caching layers prior to COPY (default)
  --offline, -o             Emit air-gapped offline Dockerfile using COPY cache/ /opt/libscript_cache/
  --base, --base-image <img> Base OCI image (default: debian:bookworm-slim; aliases: debian, alpine, ubuntu)
  --arch <x64|arm64>        Target container CPU architecture (default: x64)
  --add-checksum            Emit BuildKit # syntax=docker/dockerfile:1 and ADD --checksum=sha256:<hex>
  --no-add-checksum         Omit --checksum on ADD directives (default)
  --with-caddy              Include Caddy ingress / MFE static server inside Open edX mega-Dockerfile
  --app-name <title>        Application display title override
  --app-version <ver>       Application semantic version override
  --out, --output <file>    Write Dockerfile idempotently to <file> (default: stdout unless --out-dir set)
  --out-dir <dir>           Write Dockerfile, .dockerignore, and <app>.env.example into <dir>
  --help, -h                Show this help text
EOF_HELP
}

BASE_IMAGE=''
BASE_RAW_ARG=''
TARGET_OS_ARG="${LIBSCRIPT_TARGET_OS:-linux}"
VARIANT_ARG="${LIBSCRIPT_CLI_VARIANT:-${LIBSCRIPT_VARIANT:-}}"
DISTRO_CSV="${LIBSCRIPT_DISTRO_COMPONENTS:-}"
LIBSCRIPT_CSV="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:-}"
RUNTIME_REUSE="${DOCKER_RUNTIME_REUSE:-}"
IS_OFFLINE=0
[ "${LIBSCRIPT_OFFLINE:-0}" = '1' ] && IS_OFFLINE=1
ADD_CHECKSUM=''
TARGET_ARCH_ARG="${TARGET_ARCH:-x64}"
WITH_CADDY=0
APP_NAME_OVR=''
APP_VER_OVR=''
OUT_FILE_PATH=''
OUT_DIR_PATH=''
POS_FILE=$(mktemp "${TMPDIR:-/tmp}/ls_bdf_pos.XXXXXX")
WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_bdf_work.XXXXXX")
trap 'rm -rf "$POS_FILE" "$WORK_DIR"' EXIT INT TERM

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?')
      show_dockerfile_help
      exit 0
      ;;
    --offline|-o) IS_OFFLINE=1; shift ;;
    --online) IS_OFFLINE=0; shift ;;
    --base|--base-image) BASE_IMAGE="${2:-debian:bookworm-slim}"; BASE_RAW_ARG="$BASE_IMAGE"; shift 2 ;;
    --base=*|--base-image=*) BASE_IMAGE="${1#*=}"; BASE_RAW_ARG="$BASE_IMAGE"; shift ;;
    --os) TARGET_OS_ARG="${2:-linux}"; shift 2 ;;
    --os=*) TARGET_OS_ARG="${1#*=}"; shift ;;
    --arch) TARGET_ARCH_ARG="${2:-x64}"; shift 2 ;;
    --arch=*) TARGET_ARCH_ARG="${1#*=}"; shift ;;
    --variant) VARIANT_ARG="${2:-}"; shift 2 ;;
    --variant=*) VARIANT_ARG="${1#*=}"; shift ;;
    --prefer-distro|--choose-official) VARIANT_ARG='distro'; shift ;;
    --prefer-libscript) VARIANT_ARG='libscript'; shift ;;
    --distro-components|--official-components) DISTRO_CSV="${DISTRO_CSV:+${DISTRO_CSV},}${2:-}"; shift 2 ;;
    --distro-components=*|--official-components=*) DISTRO_CSV="${DISTRO_CSV:+${DISTRO_CSV},}${1#*=}"; shift ;;
    --libscript-components|--custom-components) LIBSCRIPT_CSV="${LIBSCRIPT_CSV:+${LIBSCRIPT_CSV},}${2:-}"; shift 2 ;;
    --libscript-components=*|--custom-components=*) LIBSCRIPT_CSV="${LIBSCRIPT_CSV:+${LIBSCRIPT_CSV},}${1#*=}"; shift ;;
    --docker-runtime-reuse) RUNTIME_REUSE="${2:-}"; shift 2 ;;
    --docker-runtime-reuse=*) RUNTIME_REUSE="${1#*=}"; shift ;;
    --version-policy) shift 2 ;;
    --version-policy=*|--strict-variant|--no-variant-fallback|--target-distro=*|--pkg-mgr=*) shift ;;
    --image-strategy) VARIANT_ARG="${2:-}"; shift 2 ;;
    --image-strategy=*) VARIANT_ARG="${1#*=}"; shift ;;
    --reuse-official-images) VARIANT_ARG='distro-runtimes'; shift ;;
    --no-official-images|--all-custom) VARIANT_ARG='libscript'; shift ;;
    --add-checksum) ADD_CHECKSUM='1'; shift ;;
    --no-add-checksum) ADD_CHECKSUM='0'; shift ;;
    --with-caddy) WITH_CADDY=1; shift ;;
    --app-name) APP_NAME_OVR="${2:-}"; shift 2 ;;
    --app-name=*) APP_NAME_OVR="${1#*=}"; shift ;;
    --app-version) APP_VER_OVR="${2:-}"; shift 2 ;;
    --app-version=*) APP_VER_OVR="${1#*=}"; shift ;;
    --out|--output|--out-file) OUT_FILE_PATH="${2:-}"; shift 2 ;;
    --out=*|--output=*|--out-file=*) OUT_FILE_PATH="${1#*=}"; shift ;;
    --out-dir) OUT_DIR_PATH="${2:-}"; shift 2 ;;
    --out-dir=*) OUT_DIR_PATH="${1#*=}"; shift ;;
    --profile) [ -n "${2:-}" ] && printf '%s\n' "$2" >> "$POS_FILE"; shift 2 ;;
    --profile=*) _pv="${1#*=}"; [ -n "$_pv" ] && printf '%s\n' "$_pv" >> "$POS_FILE"; shift ;;
    --format) shift 2 ;;
    --format=*) shift ;;
    --monolithic|--mega-dockerfile|--single-dockerfile) shift ;;
    --topology) shift 2 ;;
    --topology=*) shift ;;
    *)
      printf '%s\n' "$1" >> "$POS_FILE"
      shift
      ;;
  esac
done

set --
while IFS= read -r _p_line || [ -n "$_p_line" ]; do
  set -- "$@" "$_p_line"
done < "$POS_FILE"

docker_build_spec_json "$WORK_DIR" "$TARGET_ARCH_ARG" "$APP_NAME_OVR" "$APP_VER_OVR" "$WITH_CADDY" "$@"
SPEC_JSON="${WORK_DIR}/spec.json"

BASE_EXPLICIT='0'
if [ -n "$BASE_RAW_ARG" ]; then
  case "$BASE_RAW_ARG" in
    debian|bookworm|trixie|debian:trixie|debian:bookworm-slim|debian:trixie-slim|ubuntu|noble|jammy|ubuntu:24.04|ubuntu:22.04|alpine|alpine:3.21|alpine:latest|rocky|rockylinux|rocky9|rocky10|rockylinux:9-minimal|rockylinux/rockylinux:10|windows|nanoserver|servercore)
      BASE_EXPLICIT='0'
      ;;
    *)
      BASE_EXPLICIT='1'
      ;;
  esac
fi

if [ "$TARGET_OS_ARG" = 'windows' ] && [ -z "$BASE_IMAGE" ]; then
  BASE_IMAGE='mcr.microsoft.com/windows/nanoserver:ltsc2022'
fi
if [ -z "$BASE_IMAGE" ]; then
  BASE_IMAGE=$(jq -r '.docker_config.base_image // "debian:bookworm-slim"' "$SPEC_JSON")
fi
BASE_IMAGE=$(docker_normalize_base_image "$BASE_IMAGE")

if [ -z "$ADD_CHECKSUM" ]; then
  _pref_cs=$(jq -r 'if .docker_config.add_checksum == true then "1" else "0" end' "$SPEC_JSON")
  ADD_CHECKSUM="$_pref_cs"
fi

OCI_ARCH=$(docker_oci_arch "$TARGET_ARCH_ARG")
RENDERED_TMP="${WORK_DIR}/Dockerfile.rendered"

jq -r \
  --arg base_image "$BASE_IMAGE" \
  --arg oci_arch "$OCI_ARCH" \
  --arg is_offline "$IS_OFFLINE" \
  --arg add_checksum "$ADD_CHECKSUM" \
  --arg variant_policy "$VARIANT_ARG" \
  --arg distro_csv "$DISTRO_CSV" \
  --arg libscript_csv "$LIBSCRIPT_CSV" \
  --arg docker_runtime_reuse "$RUNTIME_REUSE" \
  --arg base_explicit "$BASE_EXPLICIT" \
  --arg target_os "$TARGET_OS_ARG" \
  -f "${LIBSCRIPT_ROOT_DIR}/synthesis/docker/render_dockerfile.jq" \
  "$SPEC_JSON" > "$RENDERED_TMP"

if grep -Fq '# LIBC_MISMATCH_ERROR:' "$RENDERED_TMP"; then
  grep -F '# LIBC_MISMATCH_ERROR:' "$RENDERED_TMP" >&2
  exit 65
fi

if [ -n "$OUT_DIR_PATH" ] && [ -z "$OUT_FILE_PATH" ]; then
  OUT_FILE_PATH="${OUT_DIR_PATH%/}/Dockerfile"
fi

if [ -n "$OUT_DIR_PATH" ]; then
  mkdir -p "$OUT_DIR_PATH"
  docker_emit_dockerignore "$OUT_DIR_PATH"
  docker_emit_env_example "$OUT_DIR_PATH" "$SPEC_JSON"
fi

if [ -n "$OUT_FILE_PATH" ]; then
  docker_write_file_idempotent "$RENDERED_TMP" "$OUT_FILE_PATH"
else
  cat "$RENDERED_TMP"
fi
