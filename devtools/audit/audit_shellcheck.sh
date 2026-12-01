#!/bin/sh
# ## Overview
# Audits POSIX shell (.sh and .githooks/pre-commit) scripts across the repository
# using ShellCheck from _lib/toolchains/shellcheck, automatically bootstrapping
# ShellCheck when missing or non-functional on PATH.
# ## Usage
# ./devtools/audit/audit_shellcheck.sh [--all | --staged | <file>...]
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
ORIG_PWD=$(pwd)
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/parallel.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true

_sc_ls_bin="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/bin"
if [ -d "${_sc_ls_bin}" ]; then
  case ":${PATH}:" in
    *":${_sc_ls_bin}:"*) ;;
    *) PATH="${PATH}:${_sc_ls_bin}" ;;
  esac
fi
if [ "${LIBSCRIPT_OFFLINE:-0}" != '1' ]; then
  for _sc_fb_dir in \
    '/opt/homebrew/bin' \
    '/usr/local/bin' \
    "${HOME:-/root}/.local/bin" \
    "${HOME:-/root}/.cabal/bin"; do
    if [ -d "${_sc_fb_dir}" ]; then
      case ":${PATH}:" in
        *":${_sc_fb_dir}:"*) ;;
        *) PATH="${PATH}:${_sc_fb_dir}" ;;
      esac
    fi
  done
fi
export PATH

# ## show_help
# Prints usage instructions and supported ShellCheck audit options.
show_help() {
  cat <<'EOH'
Usage: ./devtools/audit/audit_shellcheck.sh [--all | --staged | <file>...] [options]

Audits POSIX /bin/sh scripts using shellcheck (_lib/toolchains/shellcheck).

Options:
  --all                 Audit all tracked .sh scripts and .githooks/pre-commit (default).
  --staged              Audit only git-staged .sh scripts and .githooks/pre-commit.
  --severity <level>    Minimum severity: error, warning, info, style.
  --exclude <rules>     Comma-separated rule IDs to suppress (e.g. SC1090,SC2086).
  -h, --help, /?, -?    Show this help message and exit.
EOH
}

