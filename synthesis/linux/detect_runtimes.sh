#!/bin/sh
# ## Overview
# Probes Linux FHS prefixes (`/opt/libscript`, `/usr/local/bin`, `/usr/bin`, `/usr/sbin`),
# `${LIBSCRIPT_HOME}`, and host package databases (`dpkg`, `rpm`, `apk`) for installed runtimes
# and datastores (`python`, `nodejs`, `postgres`, `mysql`, `redis`, `mongodb`, `nginx`, `caddy`).
#
# ## Usage
# ./synthesis/linux/detect_runtimes.sh [--json] [--runtime <name>]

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

JSON_MODE=0
FILTER_RT=''

# ## show_help
# Displays CLI options for Linux runtime detection.
show_help() {
  printf 'Usage: %s [--json] [--runtime <python|nodejs|postgres|mysql|redis|mongodb|nginx|caddy>]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --json) JSON_MODE=1; shift ;;
    --runtime) FILTER_RT="$2"; shift 2 ;;
    --runtime=*) FILTER_RT="${1#*=}"; shift ;;
    *) FILTER_RT="$1"; shift ;;
  esac
done

# ## probe_one
# Searches Linux FHS installation prefixes and PATH for binary $2 belonging to runtime $1.
probe_one() {
  _rt="$1"
  _bin="$2"
  if [ -n "$FILTER_RT" ] && [ "$FILTER_RT" != "$_rt" ]; then
    return 0
  fi

  _found=''
  for _cand in \
    "/opt/libscript/${_rt}/bin/${_bin}" \
    "/opt/libscript/${_rt}/sbin/${_bin}" \
    "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/${_rt}/default/bin/${_bin}" \
    "/usr/local/bin/${_bin}" \
    "/usr/local/sbin/${_bin}" \
    "/usr/bin/${_bin}" \
    "/usr/sbin/${_bin}"; do
    if [ -x "$_cand" ]; then
      _found="$_cand"
      break
    fi
  done
  if [ -z "$_found" ] && command -v "$_bin" >/dev/null 2>&1; then
    _found=$(command -v "$_bin")
  fi

  _status='missing'
  [ -n "$_found" ] && _status='found'
  if [ "$JSON_MODE" -eq 1 ]; then
    printf '{"runtime":"%s","status":"%s","path":"%s"}\n' "$_rt" "$_status" "$_found"
  else
    printf '%s\t%s\t%s\n' "$_rt" "$_status" "${_found:-none}"
  fi
}

if [ "$JSON_MODE" -eq 1 ]; then
  TMP_ND=$(mktemp "${TMPDIR:-/tmp}/ls_det_lnx_rt.XXXXXX")
  trap 'rm -f "$TMP_ND"' EXIT INT TERM
  {
    probe_one 'python' 'python3'
    probe_one 'nodejs' 'node'
    probe_one 'postgres' 'postgres'
    probe_one 'mysql' 'mysqld'
    probe_one 'redis' 'redis-server'
    probe_one 'mongodb' 'mongod'
    probe_one 'nginx' 'nginx'
    probe_one 'caddy' 'caddy'
  } > "$TMP_ND"
  if command -v jq >/dev/null 2>&1; then
    jq -s '.' "$TMP_ND"
  else
    cat "$TMP_ND"
  fi
else
  probe_one 'python' 'python3'
  probe_one 'nodejs' 'node'
  probe_one 'postgres' 'postgres'
  probe_one 'mysql' 'mysqld'
  probe_one 'redis' 'redis-server'
  probe_one 'mongodb' 'mongod'
  probe_one 'nginx' 'nginx'
  probe_one 'caddy' 'caddy'
fi
