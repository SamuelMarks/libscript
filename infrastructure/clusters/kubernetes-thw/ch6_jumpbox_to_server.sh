#!/bin/sh
# ## Overview
# Automates Chapter 6 (Data Encryption) of Kubernetes the Hard Way.
#
# ## Usage
# Generates the encryption-config.yaml with a random key and copies it to the master server.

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
export DIR="${SCRIPT_DIR}"
LIBSCRIPT_DATA_DIR="${LIBSCRIPT_DATA_DIR:-${TMPDIR:-/tmp}/libscript_data}"

for LIB in 'engine/common/environ.sh' 'engine/common/pkg_mgr.sh' 'engine/common/envsubst_safe.sh' 'engine/common/remote_sync.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME || true

if [ -f "${LIBSCRIPT_DATA_DIR}/.k8s_encryption_key" ]; then
  ENCRYPTION_KEY="$(cat "${LIBSCRIPT_DATA_DIR}/.k8s_encryption_key")"
else
  ENCRYPTION_KEY="$(dd if=/dev/urandom bs=1 count=32 2>/dev/null | base64 | tr -d '\r\n')"
  mkdir -p -- "${LIBSCRIPT_DATA_DIR}"
  printf '%s\n' "${ENCRYPTION_KEY}" > "${LIBSCRIPT_DATA_DIR}/.k8s_encryption_key"
fi
export ENCRYPTION_KEY
envsubst_safe < "${DIR}/kubernetes-the-hard-way/configs/encryption-config.yaml" > "${LIBSCRIPT_DATA_DIR}/encryption-config.yaml"
libscript_scp_to_remote "${LIBSCRIPT_DATA_DIR}/encryption-config.yaml" "root@server" "./"