# ## load_shellcheck_env
# Sources _lib/toolchains/shellcheck/env.sh (and Windows bin paths under MSYS) while preserving caller THIS_FILE and STACK.
load_shellcheck_env() {
  if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/shellcheck/env.sh" ]; then
    _sc_saved_this="${THIS_FILE}"
    _sc_saved_dir="${SCRIPT_DIR}"
    _sc_saved_stack="${STACK}"
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/shellcheck/env.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}" >/dev/null 2>&1 || true
    unset SCRIPT_NAME || true
    THIS_FILE="${_sc_saved_this}"
    SCRIPT_DIR="${_sc_saved_dir}"
    STACK="${_sc_saved_stack}"
    export STACK
    unset _sc_saved_this _sc_saved_dir _sc_saved_stack || true
  fi
  if [ "${OS:-}" = 'Windows_NT' ]; then
    _win_ls_home="${LIBSCRIPT_HOME:-${USERPROFILE:-${HOME:-}}/.libscript}"
    _win_ls_home=$(printf '%s' "${_win_ls_home}" | tr "\\\\" "/")
    set +f
    for _sc_win_d in "${_win_ls_home}/shellcheck/latest/bin" "${_win_ls_home}/shellcheck/default/bin" "${_win_ls_home}"/shellcheck/*/bin; do
      if [ -d "${_sc_win_d}" ]; then
        case ":${PATH}:" in
          *":${_sc_win_d}:"*) ;;
          *) PATH="${_sc_win_d}:${PATH}" ;;
        esac
      fi
    done
    set -f
    export PATH
  fi
}

# ## ensure_shellcheck_bootstrapped
# Ensures a working shellcheck binary is available on PATH, auto-installing via LibScript shellcheck if missing or broken.
ensure_shellcheck_bootstrapped() {
  load_shellcheck_env
  if command -v shellcheck >/dev/null 2>&1 && shellcheck --version </dev/null >/dev/null 2>&1; then
    return 0
  fi
  printf '%s\n' '[BOOTSTRAP] shellcheck not found on PATH; installing via LibScript version manager...' >&2
  if [ "${OS:-}" = 'Windows_NT' ] && command -v cmd.exe >/dev/null 2>&1; then
    if ! (
      cd "${LIBSCRIPT_ROOT_DIR}" && \
      cmd.exe /c "set LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB=1 && set STACK= && call libscript.cmd install shellcheck ${SHELLCHECK_VERSION:-latest}"
    ); then
      printf '%s\n' '[ERROR] Failed to bootstrap shellcheck via LibScript version manager.' >&2
      return 1
    fi
  else
    if ! (
      unset SCRIPT_NAME || true
      LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB=1 \
      STACK='' \
      "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install shellcheck "${SHELLCHECK_VERSION:-latest}"
    ); then
      printf '%s\n' '[ERROR] Failed to bootstrap shellcheck via LibScript version manager.' >&2
      return 1
    fi
  fi
  load_shellcheck_env
  if ! command -v shellcheck >/dev/null 2>&1 || ! shellcheck --version </dev/null >/dev/null 2>&1; then
    printf '%s\n' '[ERROR] shellcheck still not found or non-functional on PATH after bootstrap.' >&2
    return 1
  fi
  return 0
}

MODE='all'
REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null || printf '%s\n' "${LIBSCRIPT_ROOT_DIR}")
SC_SEVERITY="${LIBSCRIPT_SHELLCHECK_SEVERITY:-}"
SC_EXCLUDE="${LIBSCRIPT_SHELLCHECK_EXCLUDE:-}"
SC_WORK=$(libscript_make_tmpdir 'shellcheck')
EXPLICIT_LIST="${SC_WORK}/EXPLICIT.TXT"
CANDIDATE_LIST="${SC_WORK}/CANDIDATES.TXT"
: > "${EXPLICIT_LIST}"
: > "${CANDIDATE_LIST}"
trap 'rm -rf "${SC_WORK}"' EXIT INT TERM

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help|'/?'|'-?')
      show_help
      exit 0
      ;;
    --all)
      MODE='all'
      shift
      ;;
    --staged)
      MODE='staged'
      shift
      ;;
    -s|--severity)
      SC_SEVERITY="$2"
      shift 2
      ;;
    --severity=*)
      SC_SEVERITY="${1#*=}"
      shift
      ;;
    -e|--exclude)
      SC_EXCLUDE="$2"
      shift 2
      ;;
    --exclude=*)
      SC_EXCLUDE="${1#*=}"
      shift
      ;;
    *)
      MODE='explicit'
      printf '%s\n' "$1" >> "${EXPLICIT_LIST}"
      shift
      ;;
  esac
done

printf '%s\n' '=== LibScript POSIX Shell Static Analysis Audit (shellcheck) ==='

case "${MODE}" in
  staged)
    git -C "${REPO_ROOT}" diff --no-ext-diff --no-renames --cached --name-only --diff-filter=ACM -- '*.sh' '.githooks/pre-commit' | while IFS= read -r _rel || [ -n "${_rel}" ]; do
      [ -n "${_rel}" ] || continue
      case "${_rel}" in
        node_modules/*|*/node_modules/*|.git/*|*/.git/*|gen/*|*/gen/*|tests_tmp/*|*/tests_tmp/*|cache/*|*/cache/*|build/*|*/build/*) continue ;;
      esac
      if [ -f "${REPO_ROOT}/${_rel}" ]; then
        printf '%s\n' "${REPO_ROOT}/${_rel}"
      fi
    done > "${CANDIDATE_LIST}"
    ;;
  explicit)
    while IFS= read -r _in_p || [ -n "${_in_p}" ]; do
      [ -n "${_in_p}" ] || continue
      case "${_in_p}" in
        *.sh|pre-commit|*/pre-commit|*\\pre-commit)
          if [ -f "${_in_p}" ]; then
            printf '%s\n' "${_in_p}"
          elif [ -f "${ORIG_PWD}/${_in_p}" ]; then
            printf '%s\n' "${ORIG_PWD}/${_in_p}"
          elif [ -f "${REPO_ROOT}/${_in_p}" ]; then
            printf '%s\n' "${REPO_ROOT}/${_in_p}"
          elif [ -f "${LIBSCRIPT_ROOT_DIR}/${_in_p}" ]; then
            printf '%s\n' "${LIBSCRIPT_ROOT_DIR}/${_in_p}"
          fi
          ;;
      esac
    done < "${EXPLICIT_LIST}" > "${CANDIDATE_LIST}"
    ;;
  *)
    _del_list="${SC_WORK}/DELETED.TXT"
    git -C "${REPO_ROOT}" ls-files --deleted -- '*.sh' '.githooks/pre-commit' > "${_del_list}" 2>/dev/null || : > "${_del_list}"
    git -C "${REPO_ROOT}" ls-files --cached --others --exclude-standard -- '*.sh' '.githooks/pre-commit' \
      | SC_ROOT="${REPO_ROOT}/" SC_DEL="${_del_list}" awk '
        BEGIN {
          root = ENVIRON["SC_ROOT"]
          del_f = ENVIRON["SC_DEL"]
          while ((getline d < del_f) > 0) del[d] = 1
          close(del_f)
        }
        NF == 0 { next }
        $0 in del { next }
        $0 ~ /(^|\/)(node_modules|\.git|gen|tests_tmp|cache|build)\// { next }
        { print root $0 }
      ' > "${CANDIDATE_LIST}"
    ;;
