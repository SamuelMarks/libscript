#!/bin/sh
# ## Overview
# Synthesizes coordinated multi-service docker-compose.yml topologies alongside small,
# role-specific custom Dockerfile.<service> files while reusing official upstream OCI images
# (e.g. postgres, redis, mysql, mongodb, meilisearch) and folding non-daemon language runtimes.
#
# ## Usage
# ./synthesis/docker/build_compose.sh [OPTIONS] [<workload_or_json> | <component> [version] [url] ...]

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

_bc_this="${THIS_FILE}"
_bc_dir="${SCRIPT_DIR}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/synthesis/docker/_docker_common.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="$_bc_this"
SCRIPT_DIR="$_bc_dir"

# ## show_compose_help
# Displays CLI options for the multi-Dockerfile and docker-compose.yml synthesizer.
show_compose_help() {
  cat << 'EOF_HELP'
Usage: build_compose.sh [OPTIONS] [<workload_or_json> | <component> [version] [url] ...]

Options:
  --online                          Online mode with ADD download caching & official backing images (default)
  --offline, -o                     Air-gapped offline mode with internal: true network & read-only cache mount
  --image-strategy <strategy>       official-backing (default) | all-custom | official-all
  --reuse-official-images           Reuse official upstream OCI images for backing services
  --no-official-images, --all-custom Build custom LibScript Dockerfiles for every service including databases
  --official-components <csv>       Comma-separated components forced to use official upstream images
  --custom-components <csv>         Comma-separated components forced to build custom LibScript Dockerfiles
  --base, --base-image <img>        Base OCI image for custom Dockerfiles (default: debian:bookworm-slim)
  --arch <x64|arm64>                Target container CPU architecture (default: x64)
  --add-checksum                    Emit BuildKit ADD --checksum=sha256:<hex> on verified downloads
  --with-caddy                      Include Caddy reverse-proxy / MFE container in Open edX Compose stack
  --app-name <title>                Application display title override
  --app-version <ver>               Application semantic version override
  --out, --output <file>            Write docker-compose.yml to <file> (companion Dockerfiles in dirname(<file>))
  --out-dir <dir>                   Write docker-compose.yml, Dockerfile.<svc>, .dockerignore, and .env.example to <dir>
  --help, -h                        Show this help text
EOF_HELP
}

BASE_IMAGE=''
IS_OFFLINE=0
[ "${LIBSCRIPT_OFFLINE:-0}" = '1' ] && IS_OFFLINE=1
IMAGE_STRATEGY=''
VARIANT_ARG="${LIBSCRIPT_CLI_VARIANT:-${LIBSCRIPT_VARIANT:-}}"
RUNTIME_REUSE="${DOCKER_RUNTIME_REUSE:-}"
REUSE_EXPLICIT='0'
OFFICIAL_CSV="${LIBSCRIPT_DISTRO_COMPONENTS:-}"
CUSTOM_CSV="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:-}"
ADD_CHECKSUM=''
TARGET_ARCH_ARG="${TARGET_ARCH:-x64}"
WITH_CADDY=0
APP_NAME_OVR=''
APP_VER_OVR=''
OUT_FILE_PATH=''
OUT_DIR_PATH=''

POS_FILE=$(mktemp "${TMPDIR:-/tmp}/ls_bc_pos.XXXXXX")
WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_bc_work.XXXXXX")
trap 'rm -rf "$POS_FILE" "$WORK_DIR"' EXIT INT TERM

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?')
      show_compose_help
      exit 0
      ;;
    --compose|--multi-dockerfile|--multi-package) shift ;;
    --topology) shift 2 ;;
    --topology=*) shift ;;
    --offline|-o) IS_OFFLINE=1; shift ;;
    --online) IS_OFFLINE=0; shift ;;
    --image-strategy) IMAGE_STRATEGY="${2:-official-backing}"; shift 2 ;;
    --image-strategy=*) IMAGE_STRATEGY="${1#*=}"; shift ;;
    --reuse-official-images) IMAGE_STRATEGY='official-backing'; REUSE_EXPLICIT='1'; shift ;;
    --no-official-images|--all-custom) IMAGE_STRATEGY='all-custom'; REUSE_EXPLICIT='0'; shift ;;
    --official-components|--distro-components) OFFICIAL_CSV="${OFFICIAL_CSV:+${OFFICIAL_CSV},}${2:-}"; shift 2 ;;
    --official-components=*|--distro-components=*) OFFICIAL_CSV="${OFFICIAL_CSV:+${OFFICIAL_CSV},}${1#*=}"; shift ;;
    --custom-components|--libscript-components) CUSTOM_CSV="${CUSTOM_CSV:+${CUSTOM_CSV},}${2:-}"; shift 2 ;;
    --custom-components=*|--libscript-components=*) CUSTOM_CSV="${CUSTOM_CSV:+${CUSTOM_CSV},}${1#*=}"; shift ;;
    --variant) VARIANT_ARG="${2:-}"; shift 2 ;;
    --variant=*) VARIANT_ARG="${1#*=}"; shift ;;
    --prefer-distro|--choose-official) VARIANT_ARG='distro'; shift ;;
    --prefer-libscript) VARIANT_ARG='libscript'; shift ;;
    --docker-runtime-reuse) RUNTIME_REUSE="${2:-}"; shift 2 ;;
    --docker-runtime-reuse=*) RUNTIME_REUSE="${1#*=}"; shift ;;
    --version-policy|--os) shift 2 ;;
    --version-policy=*|--strict-variant|--no-variant-fallback|--target-distro=*|--pkg-mgr=*|--os=*) shift ;;
    --base|--base-image) BASE_IMAGE="${2:-debian:bookworm-slim}"; shift 2 ;;
    --base=*|--base-image=*) BASE_IMAGE="${1#*=}"; shift ;;
    --arch) TARGET_ARCH_ARG="${2:-x64}"; shift 2 ;;
    --arch=*) TARGET_ARCH_ARG="${1#*=}"; shift ;;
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

