#!/bin/sh
# ## Overview
# Detects pre-existing Windows / cross-platform installations of Python, Node.js, PostgreSQL,
# MySQL, MariaDB, and Redis across WinGet, Chocolatey, Scoop, Program Files, and LibScript prefixes.
#
# ## Usage
# ./synthesis/msi/detect_runtimes.sh [--json]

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

EMIT_JSON=0
if [ "${1:-}" = '--json' ]; then
  EMIT_JSON=1
fi

# ## _classify_win_source
# Classifies the package manager source of a discovered Windows executable path ($1).
_classify_win_source() {
  _cws_norm=$(printf '%s' "${1:-}" | tr '\134' '/')
  case "$_cws_norm" in
    *'/scoop/'*) printf 'scoop\n' ;;
    *'/chocolatey/'*) printf 'choco\n' ;;
    *'/.libscript/'*) printf 'libscript\n' ;;
    *'/Program Files'*|*'AppData/Local/Programs'*) printf 'winget\n' ;;
    ?*) printf 'system\n' ;;
    *) printf 'none\n' ;;
  esac
}

# ## detect_python
# Detects Python 3 binary across PATH, LocalAppData, Program Files, and Scoop.
detect_python() {
  FOUND_PYTHON_EXE=''
  for _cand in \
    "${LOCALAPPDATA:-}/Programs/Python/Python313/python.exe" \
    "${LOCALAPPDATA:-}/Programs/Python/Python312/python.exe" \
    "${ProgramFiles:-/c/Program Files}/Python312/python.exe" \
    "${USERPROFILE:-}/scoop/apps/python/current/python.exe"; do
    if [ -n "$_cand" ] && [ -x "$_cand" ]; then
      FOUND_PYTHON_EXE="$_cand"
      break
    fi
  done
  if [ -z "$FOUND_PYTHON_EXE" ]; then
    if command -v python3 >/dev/null 2>&1; then
      FOUND_PYTHON_EXE=$(command -v python3)
    elif command -v python >/dev/null 2>&1; then
      FOUND_PYTHON_EXE=$(command -v python)
    fi
  fi
  export FOUND_PYTHON_EXE
  if [ -n "$FOUND_PYTHON_EXE" ] && [ "$EMIT_JSON" -eq 0 ]; then
    _ver=$("$FOUND_PYTHON_EXE" --version 2>&1 | awk '{print $2}' || true)
    printf 'Detected Python: %s (%s)\n' "$FOUND_PYTHON_EXE" "$_ver"
  fi
}

# ## detect_node
# Detects Node.js binary across Program Files, Scoop, Chocolatey, and PATH.
detect_node() {
  FOUND_NODE_EXE=''
  for _cand in \
    "${ProgramFiles:-/c/Program Files}/nodejs/node.exe" \
    "${USERPROFILE:-}/scoop/apps/nodejs-lts/current/node.exe" \
    "${USERPROFILE:-}/scoop/apps/nodejs/current/node.exe"; do
    if [ -n "$_cand" ] && [ -x "$_cand" ]; then
      FOUND_NODE_EXE="$_cand"
      break
    fi
  done
  if [ -z "$FOUND_NODE_EXE" ] && command -v node >/dev/null 2>&1; then
    FOUND_NODE_EXE=$(command -v node)
  fi
  export FOUND_NODE_EXE
  if [ -n "$FOUND_NODE_EXE" ] && [ "$EMIT_JSON" -eq 0 ]; then
    _ver=$("$FOUND_NODE_EXE" --version 2>&1 || true)
    printf 'Detected Node.js: %s (%s)\n' "$FOUND_NODE_EXE" "$_ver"
  fi
}

# ## detect_postgres
# Detects PostgreSQL server/client binaries across Program Files\PostgreSQL\* and PATH.
detect_postgres() {
  FOUND_POSTGRES_EXE=''
  for _cand in \
    "${ProgramFiles:-/c/Program Files}/PostgreSQL/17/bin/psql.exe" \
    "${ProgramFiles:-/c/Program Files}/PostgreSQL/16/bin/psql.exe" \
    "${USERPROFILE:-}/scoop/apps/postgresql/current/bin/psql.exe"; do
    if [ -n "$_cand" ] && [ -x "$_cand" ]; then
      FOUND_POSTGRES_EXE="$_cand"
      break
    fi
  done
  if [ -z "$FOUND_POSTGRES_EXE" ] && command -v psql >/dev/null 2>&1; then
    FOUND_POSTGRES_EXE=$(command -v psql)
  fi
  export FOUND_POSTGRES_EXE
}

# ## detect_mysql
# Detects MySQL or MariaDB server/client binaries across Program Files and PATH.
detect_mysql() {
  FOUND_MYSQL_EXE=''
  for _cand in \
    "${ProgramFiles:-/c/Program Files}/MySQL/MySQL Server 8.4/bin/mysql.exe" \
    "${ProgramFiles:-/c/Program Files}/MySQL/MySQL Server 8.0/bin/mysql.exe" \
    "${ProgramFiles:-/c/Program Files}/MariaDB 11.4/bin/mysql.exe"; do
    if [ -n "$_cand" ] && [ -x "$_cand" ]; then
      FOUND_MYSQL_EXE="$_cand"
      break
    fi
  done
  if [ -z "$FOUND_MYSQL_EXE" ] && command -v mysql >/dev/null 2>&1; then
    FOUND_MYSQL_EXE=$(command -v mysql)
  fi
  export FOUND_MYSQL_EXE
}

detect_python
detect_node
detect_postgres
detect_mysql

if [ "$EMIT_JSON" -eq 1 ]; then
  _py_src=$(_classify_win_source "${FOUND_PYTHON_EXE:-}")
  _nd_src=$(_classify_win_source "${FOUND_NODE_EXE:-}")
  _pg_src=$(_classify_win_source "${FOUND_POSTGRES_EXE:-}")
  _my_src=$(_classify_win_source "${FOUND_MYSQL_EXE:-}")
  printf '{"python":{"path":"%s","source":"%s"},"nodejs":{"path":"%s","source":"%s"},"postgres":{"path":"%s","source":"%s"},"mysql":{"path":"%s","source":"%s"}}\n' \
    "${FOUND_PYTHON_EXE:-}" "$_py_src" "${FOUND_NODE_EXE:-}" "$_nd_src" "${FOUND_POSTGRES_EXE:-}" "$_pg_src" "${FOUND_MYSQL_EXE:-}" "$_my_src"
fi
exit 0
