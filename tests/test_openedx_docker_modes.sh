#!/bin/sh
# ## Overview
# Verifies Open edX CLI synthesis in both monolithic mega-Dockerfile and multi-Dockerfile Compose modes.
# ## Usage
# ./tests/test_openedx_docker_modes.sh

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

TEST_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_openedx_docker_$$"
mkdir -p "$TEST_DIR"
trap 'rm -rf "$TEST_DIR"' EXIT INT TERM

# ## assert_grep
# Asserts that file ($1) matches extended regular expression ($2).
assert_grep() {
  if ! grep -Eq -- "$2" "$1"; then
    printf '[FAIL] %s (missing pattern: %s)\n' "$3" "$2" >&2
    exit 1
  fi
  printf '[PASS] %s\n' "$3"
}

printf '=== Mode (a) Online: Open edX Single Mega-Dockerfile (--monolithic) ===\n'
MEGA_ONLINE_DIR="${TEST_DIR}/mega_online"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker \
  workloads/apps/openedx \
  --monolithic \
  --online \
  --out-dir "$MEGA_ONLINE_DIR"

MEGA_DF="${MEGA_ONLINE_DIR}/Dockerfile"
assert_grep "$MEGA_DF" '^ADD https://www\.python\.org/' 'Mega-Dockerfile caches Python runtime via ADD'
assert_grep "$MEGA_DF" '^ADD https://nodejs\.org/' 'Mega-Dockerfile caches Node.js runtime via ADD'
assert_grep "$MEGA_DF" '^ADD https://cdn\.mysql\.com/' 'Mega-Dockerfile caches MySQL datastore via ADD'
assert_grep "$MEGA_DF" '^ADD https://files\.pythonhosted\.org/' 'Mega-Dockerfile caches Python wheels via ADD'
assert_grep "$MEGA_DF" '^ADD https://github\.com/openedx/' 'Mega-Dockerfile caches edx-platform archive via ADD'
assert_grep "$MEGA_DF" '/usr/local/bin/libscript-mega-entrypoint\.sh' 'Mega-Dockerfile generates multi-daemon supervisor entrypoint'
assert_grep "$MEGA_DF" '^EXPOSE 8000 8001$' 'Mega-Dockerfile exposes LMS (8000) and Studio CMS (8001)'
assert_grep "$MEGA_DF" '^HEALTHCHECK ' 'Mega-Dockerfile configures HEALTHCHECK'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$MEGA_DF" --mode online

printf '=== Mode (a) Offline: Open edX Air-Gapped Mega-Dockerfile (--topology=monolithic --offline) ===\n'
MEGA_OFFLINE_DIR="${TEST_DIR}/mega_offline"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker \
  workloads/apps/openedx \
  --topology=monolithic \
  --offline \
  --out-dir "$MEGA_OFFLINE_DIR"

"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "${MEGA_OFFLINE_DIR}/Dockerfile" --mode offline

printf '=== Mode (b) Online: Open edX Multi-Dockerfile + docker-compose.yml (--compose) ===\n'
COMP_ONLINE_DIR="${TEST_DIR}/compose_online"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker \
  workloads/apps/openedx \
  --compose \
  --online \
  --with-caddy \
  --out-dir "$COMP_ONLINE_DIR"

COMP_YML="${COMP_ONLINE_DIR}/docker-compose.yml"
assert_grep "$COMP_YML" 'image: mysql:8\.0\.40' 'Compose reuses official MySQL image'
assert_grep "$COMP_YML" 'image: redis:7\.2\.5-alpine' 'Compose reuses official Redis Alpine image'
assert_grep "$COMP_YML" 'image: mongo:7\.0\.14' 'Compose reuses official MongoDB image'
assert_grep "$COMP_YML" 'image: getmeili/meilisearch:v1\.9\.0' 'Compose reuses official Meilisearch image'

"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$COMP_YML" \
  --mode online \
  --expect-official 'mysql,redis,mongodb,meilisearch' \
  --expect-custom 'openedx-lms,openedx-cms,openedx-workers,openedx-beat,openedx-caddy'

printf '=== Mode (b) Offline: Open edX Air-Gapped Compose (--topology=compose --offline) ===\n'
COMP_OFFLINE_DIR="${TEST_DIR}/compose_offline"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker \
  workloads/apps/openedx \
  --topology=compose \
  --offline \
  --out-dir "$COMP_OFFLINE_DIR"

"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "${COMP_OFFLINE_DIR}/docker-compose.yml" \
  --mode offline \
  --expect-custom 'mysql,redis,mongodb,meilisearch,openedx-lms,openedx-cms,openedx-workers,openedx-beat'

printf '=== 2x Rerun Idempotency Across Both Modes ===\n'
CK_MEGA_1=$(cksum "$MEGA_DF" | awk '{print $1 ":" $2}')
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker workloads/apps/openedx --monolithic --online --out-dir "$MEGA_ONLINE_DIR"
CK_MEGA_2=$(cksum "$MEGA_DF" | awk '{print $1 ":" $2}')
[ "$CK_MEGA_1" = "$CK_MEGA_2" ] || { printf '[FAIL] Mega-Dockerfile not idempotent\n' >&2; exit 1; }

CK_COMP_1=$(cksum "$COMP_YML" | awk '{print $1 ":" $2}')
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker workloads/apps/openedx --compose --online --with-caddy --out-dir "$COMP_ONLINE_DIR"
CK_COMP_2=$(cksum "$COMP_YML" | awk '{print $1 ":" $2}')
[ "$CK_COMP_1" = "$CK_COMP_2" ] || { printf '[FAIL] Compose output not idempotent\n' >&2; exit 1; }

printf '[PASS] Verified 2x byte-for-byte idempotency for both Mega-Dockerfile and Multi-Dockerfile Compose modes\n'
printf '=== All Open edX Dual-Topology Docker & Compose Tests Passed! ===\n'
exit 0
