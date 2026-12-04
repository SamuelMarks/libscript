#!/bin/sh
# ## Overview
# Verifies official Docker Hub runtime base image reuse (`FROM node:22-bookworm-slim`, `FROM python:3.12-slim-bookworm`,
# `FROM node:22-alpine`), multi-stage `COPY --from=` libc guardrails, `--variant=distro` layers, and 2x idempotency.
# ## Usage
# ./tests/test_docker_official_base_reuse.sh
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
export LIBSCRIPT_ROOT_DIR

TEST_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_docker_base_reuse_$$"
mkdir -p "$TEST_DIR"
trap 'rm -rf "$TEST_DIR"' EXIT INT TERM

# ## assert_grep
# Asserts that file ($1) matches extended regex ($2) with label ($3).
assert_grep() {
  if ! grep -Eq -- "$2" "$1"; then
    printf '[FAIL] %s (missing pattern: %s in %s)\n' "$3" "$2" "$1" >&2
    exit 1
  fi
  printf '[PASS] %s\n' "$3"
}

# ## assert_not_grep
# Asserts that file ($1) does not match extended regex ($2) with label ($3).
assert_not_grep() {
  if grep -Eq -- "$2" "$1"; then
    printf '[FAIL] %s (unexpected pattern: %s in %s)\n' "$3" "$2" "$1" >&2
    exit 1
  fi
  printf '[PASS] %s\n' "$3"
}

printf '=== 1. Single-Runtime Official Base Images (Node Bookworm, Python Bookworm, Node Alpine) ===\n'

DF_NODE="${TEST_DIR}/Dockerfile.node22"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as dockerfile \
  --variant=distro-runtimes \
  --out "$DF_NODE" \
  nodejs 22 my_web_app 1.0.0
assert_grep "$DF_NODE" '^FROM node:22-bookworm-slim' 'Single-runtime Node 22 selects FROM node:22-bookworm-slim'
assert_not_grep "$DF_NODE" 'install nodejs' 'Redundant libscript.sh install nodejs skipped when satisfied by FROM'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$DF_NODE" --mode online

# 2x idempotency check
cp -f "$DF_NODE" "${DF_NODE}.first"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as dockerfile \
  --variant=distro-runtimes \
  --out "$DF_NODE" \
  nodejs 22 my_web_app 1.0.0
if ! cmp -s "$DF_NODE" "${DF_NODE}.first"; then
  printf '[FAIL] 2x Dockerfile generation was not byte-for-byte idempotent\n' >&2
  exit 1
fi
printf '[PASS] 2x single-runtime Dockerfile idempotency verified\n'

DF_PY="${TEST_DIR}/Dockerfile.py312"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as dockerfile \
  --variant=distro-runtimes \
  --out "$DF_PY" \
  python 3.12 my_server_api 1.2.0
assert_grep "$DF_PY" '^FROM python:3\.12-slim-bookworm' 'Single-runtime Python 3.12 selects FROM python:3.12-slim-bookworm'
assert_not_grep "$DF_PY" 'install python' 'Redundant libscript.sh install python skipped when satisfied by FROM'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$DF_PY" --mode online

DF_ALP="${TEST_DIR}/Dockerfile.node_alpine"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as dockerfile \
  --variant=distro-runtimes \
  --base=alpine \
  --out "$DF_ALP" \
  nodejs 22 my_web_app 1.0.0
assert_grep "$DF_ALP" '^FROM node:22-alpine' '--base=alpine selects FROM node:22-alpine'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$DF_ALP" --mode online

printf '=== 2. Multi-Stage COPY --from= & Libc Compatibility Guardrails ===\n'

DF_MS="${TEST_DIR}/Dockerfile.multistage"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as dockerfile \
  --variant=distro-runtimes \
  --docker-runtime-reuse=multistage \
  --out "$DF_MS" \
  python 3.12 nodejs 22 my_fullstack_app 1.0.0
assert_grep "$DF_MS" '^FROM node:22-bookworm-slim AS rt_nodejs' 'Multi-stage emits matching glibc stage FROM node:22-bookworm-slim AS rt_nodejs'
assert_grep "$DF_MS" '^FROM python:3\.12-slim-bookworm' 'Multi-stage primary stage uses FROM python:3.12-slim-bookworm'
assert_grep "$DF_MS" '^COPY --from=rt_nodejs /usr/local/bin/node /usr/local/bin/node' 'Multi-stage copies /usr/local/bin/node from matching glibc stage'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$DF_MS" --mode online

# Craft intentional musl-into-glibc COPY --from= and verify docker_validation.sh rejects it!
DF_BAD_LIBC="${TEST_DIR}/Dockerfile.bad_libc"
cat << 'EOF_BAD' > "$DF_BAD_LIBC"
FROM node:22-alpine AS rt_nodejs
FROM python:3.12-slim-bookworm
COPY --from=rt_nodejs /usr/local/bin/node /usr/local/bin/node
WORKDIR /opt/libscript
COPY . /opt/libscript
CMD ["/bin/sh"]
EOF_BAD
if "${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$DF_BAD_LIBC" --mode online >/dev/null 2>&1; then
  printf '[FAIL] docker_validation.sh failed to reject musl -> glibc multi-stage COPY --from= mismatch\n' >&2
  exit 1
fi
printf '[PASS] docker_validation.sh rejected musl -> glibc multi-stage COPY --from= mismatch\n'

printf '=== 3. In-Container --variant=distro Layers & Compose Official Runtime Base ===\n'

DF_DISTRO_DEB="${TEST_DIR}/Dockerfile.distro_deb"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as dockerfile \
  --variant=distro \
  --docker-runtime-reuse=distro-pkg \
  --out "$DF_DISTRO_DEB" \
  python 3.12 nodejs 22 redis 7.2
assert_grep "$DF_DISTRO_DEB" 'apt-get update && apt-get install -y --no-install-recommends' '--variant=distro emits cleaned apt-get install layer'
assert_grep "$DF_DISTRO_DEB" 'rm -rf /var/lib/apt/lists/\*' '--variant=distro cleans /var/lib/apt/lists/*'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$DF_DISTRO_DEB" --mode online

COMPOSE_DIR="${TEST_DIR}/compose_distro"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker_compose \
  --variant=distro \
  --out-dir "$COMPOSE_DIR" \
  postgres 16 redis 7.2 python 3.12 my_server_api 1.2.0
assert_grep "${COMPOSE_DIR}/docker-compose.yml" 'image: postgres:16-alpine' 'Compose --variant=distro reuses postgres:16-alpine'
assert_grep "${COMPOSE_DIR}/Dockerfile.my_server_api" '^FROM python:3\.12-slim-bookworm' 'Compose --variant=distro reuses FROM python:3.12-slim-bookworm in Dockerfile.my_server_api'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "${COMPOSE_DIR}/docker-compose.yml" --mode online

cp -f "${COMPOSE_DIR}/docker-compose.yml" "${TEST_DIR}/compose_distro.first"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker_compose \
  --variant=distro \
  --out-dir "$COMPOSE_DIR" \
  postgres 16 redis 7.2 python 3.12 my_server_api 1.2.0
if ! cmp -s "${COMPOSE_DIR}/docker-compose.yml" "${TEST_DIR}/compose_distro.first"; then
  printf '[FAIL] 2x Compose --variant=distro was not byte-for-byte idempotent\n' >&2
  exit 1
fi
printf '[PASS] 2x Compose --variant=distro idempotency verified\n'

printf '=== All Docker Official Base Image Reuse Tests Passed ===\n'
