#!/bin/sh
# ## Overview
# Verifies Dockerfile ADD download caching, BuildKit checksums, offline cache hits, and 2x idempotency.
# ## Usage
# ./tests/test_docker_add_caching.sh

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

TEST_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_docker_add_$$"
mkdir -p "$TEST_DIR"
trap 'rm -rf "$TEST_DIR"' EXIT INT TERM

# ## assert_match
# Asserts that file ($1) contains fixed or regex pattern ($2).
assert_match() {
  if ! grep -Eq -- "$2" "$1"; then
    printf '[FAIL] %s (missing pattern: %s)\n' "$3" "$2" >&2
    exit 1
  fi
  printf '[PASS] %s\n' "$3"
}

# ## assert_no_match
# Asserts that file ($1) does not contain regex pattern ($2).
assert_no_match() {
  if grep -Eq -- "$2" "$1"; then
    printf '[FAIL] %s (unexpected pattern: %s)\n' "$3" "$2" >&2
    exit 1
  fi
  printf '[PASS] %s\n' "$3"
}

printf '=== 1. Automatic ADD Layer Caching from Catalog & Checksums (No Manual URL) ===\n'
DF_AUTO="${TEST_DIR}/Dockerfile.auto"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker --online python 3.12 redis 7.2 --out "$DF_AUTO"

assert_match "$DF_AUTO" '^ADD https://www\.python\.org/ftp/python/3\.12\.3/Python-3\.12\.3\.tgz /opt/libscript_cache/python/Python-3\.12\.3\.tgz$' 'Catalog Python 3.12 ADD synthesized automatically'
assert_match "$DF_AUTO" '^ADD https://download\.redis\.io/releases/redis-7\.2\.5\.tar\.gz /opt/libscript_cache/redis/redis-7\.2\.5\.tar\.gz$' 'Catalog Redis 7.2 ADD synthesized automatically'
assert_match "$DF_AUTO" '^RUN chmod -R a\+rX /opt/libscript_cache$' 'Cache readability chmod emitted after ADD'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$DF_AUTO" --mode online

printf '=== 2. BuildKit --add-checksum Pinning & Empty-Hash Suppression ===\n'
DF_CS="${TEST_DIR}/Dockerfile.cs"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker --online --add-checksum workloads/apps/openedx --out "$DF_CS"

assert_match "$DF_CS" '^# syntax=docker/dockerfile:1$' 'BuildKit syntax header emitted'
assert_match "$DF_CS" '^ADD --checksum=sha256:e7de3240a8bc2b1e1ba5c81bf943f06861ff494b69fda990ce2722a504c6153d https://www\.python\.org/' 'Verified SHA-256 pinned on Python ADD'
assert_match "$DF_CS" '^ADD https://cdn\.mysql\.com/' 'Placeholder empty-hash skipped cleanly on MySQL ADD'
assert_no_match "$DF_CS" 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855' 'Zero empty-file SHA-256 hashes present'
"${LIBSCRIPT_ROOT_DIR}/devtools/audit/docker_validation.sh" "$DF_CS" --mode online

printf '=== 3. Simulated ADD -> libscript_download 100%% Offline Cache Hit ===\n'
MOCK_CACHE="${TEST_DIR}/mock_cache"
mkdir -p "${MOCK_CACHE}/python"
printf 'mock-python-tarball-payload\n' > "${MOCK_CACHE}/python/Python-3.12.3.tgz"
EXTRACTED_DEST="${TEST_DIR}/fetched_python.tgz"

(
  export LIBSCRIPT_CACHE_DIR="$MOCK_CACHE"
  export LIBSCRIPT_OFFLINE=1
  export LIBSCRIPT_FORCE_OFFLINE=1
  export PACKAGE_NAME='python'
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/pkg_mgr.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "$SCRIPT_NAME"
  unset SCRIPT_NAME || true
  libscript_download 'https://www.python.org/ftp/python/3.12.3/Python-3.12.3.tgz' "$EXTRACTED_DEST" 'SKIP'
)
if [ ! -s "$EXTRACTED_DEST" ]; then
  printf '[FAIL] libscript_download did not resolve pre-populated ADD cache artifact\n' >&2
  exit 1
fi
printf '[PASS] libscript_download achieved 100%% offline cache hit from ADD target path\n'

printf '=== 4. 2x Rerun Idempotency Verification ===\n'
CK1=$(cksum "$DF_CS" | awk '{print $1 ":" $2}')
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as docker --online --add-checksum workloads/apps/openedx --out "$DF_CS"
CK2=$(cksum "$DF_CS" | awk '{print $1 ":" $2}')
if [ "$CK1" != "$CK2" ]; then
  printf '[FAIL] Non-idempotent Dockerfile output (%s != %s)\n' "$CK1" "$CK2" >&2
  exit 1
fi
printf '[PASS] 2x rerun produced identical byte-for-byte Dockerfile (%s)\n' "$CK2"
printf '=== All Docker ADD Layer-Caching Tests Passed! ===\n'
exit 0
