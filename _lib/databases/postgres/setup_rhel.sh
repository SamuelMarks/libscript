#!/bin/sh
# ## Overview
# RHEL-specific setup script for PostgreSQL.
# ## Usage
# Installs PostgreSQL from the official PGDG repository and sets up systemd services.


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
_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
export DIR="${_DIR}"
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

for LIB in 'engine/common/pkg_mgr.sh' 'engine/common/priv.sh' 'engine/common/service.sh'; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done

export DIR="${_DIR}"
SCRIPT_NAME="${DIR}"'/env.sh'
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"

if [ -n "${POSTGRES_VERSION:-}" ] && [ "${POSTGRES_VERSION}" != "latest" ] && { [ "${EFFECTIVE_VARIANT:-${POSTGRES_VARIANT:-${LIBSCRIPT_VARIANT:-}}}" = 'vendor-repo' ] || [ "${LIBSCRIPT_ALLOW_VENDOR_REPOS:-0}" = '1' ]; }; then
  # shellcheck disable=SC1090,SC1091
  REDHAT_SUPPORT_PRODUCT_VERSION="$(. /etc/os-release; printf '%s' "${REDHAT_SUPPORT_PRODUCT_VERSION:-9}")"
  VER="${REDHAT_SUPPORT_PRODUCT_VERSION%%.*}"
  libscript_depends 'https://download.postgresql.org/pub/repos/yum/reporpms/EL-'"${VER}"'-'"${ARCH:-x86_64}"'/pgdg-redhat-repo-latest.noarch.rpm' 2>/dev/null || true
  priv dnf -qy module disable 'postgresql' 2>/dev/null || true
  if libscript_depends 'postgresql'"${POSTGRES_VERSION}"'-server' 2>/dev/null; then
    SERVICE_NAME="${LIBSCRIPT_SERVICE_NAME:-postgresql-${POSTGRES_VERSION}}"
    if [ -x '/usr/pgsql-'"${POSTGRES_VERSION}"'/bin/postgresql-'"${POSTGRES_VERSION}"'-setup' ]; then
      priv '/usr/pgsql-'"${POSTGRES_VERSION}"'/bin/postgresql-'"${POSTGRES_VERSION}"'-setup' initdb || true
    fi
  else
    libscript_depends postgresql-server postgresql-contrib
    SERVICE_NAME="${LIBSCRIPT_SERVICE_NAME:-postgresql}"
    [ -f '/var/lib/pgsql/data/PG_VERSION' ] || priv /usr/bin/postgresql-setup --initdb 2>/dev/null || true
  fi
else
  if [ -n "${POSTGRES_VERSION:-}" ] && [ "${POSTGRES_VERSION}" != 'latest' ]; then
    priv dnf module enable -y "postgresql:${POSTGRES_VERSION%%.*}" >/dev/null 2>&1 || true
  fi
  libscript_depends postgresql-server postgresql-contrib
  SERVICE_NAME="${LIBSCRIPT_SERVICE_NAME:-postgresql}"
  [ -f '/var/lib/pgsql/data/PG_VERSION' ] || priv /usr/bin/postgresql-setup --initdb 2>/dev/null || true
fi

libscript_service enable "${SERVICE_NAME}" 2>/dev/null || true
libscript_service start "${SERVICE_NAME}" 2>/dev/null || true

SCRIPT_NAME="${DIR}"'/env.sh'
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"

if [ -n "${POSTGRES_LISTEN_SOCKET:-${LIBSCRIPT_LISTEN_SOCKET:-}}" ]; then
  if ! "${LIBSCRIPT_ROOT_DIR}/libscript.sh" netctl --listen "unix:${POSTGRES_LISTEN_SOCKET:-${LIBSCRIPT_LISTEN_SOCKET}}" >/dev/null 2>&1 ; then
    true
  fi
elif [ -n "${POSTGRES_LISTEN_ADDRESS:-${LIBSCRIPT_LISTEN_ADDRESS:-}}" ] && [ -n "${POSTGRES_LISTEN_PORT:-${LIBSCRIPT_LISTEN_PORT:-}}" ]; then
  if ! "${LIBSCRIPT_ROOT_DIR}/libscript.sh" netctl --listen "${POSTGRES_LISTEN_ADDRESS:-${LIBSCRIPT_LISTEN_ADDRESS}}:${POSTGRES_LISTEN_PORT:-${LIBSCRIPT_LISTEN_PORT}}" >/dev/null 2>&1 ; then
    true
  fi
elif [ -n "${POSTGRES_LISTEN_PORT:-${LIBSCRIPT_LISTEN_PORT:-}}" ]; then
  if ! "${LIBSCRIPT_ROOT_DIR}/libscript.sh" netctl --listen "${POSTGRES_LISTEN_PORT:-${LIBSCRIPT_LISTEN_PORT}}" >/dev/null 2>&1 ; then
    true
  fi
fi
