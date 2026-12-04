#!/bin/sh
# ## Overview
# Verifies official upstream image reuse, runtime folding, and custom Dockerfiles in docker-compose.yml.
# ## Usage
# ./tests/test_docker_compose_official_reuse.sh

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
    if (return 0 2>/dev/null); then return 0; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

TEST_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_compose_reuse_$$"
mkdir -p "$TEST_DIR"
trap 'rm -rf "$TEST_DIR"' EXIT INT TERM

# ## assert_file_exists
# Asserts that file ($1) exists on disk.
assert_file_exists() {
  if [ ! -f "$1" ]; then
    printf '[FAIL] Expected file missing: %s (%s)\n' "$1" "$2" >&2
    exit 1
  fi
  printf '[PASS] Exists: %s\n' "$2"
}

# ## assert_file_absent
# Asserts that file ($1) does not exist on disk.
assert_file_absent() {
  if [ -e "$1" ]; then
    printf '[FAIL] Unexpected file present: %s (%s)\n' "$1" "$2" >&2
    exit 1
  fi
  printf '[PASS] Absent as expected: %s\n' "$2"
}

# ## assert_grep
# Asserts that file ($1) matches extended regex ($2).
assert_grep() {
  if ! grep -Eq -- "$2" "$1"; then
    printf '[FAIL] %s (missing pattern: %s)\n' "$3" "$2" >&2
    exit 1
  fi
  printf '[PASS] %s\n' "$3"
}

printf '=== 1. CLI Mixed Stack: Official Postgres & Redis + Folded Python + Custom App & Nginx ===\n'
DIR_CLI="${TEST_DIR}/cli_stack"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker_compose \
  --out-dir "$DIR_CLI" \
  redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16

COMPOSE_CLI="${DIR_CLI}/docker-compose.yml"
assert_file_exists "$COMPOSE_CLI" 'docker-compose.yml generated'
assert_file_exists "${DIR_CLI}/Dockerfile.my_server_api" 'Custom Dockerfile.my_server_api generated'
assert_file_exists "${DIR_CLI}/Dockerfile.nginx" 'Custom Dockerfile.nginx generated'
assert_file_absent "${DIR_CLI}/Dockerfile.postgres" 'No redundant Dockerfile.postgres when reusing official image'
assert_file_absent "${DIR_CLI}/Dockerfile.redis" 'No redundant Dockerfile.redis when reusing official image'
assert_file_absent "${DIR_CLI}/Dockerfile.python" 'No dead standalone Dockerfile.python container'

assert_grep "$COMPOSE_CLI" 'image: postgres:16-alpine' 'Official postgres:16-alpine image reused'
assert_grep "$COMPOSE_CLI" 'image: redis:7\.2-alpine' 'Official redis:7.2-alpine image reused'
assert_grep "$COMPOSE_CLI" 'POSTGRES_HOST=postgres' 'POSTGRES_HOST injected into custom app service'
assert_grep "$COMPOSE_CLI" 'DATABASE_URL=postgresql://' 'DATABASE_URL injected into custom app service'
assert_grep "${DIR_CLI}/Dockerfile.my_server_api" '^ADD https://www\.python\.org/ftp/python/3\.12\.3/Python-3\.12\.3\.tgz' 'Python 3.12 folded with ADD caching inside Dockerfile.my_server_api'

"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$COMPOSE_CLI" \
  --mode online \
  --expect-official 'postgres,redis' \
  --expect-custom 'my_server_api,nginx'

printf '=== 2. Declarative packaging.json Stack (my_server_api_stack.packaging.json) ===\n'
DIR_PKG="${TEST_DIR}/pkg_stack"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker \
  --compose \
  --out-dir "$DIR_PKG" \
  "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/specs/my_server_api_stack.packaging.json"

"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "${DIR_PKG}/docker-compose.yml" \
  --mode online \
  --expect-official 'postgres,redis' \
  --expect-custom 'my_server_api,nginx'

printf '=== 3. Per-Component --custom-components=postgres & --no-official-images Overrides ===\n'
DIR_CUST_PG="${TEST_DIR}/custom_pg"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker_compose \
  --out-dir "$DIR_CUST_PG" \
  --custom-components=postgres \
  redis 7.2 my_server_api 1.2.0 postgres 16

assert_file_exists "${DIR_CUST_PG}/Dockerfile.postgres" 'Dockerfile.postgres generated when --custom-components=postgres passed'
assert_file_absent "${DIR_CUST_PG}/Dockerfile.redis" 'Redis still reuses official image'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "${DIR_CUST_PG}/docker-compose.yml" \
  --mode online \
  --expect-official 'redis' \
  --expect-custom 'postgres,my_server_api'

DIR_ALL_CUST="${TEST_DIR}/all_custom"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker_compose \
  --out-dir "$DIR_ALL_CUST" \
  --no-official-images \
  redis 7.2 postgres 16

assert_file_exists "${DIR_ALL_CUST}/Dockerfile.postgres" 'Dockerfile.postgres generated under --no-official-images'
assert_file_exists "${DIR_ALL_CUST}/Dockerfile.redis" 'Dockerfile.redis generated under --no-official-images'

printf '=== 4. 2x Rerun Idempotency Verification ===\n'
CK1=$(cksum "$COMPOSE_CLI" | awk '{print $1 ":" $2}')
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker_compose \
  --out-dir "$DIR_CLI" \
  redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16
CK2=$(cksum "$COMPOSE_CLI" | awk '{print $1 ":" $2}')
if [ "$CK1" != "$CK2" ]; then
  printf '[FAIL] Non-idempotent docker-compose.yml output (%s != %s)\n' "$CK1" "$CK2" >&2
  exit 1
fi
printf '[PASS] 2x rerun produced identical byte-for-byte docker-compose.yml (%s)\n' "$CK2"
printf '=== All Docker Compose Official Reuse & Hybrid Stack Tests Passed! ===\n'
exit 0
