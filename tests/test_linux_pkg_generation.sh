#!/bin/sh
# ## Overview
# End-to-end test suite for Linux `.deb`, `.rpm`, and `.apk` installer synthesis across
# Mode A (`--online`), Mode B (`--online-remote-repo`), and Air-Gapped `--offline` (4-subpackage split),
# verifying binary headers, ShellCheck on hooks, 5-point offline audit, cross-vs-native parity, and `2x` idempotency.
#
# ## Usage
# ./tests/test_linux_pkg_generation.sh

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

TEST_TMP="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_linux_pkg_gen_$$"
mkdir -p "$TEST_TMP"
trap 'rm -rf "${TEST_TMP:?}"' EXIT INT TERM

export LIBSCRIPT_FAST_SMOKE_PAYLOAD='1'

SPEC_JSON="${LIBSCRIPT_ROOT_DIR}/synthesis/linux/specs/gitea.packaging.json"
OFFLINE_MANIFEST="${LIBSCRIPT_ROOT_DIR}/synthesis/linux/specs/gitea.offline_bundle.linux.json"
VALIDATOR="${LIBSCRIPT_ROOT_DIR}/devtools/audit/linux_pkg_validation.sh"

printf '=== [1/5] Hydrating Synthetic Air-Gapped Linux Offline Cache ===\n'
CACHE_DIR="${TEST_TMP}/linux_cache"
mkdir -p "${CACHE_DIR}/artifacts"
printf 'synthetic-gitea-linux-binary\n' > "${TEST_TMP}/mock_gitea_bin"
PACKER_DIR=$("${LIBSCRIPT_ROOT_DIR}/synthesis/linux/ensure_packers.sh")
MOCK_SHA=$("${PACKER_DIR}/ls-apk-pack" --sha256 "${TEST_TMP}/mock_gitea_bin")
cat << EOF_MAN > "${TEST_TMP}/offline.linux.json"
{
  "bundle_name": "gitea-linux-test-offline",
  "version": "1.22.0",
  "target_os": "linux",
  "target_arch": "x64",
  "linux_libc": "glibc",
  "artifacts": [
    {
      "component": "gitea",
      "version": "1.22.0",
      "url": "file://${TEST_TMP}/mock_gitea_bin",
      "sha256": "${MOCK_SHA}",
      "filename": "gitea-1.22.0-linux-amd64",
      "category": "codebase"
    }
  ]
}
EOF_MAN
[ -f "$OFFLINE_MANIFEST" ] || exit 1
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/hydrate_offline_cache.sh" --manifest "${TEST_TMP}/offline.linux.json" --cache-dir "$CACHE_DIR"

printf '=== [2/5] Building & Validating Online, Remote-Repo, and 4-Way Offline Packages (.deb, .rpm, .apk) ===\n'
for _fmt in deb rpm apk; do
  _dir_on="${TEST_TMP}/${_fmt}_online"
  _dir_rm="${TEST_TMP}/${_fmt}_remote"
  _dir_of="${TEST_TMP}/${_fmt}_offline"
  mkdir -p "$_dir_on" "$_dir_rm" "$_dir_of"

  # Mode A: Online
  "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_${_fmt}.sh" "$SPEC_JSON" \
    --online --monolithic --out "${_dir_on}/gitea-online.${_fmt}" --fast-smoke
  "$VALIDATOR" "${_dir_on}/gitea-online.${_fmt}" --mode 'online' --require-guards

  # 2x Idempotency rerun
  "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_${_fmt}.sh" "$SPEC_JSON" \
    --online --monolithic --out "${_dir_on}/gitea-online.${_fmt}" --fast-smoke

  # Mode B: Online Remote-Repo Bootstrap
  "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_${_fmt}.sh" "$SPEC_JSON" \
    --online-remote-repo --repo-base-url 'https://pkgs.example.org/linux' \
    --monolithic --out "${_dir_rm}/gitea-remote.${_fmt}" --fast-smoke
  "$VALIDATOR" "${_dir_rm}/gitea-remote.${_fmt}" --mode 'remote' --require-guards

  # Mode C: Air-Gapped 4-Subpackage Offline Split + 5-Point Verification
  "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/build_${_fmt}.sh" "$SPEC_JSON" \
    --offline --cache-dir "$CACHE_DIR" --monolithic \
    --out "${_dir_of}/gitea-offline.${_fmt}" --fast-smoke
  "$VALIDATOR" "${_dir_of}/gitea-offline.${_fmt}" --mode 'offline'
  "${LIBSCRIPT_ROOT_DIR}/synthesis/linux/verify_offline_linux.sh" \
    --pkg "${_dir_of}/gitea-offline.${_fmt}" --cache-dir "$CACHE_DIR"
done

printf '=== [3/5] Verifying Unified synthesis/cli.sh build-installer & create_installer_from_json.sh ===\n'
"${LIBSCRIPT_ROOT_DIR}/synthesis/cli.sh" build-installer --format=deb "$SPEC_JSON" --monolithic --out "${TEST_TMP}/cli_gitea.deb" --fast-smoke
"$VALIDATOR" "${TEST_TMP}/cli_gitea.deb" --mode 'online' --require-guards
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/create_installer_from_json.sh" --config "$SPEC_JSON" --format 'rpm' --monolithic --out "${TEST_TMP}/json_gitea.rpm" --fast-smoke
"$VALIDATOR" "${TEST_TMP}/json_gitea.rpm" --mode 'online' --require-guards

printf '=== [4/5] Verifying Cross-OS vs Native Parity Harness ===\n'
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/compare_cross_native_linux_pkg.sh" "$SPEC_JSON" --format 'all'

printf '=== [5/5] Verifying Legacy --emit-script Opt-In Backwards Compatibility ===\n'
for _fmt in deb rpm apk; do
  _emitted=$("${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as "$_fmt" --emit-script --app-name 'LegacyCheck' redis 7.2)
  case "$_emitted" in
    '#!/bin/sh'*) ;;
    *)
      printf '[FAIL] --emit-script for %s did not emit a POSIX shell script\n' "$_fmt" >&2
      exit 1
      ;;
  esac
done

printf '[PASS] All Linux .deb, .rpm, and .apk generation, validation, and offline checks succeeded!\n'
