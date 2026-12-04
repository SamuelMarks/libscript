#!/bin/sh
# ## Overview
# Unit and integration test suite for the T0 8-level variant resolver, version policies, exit code 65 strict fallback, and config variant CLI.
# ## Usage
# ./tests/test_variant_resolver.sh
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

_tvr_this="${THIS_FILE}"
_tvr_dir="${SCRIPT_DIR}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/variant_resolver.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
THIS_FILE="${_tvr_this}"
SCRIPT_DIR="${_tvr_dir}"

WORK_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_variant_resolver_$$"
mkdir -p "$WORK_DIR"
trap 'rm -rf "$WORK_DIR"' EXIT INT TERM

# ## assert_eq
# Asserts that expected ($1) equals actual ($2) with diagnostic message ($3).
assert_eq() {
  if [ "$1" != "$2" ]; then
    printf '[FAIL] %s: expected "%s", got "%s"\n' "$3" "$1" "$2" >&2
    exit 1
  fi
  printf '[PASS] %s (%s)\n' "$3" "$2"
}

# ## assert_contains
# Asserts that text ($1) contains substring ($2) with diagnostic message ($3).
assert_contains() {
  case "$1" in
    *"$2"*) printf '[PASS] %s\n' "$3" ;;
    *)
      printf '[FAIL] %s: missing "%s" in output:\n%s\n' "$3" "$2" "$1" >&2
      exit 1
      ;;
  esac
}

# ## run_clean_resolve
# Evaluates libscript_resolve_variant in an isolated subshell clearing ambient variant variables.
run_clean_resolve() {
  (
    unset LIBSCRIPT_CLI_VARIANT LIBSCRIPT_VARIANT LIBSCRIPT_DEFAULT_INSTALL_METHOD LIBSCRIPT_GLOBAL_INSTALL_METHOD \
      LIBSCRIPT_DISTRO_COMPONENTS LIBSCRIPT_LIBSCRIPT_COMPONENTS LIBSCRIPT_MANIFEST_FILE \
      NODEJS_VARIANT NODEJS_INSTALL_METHOD NODEJS_PKG_MGR POSTGRES_VARIANT || true
    export LIBSCRIPT_PREFERENCES_FILE="${WORK_DIR}/empty_preferences.json"
    export LIBSCRIPT_TARGET_OS='debian'
    "$@"
  )
}

printf '=== 1. 8-Level Variant Precedence Chain ===\n'

# Level 8: Built-in default (cli -> libscript, docker-compose -> distro for backing / libscript for runtime)
_v8_cli=$(run_clean_resolve libscript_resolve_variant 'nodejs' '22' 'cli')
assert_eq 'libscript' "$_v8_cli" 'Level 8 built-in CLI default resolves to libscript'

_v8_dc_db=$(run_clean_resolve libscript_resolve_variant 'postgres' '16' 'docker-compose')
assert_eq 'distro' "$_v8_dc_db" 'Level 8 docker-compose default resolves postgres backing service to distro'

_v8_dc_rt=$(run_clean_resolve libscript_resolve_variant 'nodejs' '22' 'docker-compose')
assert_eq 'libscript' "$_v8_dc_rt" 'Level 8 docker-compose default resolves nodejs runtime to libscript'

# Level 7: Host/user preferences.json
PREF_L7="${WORK_DIR}/l7_preferences.json"
cat << 'EOF_P7' > "$PREF_L7"
{
  "default_variant": "distro-backing",
  "per_platform": {
    "debian": "distro"
  },
  "pins": {
    "nodejs": "from-source"
  }
}
EOF_P7
_v7_pin=$(
  unset LIBSCRIPT_CLI_VARIANT LIBSCRIPT_VARIANT LIBSCRIPT_DEFAULT_INSTALL_METHOD NODEJS_VARIANT || true
  LIBSCRIPT_PREFERENCES_FILE="$PREF_L7" LIBSCRIPT_TARGET_OS='debian' libscript_resolve_variant 'nodejs' '22' 'cli'
)
assert_eq 'from-source' "$_v7_pin" 'Level 7 preferences.json per-component pin wins over platform default'