esac

if [ ! -s "${CANDIDATE_LIST}" ]; then
  printf '%s\n' '[PASS] No POSIX shell scripts matched for auditing.'
  exit 0
fi

ensure_shellcheck_bootstrapped

SC_HAS_CAT_OPT=0
if shellcheck --list-optional </dev/null 2>/dev/null | grep -q 'useless-use-of-cat'; then
  SC_HAS_CAT_OPT=1
fi

# shellcheck disable=SC2329
# ## _run_shellcheck_chunk
# Invokes shellcheck -s sh across a batch of POSIX shell script paths.
_run_shellcheck_chunk() {
  if [ "${SC_HAS_CAT_OPT}" = '1' ] && [ -n "${SC_SEVERITY}" ] && [ -n "${SC_EXCLUDE}" ]; then
    shellcheck -s sh -o useless-use-of-cat -S "${SC_SEVERITY}" -e "${SC_EXCLUDE}" "$@" </dev/null || return 1
  elif [ "${SC_HAS_CAT_OPT}" = '1' ] && [ -n "${SC_SEVERITY}" ]; then
    shellcheck -s sh -o useless-use-of-cat -S "${SC_SEVERITY}" "$@" </dev/null || return 1
  elif [ "${SC_HAS_CAT_OPT}" = '1' ] && [ -n "${SC_EXCLUDE}" ]; then
    shellcheck -s sh -o useless-use-of-cat -e "${SC_EXCLUDE}" "$@" </dev/null || return 1
  elif [ "${SC_HAS_CAT_OPT}" = '1' ]; then
    shellcheck -s sh -o useless-use-of-cat "$@" </dev/null || return 1
  elif [ -n "${SC_SEVERITY}" ] && [ -n "${SC_EXCLUDE}" ]; then
    shellcheck -s sh -S "${SC_SEVERITY}" -e "${SC_EXCLUDE}" "$@" </dev/null || return 1
  elif [ -n "${SC_SEVERITY}" ]; then
    shellcheck -s sh -S "${SC_SEVERITY}" "$@" </dev/null || return 1
  elif [ -n "${SC_EXCLUDE}" ]; then
    shellcheck -s sh -e "${SC_EXCLUDE}" "$@" </dev/null || return 1
  else
    shellcheck -s sh "$@" </dev/null || return 1
  fi
  return 0
}

# shellcheck disable=SC2329
# ## _run_shellcheck_shard
# Worker processing one shard of POSIX shell scripts in batches of 60.
_run_shellcheck_shard() {
  libscript_batch_exec "$1" 60 _run_shellcheck_chunk
}

if ! libscript_parallel_shards "${CANDIDATE_LIST}" _run_shellcheck_shard; then
  exit 1
fi
printf '%s\n' '[PASS] All audited POSIX shell scripts pass shellcheck static analysis.'
