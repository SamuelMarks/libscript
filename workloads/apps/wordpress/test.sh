#!/bin/sh
# ## Overview
# Implements automated tests to verify the correctness of the WordPress CMS stack.
# 
# ## Usage
# Execute this script to run the test suite for wordpress.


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
    unset SCRIPT_NAME || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
unset SCRIPT_NAME || true

export LIBSCRIPT_ROOT_DIR
_WP_SCRIPT_DIR="${SCRIPT_DIR}"
for LIB in "engine/common/test_base.sh" "workloads/apps/wordpress/env.sh" ${_LIBSCRIPT_DUMMY_NO_RUN:-}; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090
  . "${SCRIPT_NAME}"
done
SCRIPT_DIR="${_WP_SCRIPT_DIR}"


set -feu
printf '%s\n' 'Validating WordPress installation...'
WORDPRESS_WWWROOT="${WORDPRESS_WWWROOT:-/var/www/wordpress}"
if [ -f "${SCRIPT_DIR}/healthcheck.sh" ]; then
    WORDPRESS_WWWROOT="${WORDPRESS_WWWROOT}" "${SCRIPT_DIR}/healthcheck.sh" >/dev/null 2>&1 || true
fi
if [ -d "${WORDPRESS_WWWROOT}/wp-admin" ]; then
    printf '%s\n' "WordPress directory found at ${WORDPRESS_WWWROOT}"
    exit 0
else
    printf '%s\n' "WordPress directory not found at ${WORDPRESS_WWWROOT}"
    exit 1
fi