_v7_plat=$(
  unset LIBSCRIPT_CLI_VARIANT LIBSCRIPT_VARIANT LIBSCRIPT_DEFAULT_INSTALL_METHOD PYTHON_VARIANT || true
  LIBSCRIPT_PREFERENCES_FILE="$PREF_L7" LIBSCRIPT_TARGET_OS='debian' libscript_resolve_variant 'python' '3.12' 'cli'
)
assert_eq 'distro' "$_v7_plat" 'Level 7 preferences.json per_platform.debian wins over default_variant'

# Level 6: Global environment variable (LIBSCRIPT_VARIANT & LIBSCRIPT_DEFAULT_INSTALL_METHOD harmonization)
_v6_env=$(
  unset LIBSCRIPT_CLI_VARIANT NODEJS_VARIANT || true
  LIBSCRIPT_PREFERENCES_FILE="$PREF_L7" LIBSCRIPT_VARIANT='libscript' LIBSCRIPT_TARGET_OS='debian' libscript_resolve_variant 'nodejs' '22' 'cli'
)
assert_eq 'libscript' "$_v6_env" 'Level 6 LIBSCRIPT_VARIANT overrides Level 7 preferences.json'

_v6_sys=$(
  unset LIBSCRIPT_CLI_VARIANT LIBSCRIPT_VARIANT PYTHON_VARIANT || true
  LIBSCRIPT_PREFERENCES_FILE="${WORK_DIR}/none.json" LIBSCRIPT_DEFAULT_INSTALL_METHOD='system' LIBSCRIPT_TARGET_OS='debian' libscript_resolve_variant 'python' '3.12' 'cli'
)
assert_eq 'distro' "$_v6_sys" 'Level 6 LIBSCRIPT_DEFAULT_INSTALL_METHOD=system harmonizes to distro'

# Level 5: Manifest variant_policy + variant_policy.per_platform
MF_TEST="${WORK_DIR}/libscript.json"
cat << 'EOF_MF' > "$MF_TEST"
{
  "name": "precedence-stack",
  "variant_policy": {
    "default_variant": "libscript",
    "per_platform": {
      "rocky": "distro-backing",
      "freebsd": "distro"
    }
  },
  "deps": {
    "postgres": "16",
    "nodejs": "22",
    "redis": {
      "version": "7.2",
      "variant": "libscript"
    }
  }
}
EOF_MF

_v5_rocky_pg=$(
  unset LIBSCRIPT_CLI_VARIANT POSTGRES_VARIANT || true
  LIBSCRIPT_MANIFEST_FILE="$MF_TEST" LIBSCRIPT_VARIANT='libscript' LIBSCRIPT_TARGET_OS='rocky' libscript_resolve_variant 'postgres' '16' 'manifest'
)
assert_eq 'distro' "$_v5_rocky_pg" 'Level 5 variant_policy.per_platform.rocky=distro-backing resolves postgres to distro'

_v5_rocky_node=$(
  unset LIBSCRIPT_CLI_VARIANT NODEJS_VARIANT || true
  LIBSCRIPT_MANIFEST_FILE="$MF_TEST" LIBSCRIPT_VARIANT='distro' LIBSCRIPT_TARGET_OS='rocky' libscript_resolve_variant 'nodejs' '22' 'manifest'
)
assert_eq 'libscript' "$_v5_rocky_node" 'Level 5 variant_policy.per_platform.rocky=distro-backing resolves nodejs to libscript'

