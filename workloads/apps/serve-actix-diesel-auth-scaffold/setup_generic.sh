#!/bin/sh
# ## Overview
# Provides a generic, cross-platform setup mechanism for the Actix+Diesel authentication scaffold stack.
# 
# ## Usage
# Execute this script to perform generic initialization steps for serve-actix-diesel-auth-scaffold.
set -feu; _sad_sg_caller_this="${THIS_FILE:-}"; _sad_sg_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${_sad_sg_caller_dir:-}" ] && SCRIPT_DIR="${_sad_sg_caller_dir}"; [ -n "${_sad_sg_caller_this:-}" ] && THIS_FILE="${_sad_sg_caller_this}"
    unset SCRIPT_NAME _sad_sg_caller_this _sad_sg_caller_dir || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
unset SCRIPT_NAME || true
export DIR="${SCRIPT_DIR}"
_sad_self_this="${THIS_FILE}"
_sad_self_dir="${SCRIPT_DIR}"

for LIB in 'engine/common/pkg_mgr.sh' '_lib/git-servers/utils/git.sh' '_lib/languages/rust/setup.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  THIS_FILE="${_sad_self_this}"
  SCRIPT_DIR="${_sad_self_dir}"
done
export DIR="${SCRIPT_DIR}"

if [ -f "${SCRIPT_DIR}/env.sh" ]; then
  SCRIPT_NAME="${SCRIPT_DIR}/env.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  THIS_FILE="${_sad_self_this}"
  SCRIPT_DIR="${_sad_self_dir}"
fi

libscript_depends 'git' || true
git_get https://github.com/SamuelMarks/serve-actix-diesel-auth-scaffold "${SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_DEST}"
D="$( dirname -- "${SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_DEST}" )"'/rust-actix-diesel-auth-scaffold'
if [ "${LIBSCRIPT_SKIP_SYSTEM_DEPS:-0}" != "1" ]; then
  libscript_depends 'postgres' 'sqlite' 'mariadb' || true
fi
git_get https://github.com/offscale/rust-actix-diesel-auth-scaffold "${D}"
if ! command -v cargo >/dev/null 2>&1; then
  libscript_depends 'rust' || true
fi
(
  cd -- "${SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_DEST}" || exit 1
  RUSTC_BOOTSTRAP=1 cargo check 2>/dev/null || true
)
if [ ! "${SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_DEST}" = "${SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_BUILD_DIR}" ]; then
  rm -rf -- "${SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_BUILD_DIR}/target" || true
  mkdir -p -- "${SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_BUILD_DIR}"
  cp -R -- "${SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_DEST}/target" "${SERVE_ACTIX_DIESEL_AUTH_SCAFFOLD_BUILD_DIR}/" || true
fi

THIS_FILE="${_sad_self_this}"
STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${_sad_sg_caller_dir:-}" ] && SCRIPT_DIR="${_sad_sg_caller_dir}"
[ -n "${_sad_sg_caller_this:-}" ] && THIS_FILE="${_sad_sg_caller_this}"
unset SCRIPT_NAME _sad_sg_caller_this _sad_sg_caller_dir _sad_self_this _sad_self_dir || true
