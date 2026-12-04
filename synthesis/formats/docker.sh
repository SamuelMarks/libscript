#!/bin/sh
# ## Overview
# Dual-modality container export driver routing monolithic mega-Dockerfile and Compose topologies.
# ## Usage
# ./synthesis/formats/docker.sh [--monolithic | --compose] [--online | --offline] [OPTIONS] [args...]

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

# ## show_docker_driver_help
# Prints usage instructions and topology options for the docker format driver.
show_docker_driver_help() {
  cat << 'EOF_HELP'
Usage: libscript.sh package-as docker [OPTIONS] [<workload_or_json> | <component> [version] [url] ...]

Topology Selection:
  --monolithic, --mega-dockerfile, --single-dockerfile, --topology=monolithic
      Option (a): Synthesize everything into one self-contained mega-Dockerfile (default)
  --compose, --multi-dockerfile, --multi-package, --topology=compose
      Option (b): Synthesize multiple small Dockerfile.<service> files coordinated by docker-compose.yml

Caching, Image Reuse & Output Options:
  --online                          Emit ADD download-caching layers prior to COPY (default)
  --offline, -o                     Emit air-gapped offline configuration with zero remote fetches
  --add-checksum                    Emit BuildKit # syntax=docker/dockerfile:1 and ADD --checksum=sha256:<hex>
  --image-strategy <strategy>       official-backing (default in Compose) | all-custom | official-all
  --reuse-official-images           Reuse official upstream images (e.g. postgres, redis, mysql) in Compose
  --no-official-images, --all-custom Build custom LibScript Dockerfiles for every service in Compose
  --official-components <csv>       Force specified components to reuse official upstream OCI images
  --custom-components <csv>         Force specified components to build custom LibScript Dockerfiles
  --base, --base-image <img>        Base OCI image for custom Dockerfiles (default: debian:bookworm-slim)
  --out, --output <file>            Output Dockerfile or docker-compose.yml file path
  --out-dir <dir>                   Output directory for generated Dockerfiles, Compose file, and .dockerignore
  --help, -h                        Show this help text
EOF_HELP
}

case "${1:-}" in
  --help|-h|'/?'|'-?')
    show_docker_driver_help
    if (return 0 2>/dev/null); then return 0; else exit 0; fi
    ;;
esac

_dd_topo=''
_dd_prev=''
for _dd_arg in "$@"; do
  if [ "$_dd_prev" = '--topology' ]; then
    _dd_topo="$_dd_arg"
    _dd_prev=''
    continue
  fi
  case "$_dd_arg" in
    --topology) _dd_prev='--topology' ;;
    --topology=*) _dd_topo="${_dd_arg#*=}" ;;
    --compose|--multi-dockerfile|--multi-package) _dd_topo='compose' ;;
    --monolithic|--mega-dockerfile|--single-dockerfile) _dd_topo='monolithic' ;;
  esac
done

if [ -z "$_dd_topo" ] && [ $# -eq 1 ] && command -v jq >/dev/null 2>&1; then
  _dd_cand="$1"
  [ -d "$_dd_cand" ] && [ -f "${_dd_cand%/}/packaging.json" ] && _dd_cand="${_dd_cand%/}/packaging.json"
  if [ -f "$_dd_cand" ]; then
    _dd_pref=$(jq -r '.docker.default_topology // ""' "$_dd_cand" 2>/dev/null || printf '')
    [ -n "$_dd_pref" ] && _dd_topo="$_dd_pref"
  fi
fi

if [ "$_dd_topo" = 'compose' ]; then
  STACK='' "${LIBSCRIPT_ROOT_DIR}/synthesis/docker/build_compose.sh" "$@"
else
  STACK='' "${LIBSCRIPT_ROOT_DIR}/synthesis/docker/build_dockerfile.sh" "$@"
fi
if (return 0 2>/dev/null); then return 0; else exit 0; fi