_v5_fbsd_node=$(
  unset LIBSCRIPT_CLI_VARIANT NODEJS_VARIANT || true
  LIBSCRIPT_MANIFEST_FILE="$MF_TEST" LIBSCRIPT_VARIANT='libscript' LIBSCRIPT_TARGET_OS='freebsd' libscript_resolve_variant 'nodejs' '22' 'manifest'
)
assert_eq 'distro' "$_v5_fbsd_node" 'Level 5 variant_policy.per_platform.freebsd=distro resolves nodejs to distro'

# Level 4: Global CLI flag (--variant / --prefer-distro / --prefer-libscript)
_v4_cli=$(
  unset NODEJS_VARIANT || true
  LIBSCRIPT_MANIFEST_FILE="$MF_TEST" LIBSCRIPT_CLI_VARIANT='distro' LIBSCRIPT_TARGET_OS='rocky' libscript_resolve_variant 'nodejs' '22' 'manifest'
)
assert_eq 'distro' "$_v4_cli" 'Level 4 global CLI flag overrides Level 5 manifest policy'

# Level 3: Per-dependency manifest field (deps.redis.variant = libscript)
_v3_dep=$(
  unset REDIS_VARIANT || true
  LIBSCRIPT_MANIFEST_FILE="$MF_TEST" LIBSCRIPT_CLI_VARIANT='distro' LIBSCRIPT_TARGET_OS='freebsd' libscript_resolve_variant 'redis' '7.2' 'manifest'
)
assert_eq 'libscript' "$_v3_dep" 'Level 3 deps.redis.variant=libscript overrides Level 4 global --variant=distro'

# Level 2: Per-component environment variable (<COMP>_VARIANT)
_v2_comp_env=$(
  REDIS_VARIANT='vendor-repo' LIBSCRIPT_MANIFEST_FILE="$MF_TEST" LIBSCRIPT_CLI_VARIANT='libscript' LIBSCRIPT_TARGET_OS='debian' libscript_resolve_variant 'redis' '7.2' 'manifest'
)
assert_eq 'vendor-repo' "$_v2_comp_env" 'Level 2 REDIS_VARIANT overrides Level 3 manifest dep field'

# Level 1: Per-component CLI override (--distro-components / --libscript-components)
_v1_dc=$(
  REDIS_VARIANT='libscript' LIBSCRIPT_DISTRO_COMPONENTS='redis,nginx' LIBSCRIPT_MANIFEST_FILE="$MF_TEST" LIBSCRIPT_CLI_VARIANT='libscript' LIBSCRIPT_TARGET_OS='debian' libscript_resolve_variant 'redis' '7.2' 'manifest'
)
assert_eq 'distro' "$_v1_dc" 'Level 1 --distro-components overrides Level 2 REDIS_VARIANT=libscript'

_v1_lc=$(
  POSTGRES_VARIANT='distro' LIBSCRIPT_LIBSCRIPT_COMPONENTS='postgres' LIBSCRIPT_MANIFEST_FILE="$MF_TEST" LIBSCRIPT_CLI_VARIANT='distro' LIBSCRIPT_TARGET_OS='debian' libscript_resolve_variant 'postgres' '16' 'manifest'
)
assert_eq 'libscript' "$_v1_lc" 'Level 1 --libscript-components overrides Level 2 POSTGRES_VARIANT=distro'

printf '=== 2. Version Satisfaction Policy & Exit Code 65 Strict Fallback ===\n'

# Exact match pass vs mismatch fallback
_rc_exact_ok=0
libscript_check_version_policy 'nodejs' '20.18' '1:20.18.0-1ubuntu1' 'exact' 'libscript' || _rc_exact_ok=$?
assert_eq '0' "$_rc_exact_ok" 'version-policy=exact accepts matching 20.18.0 Debian epoch candidate'

_rc_major_fb=0
libscript_check_version_policy 'nodejs' '22' '18.19.1+dfsg-6ubuntu5' 'major' 'libscript' >/dev/null 2>&1 || _rc_major_fb=$?
assert_eq '2' "$_rc_major_fb" 'version-policy=major returns code 2 (fallback to libscript) when Ubuntu ships 18.x for requested 22'

