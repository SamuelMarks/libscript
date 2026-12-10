#!/bin/sh
# ## Overview
# Regression suite verifying standards audit remediations: pure-POSIX URL parsing,
# dangling SCRIPT_NAME elimination in status.sh, caller THIS_FILE/SCRIPT_DIR preservation
# when sourcing env.sh and T0 git.sh, 2x directory symlink idempotency, and hook/tier invariants.
#
# ## Usage
# ./tests/test_standards_remediation.sh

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

TEST_TMP=$(mktemp -d "${TMPDIR:-/tmp}/ls_remediation_test.XXXXXX")
trap 'rm -rf "${TEST_TMP}"' EXIT HUP INT TERM

# ## assert_eq
# Asserts that two string values are equal, exiting with code 1 on mismatch.
assert_eq() {
  if [ "$1" != "$2" ]; then
    printf '[FAIL] %s: expected "%s", got "%s"\n' "${3:-assert_eq}" "$1" "$2" >&2
    exit 1
  fi
}

printf '==> [1/5] Testing pure-POSIX engine/common/url_parser.sh under /bin/sh -feu...\n'
_orig_this="${THIS_FILE}"
_orig_dir="${SCRIPT_DIR}"
_orig_path="${PATH}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/url_parser.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
assert_eq "${_orig_this}" "${THIS_FILE}" "url_parser preserves THIS_FILE"
assert_eq "${_orig_dir}" "${SCRIPT_DIR}" "url_parser preserves SCRIPT_DIR"
protocol=''; user=''; pass=''; host=''; port=''; path=''; repo=''; branch=''
libscript_url_parser 'https://alice:s3cr3t@example.org:8443/org/repo.git' >/dev/null
assert_eq 'https://' "${protocol}" "url_parser protocol"
assert_eq 'alice' "${user}" "url_parser user"
assert_eq 's3cr3t' "${pass}" "url_parser pass"
assert_eq 'example.org' "${host}" "url_parser host"
assert_eq '8443' "${port}" "url_parser port"
assert_eq 'org/repo.git' "${path}" "url_parser path"
git_args_from_url 'https://github.com/SamuelMarks/libscript.git' 'master' >/dev/null
assert_eq 'https://github.com/SamuelMarks/libscript.git' "${repo}" "git_args_from_url repo"
assert_eq 'master' "${branch}" "git_args_from_url branch"

printf '==> [2/5] Testing _lib/*/*/env.sh & engine/common/git.sh caller context preservation...\n'
for _s_target in "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/bun-pm/env.sh" "${LIBSCRIPT_ROOT_DIR}/engine/common/git.sh"; do
  SCRIPT_NAME="${_s_target}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  assert_eq "${_orig_this}" "${THIS_FILE}" "sourced ${_s_target} preserves THIS_FILE"
  assert_eq "${_orig_dir}" "${SCRIPT_DIR}" "sourced ${_s_target} preserves SCRIPT_DIR"
  assert_eq "" "${SCRIPT_NAME-}" "sourced ${_s_target} unsets SCRIPT_NAME"
done
PATH="${_orig_path}"
export PATH

printf '==> [3/5] Testing status.sh execution under strict /bin/sh without unbound SCRIPT_NAME crash...\n'
for _st in "${LIBSCRIPT_ROOT_DIR}/_lib/caches/redis/status.sh" "${LIBSCRIPT_ROOT_DIR}/_lib/web-servers/nginx/status.sh"; do
  _st_err="${TEST_TMP}/status_err.txt"
  STACK='' /bin/sh "${_st}" >/dev/null 2>"${_st_err}" || true
  if grep -q 'SCRIPT_NAME: parameter not set' "${_st_err}" 2>/dev/null || grep -q 'unbound variable' "${_st_err}" 2>/dev/null; then
    printf '[FAIL] %s crashed with unbound SCRIPT_NAME: %s\n' "${_st}" "$(cat "${_st_err}")" >&2
    exit 1
  fi
done

