#!/bin/sh
# ## Overview
# Probes macOS system frameworks, Homebrew prefixes (/opt/homebrew, /usr/local, including keg-only @versioned series),
# MacPorts prefixes (/opt/local), /Library/LibScript, ~/.libscript, pkgutil receipts, and PATH for existing runtimes and services.
# ## Usage
# ./synthesis/macos/detect_runtimes.sh [--json] [--runtime <name>]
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
    printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

JSON_MODE=0
FILTER_RT=''

# ## show_help
# Displays CLI options for macOS runtime and Homebrew/MacPorts detection.
show_help() {
  printf 'Usage: %s [--json] [--runtime <python|nodejs|go|rust|mysql|mariadb|postgres|redis|valkey|mongodb|meilisearch|rabbitmq|memcached|nginx|caddy|httpd>]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --json) JSON_MODE=1; shift ;;
    --runtime) FILTER_RT="$2"; shift 2 ;;
    --runtime=*) FILTER_RT="${1#*=}"; shift ;;
    *) FILTER_RT="$1"; shift ;;
  esac
done

# ## classify_source
# Classifies a discovered binary path ($1) into libscript, brew, port, or system.
classify_source() {
  case "${1:-}" in
    '') printf '%s\n' 'none' ;;
    /Library/LibScript/*|*/.libscript/*) printf '%s\n' 'libscript' ;;
    /opt/homebrew/*|/usr/local/Cellar/*|/usr/local/opt/*) printf '%s\n' 'brew' ;;
    /opt/local/*) printf '%s\n' 'port' ;;
    /usr/local/bin/*)
      if [ -d '/usr/local/Homebrew' ]; then
        printf '%s\n' 'brew'
      else
        printf '%s\n' 'system'
      fi
      ;;
    *) printf '%s\n' 'system' ;;
  esac
}

# ## probe_keg_and_ports
# Searches Homebrew keg-only opt prefixes and MacPorts versioned libexec/lib directories for runtime $1 binary $2.
probe_keg_and_ports() {
  _pk_rt="$1"
  _pk_bin="$2"
  _pk_formulae="$_pk_rt"
  case "$_pk_rt" in
    nodejs) _pk_formulae='node@22 node@20 node@18 node' ;;
    python) _pk_formulae='python@3.13 python@3.12 python@3.11 python' ;;
    go) _pk_formulae='go@1.23 go@1.22 go' ;;
    postgres) _pk_formulae='postgresql@17 postgresql@16 postgresql@15 libpq' ;;
    mysql) _pk_formulae='mysql@8.4 mysql@8.0 mysql' ;;
    mariadb) _pk_formulae='mariadb@11.4 mariadb@10.11 mariadb' ;;
  esac
  for _pk_f in $_pk_formulae; do
    for _pk_pfx in '/opt/homebrew/opt' '/usr/local/opt'; do
      if [ -x "${_pk_pfx}/${_pk_f}/bin/${_pk_bin}" ]; then
        printf '%s\n' "${_pk_pfx}/${_pk_f}/bin/${_pk_bin}"
        return 0
      fi
      if [ -x "${_pk_pfx}/${_pk_f}/sbin/${_pk_bin}" ]; then
        printf '%s\n' "${_pk_pfx}/${_pk_f}/sbin/${_pk_bin}"
        return 0
      fi
    done
  done
  set +f
  for _pk_mp in \
    "/opt/local/bin/${_pk_bin}" \
    "/opt/local/sbin/${_pk_bin}" \
    /opt/local/lib/postgresql*/bin/"${_pk_bin}" \
    /opt/local/lib/mysql*/bin/"${_pk_bin}" \
    /opt/local/lib/mariadb*/bin/"${_pk_bin}"; do
    if [ -x "$_pk_mp" ]; then
      set -f
      printf '%s\n' "$_pk_mp"
      return 0
    fi
  done
  set -f
  return 1
}

# ## probe_one
# Searches macOS LibScript, Homebrew, MacPorts, and system prefixes for binary $2 belonging to runtime $1.
probe_one() {
  _rt="$1"
  _bin="$2"
  if [ -n "$FILTER_RT" ] && [ "$FILTER_RT" != "$_rt" ]; then
    return 0
  fi

  _found=''
  if [ "${LIBSCRIPT_PREFER_DISTRO_DETECT:-0}" = '1' ]; then
    _found=$(probe_keg_and_ports "$_rt" "$_bin" || true)
  fi
  if [ -z "$_found" ]; then
    for _cand in \
      "/Library/LibScript/${_rt}/bin/${_bin}" \
      "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/${_rt}/default/bin/${_bin}" \
      "/opt/homebrew/bin/${_bin}" \
      "/opt/homebrew/sbin/${_bin}" \
      "/usr/local/bin/${_bin}" \
      "/usr/local/sbin/${_bin}" \
      "/opt/local/bin/${_bin}" \
      "/opt/local/sbin/${_bin}" \
      "/Library/Frameworks/Python.framework/Versions/Current/bin/${_bin}" \
      "/usr/bin/${_bin}"; do
      if [ -x "$_cand" ]; then
        _found="$_cand"
        break
      fi
    done
  fi
  if [ -z "$_found" ]; then
    _found=$(probe_keg_and_ports "$_rt" "$_bin" || true)
  fi
  if [ -z "$_found" ] && command -v "$_bin" >/dev/null 2>&1; then
    _found=$(command -v "$_bin")
  fi

  _status='missing'
  [ -n "$_found" ] && _status='found'
  _src=$(classify_source "$_found")
  if [ "$JSON_MODE" -eq 1 ]; then
    printf '{"runtime":"%s","status":"%s","source":"%s","path":"%s"}\n' "$_rt" "$_status" "$_src" "$_found"
  else
    printf '%s\t%s\t%s\t%s\n' "$_rt" "$_status" "${_found:-none}" "$_src"
  fi
}

# ## probe_all_runtimes
# Runs probe_one across all primary macOS runtimes, datastores, caches, brokers, and web servers.
probe_all_runtimes() {
  probe_one 'python' 'python3'
  probe_one 'nodejs' 'node'
  probe_one 'go' 'go'
  probe_one 'rust' 'rustc'
  probe_one 'mysql' 'mysqld'
  probe_one 'mariadb' 'mariadbd'
  probe_one 'postgres' 'postgres'
  probe_one 'redis' 'redis-server'
  probe_one 'valkey' 'valkey-server'
  probe_one 'mongodb' 'mongod'
  probe_one 'meilisearch' 'meilisearch'
  probe_one 'rabbitmq' 'rabbitmq-server'
  probe_one 'memcached' 'memcached'
  probe_one 'nginx' 'nginx'
  probe_one 'caddy' 'caddy'
  probe_one 'httpd' 'httpd'
}

if [ "$JSON_MODE" -eq 1 ]; then
  TMP_ND="$(mktemp "${TMPDIR:-/tmp}/ls_det_rt.XXXXXX")"
  trap 'rm -f "$TMP_ND"' EXIT INT TERM
  probe_all_runtimes > "$TMP_ND"
  if command -v jq >/dev/null 2>&1; then
    jq -s '.' "$TMP_ND"
  else
    cat "$TMP_ND"
  fi
else
  probe_all_runtimes
fi