_rc_def_ok=0
libscript_check_version_policy 'nodejs' '22' '18.19.1+dfsg-6ubuntu5' 'distro-default' 'error' || _rc_def_ok=$?
assert_eq '0' "$_rc_def_ok" 'version-policy=distro-default accepts distro-shipped version even when major differs'

_rc_strict=0
libscript_check_version_policy 'nodejs' '22' '18.19.1+dfsg-6ubuntu5' 'major' 'error' >/dev/null 2>&1 || _rc_strict=$?
assert_eq '65' "$_rc_strict" '--strict-variant (fallback=error) returns deterministic exit code 65 on version mismatch'

printf '=== 3. Persistent Config CLI (set / pin / unpin / explain / reset) & 2x Idempotency ===\n'
CFG_DIR="${WORK_DIR}/cfg"
export LIBSCRIPT_CONFIG_DIR="$CFG_DIR"
unset LIBSCRIPT_PREFERENCES_FILE || true

"${LIBSCRIPT_ROOT_DIR}/libscript.sh" config variant set distro-backing >/dev/null
cp -f "${CFG_DIR}/preferences.json" "${WORK_DIR}/pref_set_1.json"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" config variant set distro-backing >/dev/null
if ! cmp -s "${CFG_DIR}/preferences.json" "${WORK_DIR}/pref_set_1.json"; then
  printf '[FAIL] 2x config variant set did not produce identical preferences.json\n' >&2
  exit 1
fi
printf '[PASS] 2x config variant set idempotency verified\n'

"${LIBSCRIPT_ROOT_DIR}/libscript.sh" config variant pin postgres distro >/dev/null
cp -f "${CFG_DIR}/preferences.json" "${WORK_DIR}/pref_pin_1.json"
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" config variant pin postgres distro >/dev/null
if ! cmp -s "${CFG_DIR}/preferences.json" "${WORK_DIR}/pref_pin_1.json"; then
  printf '[FAIL] 2x config variant pin did not produce identical preferences.json\n' >&2
  exit 1
fi
printf '[PASS] 2x config variant pin idempotency verified\n'

_exp_out=$(LIBSCRIPT_TARGET_OS='omnios' "${LIBSCRIPT_ROOT_DIR}/libscript.sh" config variant explain postgres 16)
assert_contains "$_exp_out" 'winning_variant:    distro' 'config variant explain reports winning distro variant'
assert_contains "$_exp_out" 'provenance_rule:    7:preferences:' 'config variant explain reports Level 7 provenance'
assert_contains "$_exp_out" 'ooce/database/postgresql-16' 'config variant explain resolves OmniOS IPS FMRI ooce/database/postgresql-16'
assert_contains "$_exp_out" '/opt/ooce/pgsql-16/bin' 'config variant explain resolves OmniOS FHS bin_dir'

"${LIBSCRIPT_ROOT_DIR}/libscript.sh" config variant unpin postgres >/dev/null
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" config variant unpin postgres >/dev/null
"${LIBSCRIPT_ROOT_DIR}/libscript.sh" config variant reset >/dev/null

# Verify --prefer-distro and --prefer-libscript global CLI flags via explain
_exp_pd=$("${LIBSCRIPT_ROOT_DIR}/libscript.sh" --prefer-distro config variant explain nodejs 22)
assert_contains "$_exp_pd" 'winning_variant:    distro' '--prefer-distro global CLI flag selects distro'
assert_contains "$_exp_pd" 'provenance_rule:    4:cli-global-flag' '--prefer-distro sets Level 4 provenance'

_exp_pl=$("${LIBSCRIPT_ROOT_DIR}/libscript.sh" --prefer-libscript config variant explain postgres 16)
assert_contains "$_exp_pl" 'winning_variant:    libscript' '--prefer-libscript global CLI flag selects libscript'

printf '=== All Variant Resolver & Config CLI Tests Passed ===\n'