printf '==> [4/5] Testing 2x directory symlink idempotency via versioning.sh...\n'
export LIBSCRIPT_HOME="${TEST_TMP}/home"
mkdir -p "${LIBSCRIPT_HOME}/demo/1.0.0/bin" "${LIBSCRIPT_HOME}/demo/2.0.0/bin"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/versioning.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
libscript_symlink_alias 'demo' 'latest' '1.0.0'
libscript_symlink_alias 'demo' 'latest' '1.0.0'
libscript_symlink_alias 'demo' 'latest' '2.0.0'
if [ -e "${LIBSCRIPT_HOME}/demo/1.0.0/1.0.0" ] || [ -e "${LIBSCRIPT_HOME}/demo/1.0.0/2.0.0" ] || [ -e "${LIBSCRIPT_HOME}/demo/2.0.0/2.0.0" ]; then
  printf '[FAIL] Nested symlink created inside target directory on repeated alias update!\n' >&2
  exit 1
fi

printf '==> [5/7] Testing catalog.sh --clean-base and Git core.hooksPath...\n'
_cb_out=$(STACK='' /bin/sh "${LIBSCRIPT_ROOT_DIR}/_lib/package-managers/msi-rs/preloader/catalog.sh" --clean-base 2>/dev/null)
assert_eq '[]' "${_cb_out}" "catalog.sh --clean-base"
_hooks_path=$(git -C "${LIBSCRIPT_ROOT_DIR}" config --local --get core.hooksPath || true)
assert_eq '.githooks' "${_hooks_path}" "git core.hooksPath configured to .githooks"

printf '==> [6/7] Testing repeat [STOP] shared library sourcing preserves THIS_FILE & SCRIPT_DIR...\n'
for _s_lib in "${LIBSCRIPT_ROOT_DIR}/engine/common/semver.sh" "${LIBSCRIPT_ROOT_DIR}/engine/common/env_printer.sh" "${LIBSCRIPT_ROOT_DIR}/engine/common/dos_83.sh"; do
  SCRIPT_NAME="${_s_lib}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  assert_eq "${_orig_this}" "${THIS_FILE}" "1st source of ${_s_lib} preserves THIS_FILE"
  assert_eq "${_orig_dir}" "${SCRIPT_DIR}" "1st source of ${_s_lib} preserves SCRIPT_DIR"
  # Force a [STOP] hit by pre-populating STACK and sourcing again
  _saved_st="${STACK}"
  export STACK="${STACK}${_s_lib}:"
  SCRIPT_NAME="${_s_lib}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  export STACK="${_saved_st}"
  assert_eq "${_orig_this}" "${THIS_FILE}" "[STOP] repeat source of ${_s_lib} preserves THIS_FILE"
  assert_eq "${_orig_dir}" "${SCRIPT_DIR}" "[STOP] repeat source of ${_s_lib} preserves SCRIPT_DIR"
done