if [ -z "$BASE_IMAGE" ]; then
  BASE_IMAGE=$(jq -r '.docker_config.base_image // "debian:bookworm-slim"' "$SPEC_JSON")
fi
BASE_IMAGE=$(docker_normalize_base_image "$BASE_IMAGE")

if [ -z "$IMAGE_STRATEGY" ] && [ -n "$VARIANT_ARG" ]; then
  case "$VARIANT_ARG" in
    distro|distro-variant|official|official-all|system) IMAGE_STRATEGY='distro' ;;
    distro-backing|official-backing) IMAGE_STRATEGY='official-backing' ;;
    distro-runtimes|official-runtimes) IMAGE_STRATEGY='official-runtimes' ;;
    libscript|libscript-variant|libscript_native|custom|all-custom) IMAGE_STRATEGY='all-custom' ;;
  esac
fi

if [ -z "$IMAGE_STRATEGY" ]; then
  _pref_strategy=$(jq -r '.docker_config.image_strategy // ""' "$SPEC_JSON")
  _pref_reuse=$(jq -r 'if .docker_config | has("reuse_official_images") then (.docker_config.reuse_official_images | tostring) else "" end' "$SPEC_JSON")
  if [ -n "$_pref_strategy" ]; then
    IMAGE_STRATEGY="$_pref_strategy"
  elif [ "$_pref_reuse" = 'false' ]; then
    IMAGE_STRATEGY='all-custom'
  else
    IMAGE_STRATEGY='official-backing'
  fi
fi

_pref_off=$(jq -r '(.docker_config.official_components // []) | join(",")' "$SPEC_JSON")
_pref_cust=$(jq -r '(.docker_config.custom_components // []) | join(",")' "$SPEC_JSON")
[ -n "$_pref_off" ] && OFFICIAL_CSV="${OFFICIAL_CSV:+${OFFICIAL_CSV},}${_pref_off}"
[ -n "$_pref_cust" ] && CUSTOM_CSV="${CUSTOM_CSV:+${CUSTOM_CSV},}${_pref_cust}"

if [ -z "$ADD_CHECKSUM" ]; then
  ADD_CHECKSUM=$(jq -r 'if .docker_config.add_checksum == true then "1" else "0" end' "$SPEC_JSON")
fi

OCI_ARCH=$(docker_oci_arch "$TARGET_ARCH_ARG")
PLAN_JSON="${WORK_DIR}/compose_plan.json"

jq \
  --slurpfile official "${LIBSCRIPT_ROOT_DIR}/synthesis/docker/official_images.json" \
  --arg base_image "$BASE_IMAGE" \
  --arg oci_arch "$OCI_ARCH" \
  --arg is_offline "$IS_OFFLINE" \
  --arg add_checksum "$ADD_CHECKSUM" \
  --arg image_strategy "$IMAGE_STRATEGY" \
  --arg reuse_official_explicit "$REUSE_EXPLICIT" \
  --arg official_csv "$OFFICIAL_CSV" \
  --arg custom_csv "$CUSTOM_CSV" \
  --arg docker_runtime_reuse "$RUNTIME_REUSE" \
  -f "${LIBSCRIPT_ROOT_DIR}/synthesis/docker/render_compose.jq" \
  "$SPEC_JSON" > "$PLAN_JSON"

if jq -r '.dockerfiles[].content' "$PLAN_JSON" 2>/dev/null | grep -Fq '# LIBC_MISMATCH_ERROR:'; then
  jq -r '.dockerfiles[].content' "$PLAN_JSON" | grep -F '# LIBC_MISMATCH_ERROR:' >&2
  exit 65
fi

DF_TARGET_DIR="${WORK_DIR}/sidecars"
if [ -n "$OUT_DIR_PATH" ]; then
  DF_TARGET_DIR="$OUT_DIR_PATH"
  [ -z "$OUT_FILE_PATH" ] && OUT_FILE_PATH="${OUT_DIR_PATH%/}/docker-compose.yml"
elif [ -n "$OUT_FILE_PATH" ]; then
  DF_TARGET_DIR=$(dirname -- "$OUT_FILE_PATH")
fi

mkdir -p "$DF_TARGET_DIR"

_df_count=$(jq '.dockerfiles | length' "$PLAN_JSON")
_df_idx=0
while [ "$_df_idx" -lt "$_df_count" ]; do
  _df_name=$(jq -r ".dockerfiles[$_df_idx].filename" "$PLAN_JSON")
  _df_tmp="${WORK_DIR}/${_df_name}.tmp"
  jq -r ".dockerfiles[$_df_idx].content" "$PLAN_JSON" > "$_df_tmp"
  docker_write_file_idempotent "$_df_tmp" "${DF_TARGET_DIR%/}/${_df_name}"
  _df_idx=$((_df_idx + 1))
done

if [ -n "$OUT_DIR_PATH" ]; then
  docker_emit_dockerignore "$OUT_DIR_PATH"
  docker_emit_env_example "$OUT_DIR_PATH" "$SPEC_JSON"
fi

COMPOSE_TMP="${WORK_DIR}/docker-compose.yml.tmp"
jq -r '.compose_yaml' "$PLAN_JSON" > "$COMPOSE_TMP"

if [ -n "$OUT_FILE_PATH" ]; then
  docker_write_file_idempotent "$COMPOSE_TMP" "$OUT_FILE_PATH"
else
  cat "$COMPOSE_TMP"
fi