printf '==> [7/10] Testing SET_F_NOGLOB, compound BAN_EVAL, and audit_stacks --strict...\n'
_bad_sh="${TEST_TMP}/bad_noglob.sh"
cat <<'EOF_BAD' > "${_bad_sh}"
#!/bin/sh
# ## Overview
# Synthetic test fixture verifying SET_F_NOGLOB and compound BAN_EVAL detection.
# ## Usage
# ./bad_noglob.sh
set -feu
if [ "${SCRIPT_NAME-}" ]; then THIS_FILE="${SCRIPT_NAME}"; else THIS_FILE="${0}"; fi
case "${STACK+x}" in *':'"${THIS_FILE}"':'*) exit 0 ;; esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=${SCRIPT_DIR}}"
for f in "${SCRIPT_DIR}"/*; do
  printf '%s\n' "$f"
done
true && eval 'printf ok'
EOF_BAD
printf '@echo off\r\n' > "${TEST_TMP}/bad_noglob.cmd"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_posix.sh" "${_bad_sh}" >/dev/null 2>&1; then
  printf '[FAIL] audit_posix.sh failed to reject unquoted glob under set -f!\n' >&2
  exit 1
fi
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_standards.sh" "${_bad_sh}" >/dev/null 2>&1; then
  printf '[FAIL] audit_standards.sh failed to reject compound && eval!\n' >&2
  exit 1
fi
STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_stacks.sh" --strict >/dev/null

printf '==> [8/10] Testing 2x sourcing preservation across infrastructure, workloads, synthesis, docker, and helper scripts...\n'
for _ext_src in \
  'infrastructure/providers/aws/env.sh' \
  'workloads/apps/wordpress/env.sh' \
  'synthesis/distro/bento/env.sh' \
  'synthesis/distro/dos/env.sh' \
  'engine/common/_noop/env.sh' \
  'docker/conf_no_all.env.sh' \
  'engine/common/service_install.sh' \
  'engine/common/elf_verneed_patch.sh' \
  'vagrant/_common/dos_ctest_common.sh' \
  'experiments/_common/guest_capture_agent.sh'; do
  _saved_st="${STACK}"
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_ext_src}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}" >/dev/null 2>&1
  assert_eq "${_orig_this}" "${THIS_FILE}" "1st source of ${_ext_src} preserves THIS_FILE"
  assert_eq "${_orig_dir}" "${SCRIPT_DIR}" "1st source of ${_ext_src} preserves SCRIPT_DIR"
  assert_eq '' "${SCRIPT_NAME-}" "1st source of ${_ext_src} unsets SCRIPT_NAME"
  export STACK=":${LIBSCRIPT_ROOT_DIR}/${_ext_src}:"
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/${_ext_src}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}" >/dev/null 2>&1
  export STACK="${_saved_st}"
  assert_eq "${_orig_this}" "${THIS_FILE}" "2nd [STOP] source of ${_ext_src} preserves THIS_FILE"
  assert_eq "${_orig_dir}" "${SCRIPT_DIR}" "2nd [STOP] source of ${_ext_src} preserves SCRIPT_DIR"
  assert_eq '' "${SCRIPT_NAME-}" "2nd [STOP] source of ${_ext_src} unsets SCRIPT_NAME"
done

printf '==> [9/10] Testing docker/create_docker_builder.sh 2x idempotency and .cmd companion generation...\n'
_dk_tmp="${TEST_TMP}/dk_gen"
mkdir -p "${_dk_tmp}/docker"
cp "${LIBSCRIPT_ROOT_DIR}/docker/base.alpine.Dockerfile" "${_dk_tmp}/docker/base.alpine.Dockerfile"
STACK='' "${LIBSCRIPT_ROOT_DIR}/docker/create_docker_builder.sh" -i "${_dk_tmp}" >/dev/null
_dk_hash1=$(cksum "${_dk_tmp}/docker_builder.sh" "${_dk_tmp}/docker_builder_parallel.sh" "${_dk_tmp}/docker_builder.cmd" "${_dk_tmp}/docker_builder_parallel.cmd")
STACK='' "${LIBSCRIPT_ROOT_DIR}/docker/create_docker_builder.sh" -i "${_dk_tmp}" >/dev/null
_dk_hash2=$(cksum "${_dk_tmp}/docker_builder.sh" "${_dk_tmp}/docker_builder_parallel.sh" "${_dk_tmp}/docker_builder.cmd" "${_dk_tmp}/docker_builder_parallel.cmd")
assert_eq "${_dk_hash1}" "${_dk_hash2}" "docker/create_docker_builder.sh is strictly 2x idempotent and emits parallel .cmd companion"

printf '==> [10/10] Testing static linter rejection of EMPTY_BATCH_BLOCK, heredoc Python, test ==, and ps -q...\n'
_bad_cmd="${TEST_TMP}/bad_empty_block.cmd"
printf '@echo off\r\n:: # bad_empty_block.cmd\r\n:: ## Overview\r\n:: Synthetic fixture.\r\n:: ## Usage\r\n:: bad_empty_block.cmd\r\nsetlocal EnableDelayedExpansion\r\nset "THIS_FILE=%%~f0"\r\nif defined STACK (\r\n  echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1\r\n  if not errorlevel 1 exit /b 0\r\n)\r\nset "LIBSCRIPT_ROOT_DIR=."\r\nif not defined LIBSCRIPT_ROOT_DIR (\r\n)\r\nexit /b 0\r\n' > "${_bad_cmd}"
printf '#!/bin/sh\n' > "${TEST_TMP}/bad_empty_block.sh"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_standards.sh" "${_bad_cmd}" 2>&1 | grep -q 'EMPTY_BATCH_BLOCK'; then
  :
else
  printf '[FAIL] audit_standards.sh failed to detect EMPTY_BATCH_BLOCK!\n' >&2
  exit 1
fi
_bad_posix="${TEST_TMP}/bad_bashism.sh"
cat <<'EOF_BP' > "${_bad_posix}"
#!/bin/sh
# ## Overview
# Synthetic fixture verifying test == and ps -q rejection.
# ## Usage
# ./bad_bashism.sh
set -feu
if [ "${SCRIPT_NAME-}" ]; then THIS_FILE="${SCRIPT_NAME}"; else THIS_FILE="${0}"; fi
case "${STACK+x}" in *':'"${THIS_FILE}"':'*) exit 0 ;; esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=${SCRIPT_DIR}}"
if [ "$THIS_FILE" == "foo" ]; then
  ps -q 1 -o comm=
fi
EOF_BP
printf '@echo off\r\n' > "${TEST_TMP}/bad_bashism.cmd"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_posix.sh" "${_bad_posix}" >/dev/null 2>&1; then
  printf '[FAIL] audit_posix.sh failed to reject [ == ] and ps -q!\n' >&2
  exit 1
fi

_bad_dash_ret="${TEST_TMP}/bad_dash_ret.sh"
cat <<'EOF_DR' > "${_bad_dash_ret}"
#!/bin/sh
# ## Overview
# Synthetic fixture verifying DASH_UNSAFE_RETURN_PROBE rejection.
# ## Usage
# ./bad_dash_ret.sh
set -feu
if [ "${SCRIPT_NAME-}" ]; then THIS_FILE="${SCRIPT_NAME}"; elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"
else THIS_FILE="${0}"; fi
case "${STACK+x}" in *':'"${THIS_FILE}"':'*) if (return 0 2>/dev/null); then return; else exit 0; fi ;; esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=${SCRIPT_DIR}}"
if ! (return 0 2>/dev/null); then
  printf 'cli\n'
fi
EOF_DR
printf '@echo off\r\n' > "${TEST_TMP}/bad_dash_ret.cmd"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_standards.sh" "${_bad_dash_ret}" 2>&1 | grep -q 'DASH_UNSAFE_RETURN_PROBE'; then
  :
else
  printf '[FAIL] audit_standards.sh failed to detect DASH_UNSAFE_RETURN_PROBE!\n' >&2
  exit 1
fi

_d83_out=$(LIBSCRIPT_DOS_83=1 STACK='' "${LIBSCRIPT_ROOT_DIR}/engine/common/dos_83.sh" comp win-cmd-rs)
assert_eq 'WINCMDRS' "${_d83_out}" 'dos_83.sh direct CLI execution works under POSIX /bin/sh and dash'

_tier_fix="${TEST_TMP}/tier_root"
mkdir -p "${_tier_fix}/_lib/languages/foo" "${_tier_fix}/engine/solver"
printf '{\n  "name": "foo",\n  "tier": "T1",\n  "capabilities": ["userland-package"]\n}\n' > "${_tier_fix}/_lib/languages/foo/manifest.json"
# shellcheck disable=SC2016
printf '$Bar = Join-Path $Root "_lib\\languages\\bar\\setup.ps1"\n' > "${_tier_fix}/_lib/languages/foo/setup.ps1"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_tiers.sh" --root "${_tier_fix}" 2>&1 | grep -q 'LIB_ATOMIC_PURITY'; then
  :
else
  printf '[FAIL] audit_tiers.sh failed to detect lateral _lib reference in .ps1 script!\n' >&2
  exit 1
fi

rm -f "${_tier_fix}/_lib/languages/foo/setup.ps1"
printf '#!/bin/sh\n  fusermount -u /mnt/x\n' > "${_tier_fix}/_lib/languages/foo/cli.sh"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_tiers.sh" --root "${_tier_fix}" 2>&1 | grep -q 'LIB_ATOMIC_PURITY'; then
  :
else
  printf '[FAIL] audit_tiers.sh failed to detect T1 cli.sh fusermount primitive!\n' >&2
  exit 1
fi

rm -f "${_tier_fix}/_lib/languages/foo/cli.sh"
_leg_seg='orchestration'
printf '"_lib/%s/mirage"\n' "${_leg_seg}" > "${_tier_fix}/engine/solver/bad.jq"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_tiers.sh" --root "${_tier_fix}" 2>&1 | grep -q 'NO_LEGACY_ALIASES'; then
  :
else
  printf '[FAIL] audit_tiers.sh failed to detect stale legacy %s path in .jq file!\n' "${_leg_seg}" >&2
  exit 1
fi
rm -f "${_tier_fix}/engine/solver/bad.jq"
mkdir -p "${_tier_fix}/tests"
printf '#!/bin/sh\nprintf "%s\\n" "_lib/%s/packagers"\n' '%s' "${_leg_seg}" > "${_tier_fix}/tests/bad_test.sh"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_tiers.sh" --root "${_tier_fix}" 2>&1 | grep -q 'NO_LEGACY_ALIASES'; then
  :
else
  printf '[FAIL] audit_tiers.sh --all failed to detect stale legacy %s path under tests/!\n' "${_leg_seg}" >&2
  exit 1
fi

_bad_clob="${TEST_TMP}/bad_clob_sn.sh"
cat <<'EOF_CSN' > "${_bad_clob}"
#!/bin/sh
# ## Overview
# Fixture verifying CLOBBERED_SCRIPT_NAME and HEREDOC_DIRNAME_DOLLAR0 detection.
# ## Usage
# ./bad_clob_sn.sh
set -feu
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in *':'"${THIS_FILE}"':'*) exit 0 ;; esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=${SCRIPT_DIR}}"
SCRIPT_NAME="${SCRIPT_DIR}/env.sh"
libscript_depends 'jq'
. "${SCRIPT_NAME}"
EOF_CSN
# shellcheck disable=SC2016
printf 'cat << GEN_H > "${SCRIPT_DIR}/out.sh"\nSCRIPT_DIR=\\$(cd -- "\\$(dirname -- "\\$%s")" && pwd)\nGEN_H\n' '0' >> "${_bad_clob}"
printf '@echo off\r\n' > "${TEST_TMP}/bad_clob_sn.cmd"
_csn_out=$(STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_standards.sh" "${_bad_clob}" 2>&1 || true)
case "${_csn_out}" in
  *CLOBBERED_SCRIPT_NAME*) ;;
  *) printf '[FAIL] audit_standards.sh failed to detect CLOBBERED_SCRIPT_NAME!\n' >&2; exit 1 ;;
esac
case "${_csn_out}" in
  *HEREDOC_DIRNAME_DOLLAR0*) ;;
  *) printf '[FAIL] audit_standards.sh failed to detect HEREDOC_DIRNAME_DOLLAR0!\n' >&2; exit 1 ;;
esac

mkdir -p "${TEST_TMP}/gen_pkg"
printf '{"name":"demoapp","selected":[{"name":"jq"}]}\n' > "${TEST_TMP}/demo_stack.json"
STACK='' "${LIBSCRIPT_ROOT_DIR}/synthesis/msi/create_installer_from_json.sh" -f "${TEST_TMP}/demo_stack.json" -o "${TEST_TMP}/gen_pkg" >/dev/null
STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_standards.sh" "${TEST_TMP}/gen_pkg/install_demoapp.sh" "${TEST_TMP}/gen_pkg/install_demoapp.cmd" >/dev/null
STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_posix.sh" "${TEST_TMP}/gen_pkg/install_demoapp.sh" >/dev/null

_bad_find="${TEST_TMP}/bad_find_gnu.sh"
cat << 'EOF_BFG' > "${_bad_find}"
#!/bin/sh
# ## Overview
# Fixture verifying GNU find -executable/-quit rejection in audit_posix.sh.
# ## Usage
# ./bad_find_gnu.sh
set -feu
if [ "${SCRIPT_NAME-}" ]; then THIS_FILE="${SCRIPT_NAME}"; else THIS_FILE="${0}"; fi
case "${STACK+x}" in *':'"${THIS_FILE}"':'*) exit 0 ;; esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=${SCRIPT_DIR}}"
find "${SCRIPT_DIR}" -type f -executable -quit
EOF_BFG
printf '@echo off\r\n' > "${TEST_TMP}/bad_find_gnu.cmd"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_posix.sh" "${_bad_find}" >/dev/null 2>&1; then
  printf '[FAIL] audit_posix.sh failed to reject GNU find -executable/-quit!\n' >&2
  exit 1
fi

_ws_env="${TEST_TMP}/ws_env.sh"
cat << 'EOF_WSE' > "${_ws_env}"
#!/bin/sh
SERVER_NAME='example.test'
LISTEN='8080'
WWWROOT='/srv/www'
PHP_FPM_LISTEN='unix:/run/php/php-fpm.sock'
export SERVER_NAME LISTEN WWWROOT PHP_FPM_LISTEN
EOF_WSE
_orig_tf="${THIS_FILE}"
_orig_sd="${SCRIPT_DIR}"
_orig_st="${STACK}"
ENV_SCRIPT_FILE="${_ws_env}"
export ENV_SCRIPT_FILE
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/web-servers/httpd/create_server_block.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
_httpd_blk=$(. "${SCRIPT_NAME}")
assert_eq "${_orig_tf}" "${THIS_FILE}" 'httpd/create_server_block.sh preserves caller THIS_FILE'
assert_eq "${_orig_sd}" "${SCRIPT_DIR}" 'httpd/create_server_block.sh preserves caller SCRIPT_DIR'
assert_eq "${_orig_st}" "${STACK}" 'httpd/create_server_block.sh pops STACK cleanly'
case "${_httpd_blk}" in
  *'<FilesMatch \.php$>'*'SetHandler "proxy:unix:/run/php/php-fpm.sock|fcgi://localhost"'*'</FilesMatch>'*) ;;
  *) printf '[FAIL] httpd/create_server_block.sh emitted malformed FilesMatch block: %s\n' "${_httpd_blk}" >&2; exit 1 ;;
esac
case "${_httpd_blk}" in
  *'php\$>'*|*'>n'*) printf '[FAIL] httpd/create_server_block.sh leaked literal \\$ or n newline typo!\n' >&2; exit 1 ;;
esac
unset ENV_SCRIPT_FILE || true

_d83_dir="${TEST_TMP}/d83_home"
mkdir -p "${_d83_dir}/WINCMDRS"
ln -sf 'NONEXISTENT_TARGET' "${_d83_dir}/win-cmd-rs"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/dos_83.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
libscript_dos83_link_compat "${_d83_dir}" 'win-cmd-rs' 'WINCMDRS'
libscript_dos83_link_compat "${_d83_dir}" 'win-cmd-rs' 'WINCMDRS'
if [ -e "${_d83_dir}/WINCMDRS/WINCMDRS" ] || [ -L "${_d83_dir}/WINCMDRS/WINCMDRS" ]; then
  printf '[FAIL] libscript_dos83_link_compat created nested directory symlink on 2x rerun!\n' >&2
  exit 1
fi

printf '==> [11/11] Testing quote-aware heredoc parsing and Windows CRLF jq resilience...\n'
_bad_phd="${TEST_TMP}/bad_phantom_hd.sh"
cat <<'EOF_PHD' > "${_bad_phd}"
#!/bin/sh
# ## Overview
# Synthetic fixture verifying quoted << does not blind audit_standards.sh to later violations.
# ## Usage
# ./bad_phantom_hd.sh
set -feu
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in *':'"${THIS_FILE}"':'*) exit 0 ;; esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=${SCRIPT_DIR}}"
printf 'cat << GEN_H > out.sh\necho hi\nGEN_H\n' >/dev/null
EOF_PHD
printf '%s -%s src dst\n' 'ln' 's' >> "${_bad_phd}"
printf '@echo off\r\n' > "${TEST_TMP}/bad_phantom_hd.cmd"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_standards.sh" "${_bad_phd}" 2>&1 | grep -q 'IDEMPOTENCY'; then
  :
else
  printf '[FAIL] audit_standards.sh was blinded by quoted << and missed unguarded ln -s!\n' >&2
  exit 1
fi

if command -v jq >/dev/null 2>&1; then
  _real_jq=$(command -v jq)
  mkdir -p "${TEST_TMP}/crlf_jq_bin"
  cat <<EOF_CJQ > "${TEST_TMP}/crlf_jq_bin/jq"
#!/bin/sh
_out=\$("${_real_jq}" "\$@") || exit \$?
if [ -n "\$_out" ]; then
  printf '%s\n' "\$_out" | awk '{ printf "%s\r\n", \$0 }'
fi
EOF_CJQ
  chmod +x "${TEST_TMP}/crlf_jq_bin/jq"

  PATH="${TEST_TMP}/crlf_jq_bin:${PATH}" STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_schema_vars.sh" \
    "${LIBSCRIPT_ROOT_DIR}/_lib/app-servers/jetstream" \
    "${LIBSCRIPT_ROOT_DIR}/_lib/web-servers/caddy" \
    "${LIBSCRIPT_ROOT_DIR}/_lib/app-servers/gunicorn" >/dev/null

  _bad_pack_comp="${TEST_TMP}/_lib/utilities/fake_pack"
  mkdir -p "${_bad_pack_comp}"
  cat <<'EOF_BPM' > "${_bad_pack_comp}/manifest.json"
{
  "name": "fake_pack",
  "title": "Fake Pack Fixture",
  "description": "Synthetic component fixture verifying UNKNOWN_VAR_PACK exit code propagation.",
  "category": "utilities",
  "tier": "T1",
  "capabilities": ["userland-package"]
}
EOF_BPM
  cat <<'EOF_BPV' > "${_bad_pack_comp}/vars.schema.json"
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "type": "object",
  "x-libscript-var-packs": ["nonexistent_var_pack_xyz"],
  "properties": {}
}
EOF_BPV
  if PATH="${TEST_TMP}/crlf_jq_bin:${PATH}" STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_schema_vars.sh" "${_bad_pack_comp}" >/dev/null 2>&1; then
    printf '[FAIL] audit_schema_vars.sh exited 0 despite UNKNOWN_VAR_PACK violation!\n' >&2
    exit 1
  fi

  _pp_pkg="${TEST_TMP}/pp_pkg.json"
  cat <<'EOF_PPJ' > "${_pp_pkg}"
{"services":[{"id":"api","type":"wsgi","domain":"api.example.test","port_binding":8000}]}
EOF_PPJ
  PATH="${TEST_TMP}/crlf_jq_bin:${PATH}" STACK='' "${LIBSCRIPT_ROOT_DIR}/engine/hooks/web-servers/provision_proxy.sh" \
    --proxy nginx --app-dir "${TEST_TMP}/pp_app" --packaging "${_pp_pkg}" >/dev/null
  grep -q 'server_name api.example.test;' "${TEST_TMP}/pp_app/proxy/nginx.conf"
  grep -q 'proxy_pass http://127.0.0.1:8000;' "${TEST_TMP}/pp_app/proxy/nginx.conf"
fi

STACK="${STACK%"${THIS_FILE}":}"
export STACK
printf '==> [12/12] Testing dockerfile format git-tracking, mise/fnm ban, escaped batch pipe, non-POSIX cp -a/head -c/-nt, semver CLI, msi VBS hygiene, and secrets render...\n'
if git -C "${LIBSCRIPT_ROOT_DIR}" check-ignore -q synthesis/formats/dockerfile.sh synthesis/formats/dockerfile.cmd 2>/dev/null; then
  printf '[FAIL] synthesis/formats/dockerfile.{sh,cmd} must not be gitignored!\n' >&2
  exit 1
fi

_bad_vm="${TEST_TMP}/bad_vm.sh"
cat <<'EOF_BVM' > "${_bad_vm}"
#!/bin/sh
# ## Overview
# Synthetic fixture verifying DISALLOWED_VERSION_MANAGER and RAW_UNAME detection.
# ## Usage
# ./bad_vm.sh
set -feu
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in *':'"${THIS_FILE}"':'*) exit 0 ;; esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=${SCRIPT_DIR}}"
EOF_BVM
{
  printf '%s install node@22\n' 'mise'
  # shellcheck disable=SC2016
  printf '_arch=$(%s -m 2>/dev/null || printf x86_64)\n' 'uname'
  printf 'if (return 0 2>/dev/null); then\n  return 0\nfi\n'
} >> "${_bad_vm}"
printf '@echo off\r\n:: # bad_vm.cmd\r\n:: ## Overview\r\n:: Fixture.\r\n:: ## Usage\r\n:: bad_vm.cmd\r\nsetlocal EnableDelayedExpansion\r\nset "THIS_FILE=%%~f0"\r\nif defined STACK (\r\n  echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1\r\n  if not errorlevel 1 exit /b 0\r\n)\r\nset "LIBSCRIPT_ROOT_DIR=."\r\ngit ls-remote --tags "https://example.invalid/repo" 2^>nul ^| findstr /R "[0-9]"\r\nexit /b 0\r\n' > "${TEST_TMP}/bad_vm.cmd"
_bvm_out=$(STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_standards.sh" "${_bad_vm}" "${TEST_TMP}/bad_vm.cmd" 2>&1 || true)
for _req_rule in DISALLOWED_VERSION_MANAGER RAW_UNAME DASH_UNSAFE_RETURN_PROBE BATCH_ESCAPED_PIPE; do
  case "${_bvm_out}" in
    *"${_req_rule}"*) ;;
    *) printf '[FAIL] audit_standards.sh failed to detect %s! Output: %s\n' "${_req_rule}" "${_bvm_out}" >&2; exit 1 ;;
  esac
done

_bad_np="${TEST_TMP}/bad_np.sh"
cat <<'EOF_BNP' > "${_bad_np}"
#!/bin/sh
# ## Overview
# Synthetic fixture verifying cp -a, head -c, and test -nt rejection.
# ## Usage
# ./bad_np.sh
set -feu
if [ "${SCRIPT_NAME-}" ]; then THIS_FILE="${SCRIPT_NAME}"; else THIS_FILE="${0}"; fi
case "${STACK+x}" in *':'"${THIS_FILE}"':'*) exit 0 ;; esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=${SCRIPT_DIR}}"
EOF_BNP
printf '%s -a src dst\n' 'cp' >> "${_bad_np}"
printf '@echo off\r\n' > "${TEST_TMP}/bad_np.cmd"
if STACK='' "${LIBSCRIPT_ROOT_DIR}/devtools/audit/audit_posix.sh" "${_bad_np}" >/dev/null 2>&1; then
  printf '[FAIL] audit_posix.sh failed to reject non-POSIX cp -a!\n' >&2
  exit 1
fi

if STACK='' /bin/sh "${LIBSCRIPT_ROOT_DIR}/engine/common/semver.sh" '1.0.0' '>=2.0.0' >/dev/null 2>&1; then
  printf '[FAIL] semver.sh direct CLI returned 0 for non-matching 1.0.0 >=2.0.0!\n' >&2
  exit 1
fi
STACK='' /bin/sh "${LIBSCRIPT_ROOT_DIR}/engine/common/semver.sh" '2.1.0' '>=2.0.0' >/dev/null 2>&1

_msi_cwd="${TEST_TMP}/msi_cwd_clean"
_msi_out="${TEST_TMP}/msi_out_dir/pkg_test"
mkdir -p "${_msi_cwd}" "${TEST_TMP}/msi_out_dir"
(
  cd "${_msi_cwd}"
  STACK='' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as msi --out-file "${_msi_out}" jq latest >/dev/null 2>&1 || true
)
if [ -e "${_msi_cwd}/generate_stack.vbs" ] || [ -e "${_msi_cwd}/validate_jq.vbs" ]; then
  printf '[FAIL] package-as msi leaked .vbs files into caller CWD!\n' >&2
  exit 1
fi
if [ -f "${TEST_TMP}/msi_out_dir/generate_stack.vbs" ]; then
  grep -q 'CreateObject("WScript.Shell")' "${TEST_TMP}/msi_out_dir/generate_stack.vbs"
fi

_sec_tpl="${TEST_TMP}/secret.tpl"
_sec_out="${TEST_TMP}/secret.out"
# shellcheck disable=SC2016
printf 'TOKEN=${DEMO_SECRET_VAL}\n' > "${_sec_tpl}"
DEMO_SECRET_VAL='s3cr3t_ok' STACK='' "${LIBSCRIPT_ROOT_DIR}/traits/secrets/render.sh" --template "${_sec_tpl}" --out "${_sec_out}" >/dev/null
assert_eq 'TOKEN=s3cr3t_ok' "$(cat "${_sec_out}")" 'traits/secrets/render.sh renders envsubst_safe template'

printf '[PASS] All standards remediation regression checks passed!\n'
