#!/bin/sh
# ## Overview
# Lifecycle script for setup_debian.sh.
#
# ## Usage
# Refer to the internal functions of setup_debian.sh for implementation details.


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

for LIB in "engine/common/priv.sh" "engine/common/pkg_mgr.sh" \
            "_lib/web-servers/nginx/merge_location_into_server.sh" \
            "engine/common/environ.sh"; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
done

run_before="${run_before:-0}"
if [ "${run_before}" -eq 0 ]; then
  if [ "${EFFECTIVE_VARIANT:-${NGINX_VARIANT:-}}" = 'vendor-repo' ] || [ "${LIBSCRIPT_ALLOW_VENDOR_REPOS:-0}" = '1' ]; then
    libscript_depends curl gnupg2 ca-certificates lsb-release debian-archive-keyring
    if [ ! -f '/usr/share/keyrings/nginx-archive-keyring.gpg' ]; then
      NGINX_KEY=$(mktemp)
      libscript_download 'https://nginx.org/keys/nginx_signing.key' "${NGINX_KEY}"
      gpg --dearmor < "${NGINX_KEY}" | priv tee /usr/share/keyrings/nginx-archive-keyring.gpg >/dev/null
      rm -f "${NGINX_KEY}"
    fi
    if [ ! -f '/etc/apt/sources.list.d/nginx.list' ]; then
      # shellcheck disable=SC1090,SC1091
      ID="$(. /etc/os-release && printf "%s" "${ID}")"
      printf 'deb [signed-by=/usr/share/keyrings/nginx-archive-keyring.gpg] http://nginx.org/packages/%s %s nginx\n' "${ID}" "$(lsb_release -cs)" | priv  tee /etc/apt/sources.list.d/nginx.list
    fi
    if [ ! -f '/etc/apt/preferences.d/99nginx' ]; then
      printf 'Package: *\nPin: origin nginx.org\nPin: release o=nginx\nPin-Priority: 900\n' \
        | priv  tee /etc/apt/preferences.d/99nginx
      run_before=0
    fi
  fi

  libscript_depends nginx
fi

# ## rtrim
# Trims trailing whitespace characters from input lines.
rtrim() {
  trimmed="${1}"
  while :
  do
    case "$trimmed" in
      *[[:space:]] )
          trimmed=${trimmed%?}
          ;;
      * )
          break
          ;;
    esac
  done
  printf '%s' "$trimmed"
}

# ## remove_last
# Removes the closing brace from an Nginx server block prior to inserting a location block.
remove_last() {
  c="${1}"
  s="${2}"

  if [ -z "${c}" ]; then
    # If 'c' is empty, return 's' unchanged
    printf '%s' "${s}"
    return
  fi

  case "$s" in
    *"$c"*) ;;
    *)
      printf '%s' "$s"
      return
      ;;
  esac

  prefix="${s%"${c}"*}"
  suffix="${s##*"${c}"}"

  printf '%s%s' "${prefix}" "${suffix}"
}

# ## merge_location_into_nginx_server
# Injects a location routing block into an existing Nginx server configuration file.
merge_location_into_nginx_server() {
  conf_existing="${1}"
  location_conf="${2}"

  if [ -z "${conf_existing}" ] || [ "${#conf_existing}" -eq 0 ]; then
    >&2 printf 'Error: conf_existing is empty.\n'
    return 1
  fi

  if [ -z "${location_conf}" ] || [ "${#location_conf}" -eq 0 ]; then
    >&2 printf 'Error: location_conf is empty.\n'
    return 1
  fi

  case "${conf_existing}" in
    *"${location_conf}"*) return ;;
  esac

  rtrimmed=$(rtrim "${conf_existing}")
  rtrimmed_one_lbrace_off_conf=$(remove_last '}' "${rtrimmed}")
  printf '%s\n\n%s}\n\n' "${rtrimmed_one_lbrace_off_conf}" "${location_conf}"
}

if [ "${NGINX_VARS-}" ] || [ "${NGINX_WWWROOT_NAME-}" ] || [ "${NGINX_SERVER_NAME-}" ]; then
  ENV_SCRIPT_FILE=$(mktemp "${TMPDIR:-/tmp}/libscript_env_XXXXXX")
  trap 'rm -f -- "${ENV_SCRIPT_FILE}"' EXIT HUP INT QUIT TERM
  chmod +x "${ENV_SCRIPT_FILE}"
  
  if [ "${NGINX_VARS-}" ]; then
    libscript_object2key_val "${NGINX_VARS}" 'export ' "'" > "${ENV_SCRIPT_FILE}"
  fi
  
  if [ "${NGINX_WWWROOT_NAME-}" ] && ! grep -q "^export NGINX_SERVER_NAME=" "${ENV_SCRIPT_FILE}" 2>/dev/null; then
    printf '%s\n' "export NGINX_SERVER_NAME='${NGINX_WWWROOT_NAME}'" >> "${ENV_SCRIPT_FILE}"
  fi
  if [ "${NGINX_WWWROOT_PATH-}" ] && ! grep -q "^export NGINX_WWWROOT=" "${ENV_SCRIPT_FILE}" 2>/dev/null; then
    printf '%s\n' "export NGINX_WWWROOT='${NGINX_WWWROOT_PATH}'" >> "${ENV_SCRIPT_FILE}"
  fi
  
  if [ -s "${ENV_SCRIPT_FILE}" ]; then
    set +u
    # shellcheck disable=SC1090,SC1091
    . "${ENV_SCRIPT_FILE}"
    set -u
  fi

  SERVER_NAME="${NGINX_SERVER_NAME:-${NGINX_WWWROOT_NAME:-}}"

  LOCATION_CONF_FILE=$(mktemp "${TMPDIR:-/tmp}/libscript_${SERVER_NAME}_location_conf_XXXXXX")
  trap 'rm -f -- "${LOCATION_CONF_FILE:-}" "${ENV_SCRIPT_FILE:-}"' EXIT HUP INT QUIT TERM

  env -i PATH="${PATH}" \
          ENV_SCRIPT_FILE="${ENV_SCRIPT_FILE}" \
          SERVER_NAME="${SERVER_NAME}" \
          LIBSCRIPT_BUILD_DIR="${LIBSCRIPT_BUILD_DIR}" \
          LIBSCRIPT_DATA_DIR="${LIBSCRIPT_DATA_DIR}" \
          LIBSCRIPT_ROOT_DIR="${LIBSCRIPT_ROOT_DIR}" \
          "${DIR}"'/create_location_block.sh' > "${LOCATION_CONF_FILE}"
  location_conf="$(cat -- "${LOCATION_CONF_FILE}"; printf 'a')"
  location_conf="${location_conf%a}"

  # TODO: each location in separate 'fragment'; then merge them into one `server {}`
  # TODO: final thing joins them all to avoid race condition; rather than this next line:

  # TODO: lock file if not implementing "final thing" lifecycle

  site_conf_install_location='/etc/nginx/conf.d/'"${NGINX_SERVER_NAME}"'.conf'
  if [ -f "${site_conf_install_location}" ]; then
    conf_existing="$(cat -- "${site_conf_install_location}"; printf 'a')"
    conf_existing="${conf_existing%a}"
    if [ ${#conf_existing} -eq 0 ]; then
      >&2 printf 'Existing conf unexpectedly empty at: "%s"\n' "${site_conf_install_location}"
      exit 5
    fi
    if ! merge_location_into_server "${conf_existing}" "${location_conf}" "${NGINX_SERVER_NAME}" | priv  dd of="${site_conf_install_location}" status='none'; then
      >&2 printf 'merge_location_into_nginx_server failed.\n'
      exit 1
    fi
  else
    env -i PATH="${PATH}" \
            ENV_SCRIPT_FILE="${ENV_SCRIPT_FILE}" \
            SERVER_NAME="${SERVER_NAME}" \
            NGINX_SERVER_NAME="${SERVER_NAME}" \
            LIBSCRIPT_BUILD_DIR="${LIBSCRIPT_BUILD_DIR}" \
            LIBSCRIPT_DATA_DIR="${LIBSCRIPT_DATA_DIR}" \
            LIBSCRIPT_ROOT_DIR="${LIBSCRIPT_ROOT_DIR}" \
            LOCATIONS="${location_conf}" \
            "${DIR}"'/create_server_block.sh' | priv  dd of="${site_conf_install_location}" status='none'
  fi

  unset ENV_SCRIPT_FILE
  unset LOCATION_CONF_FILE
fi

if [ -n "${NGINX_LISTEN_SOCKET:-${LIBSCRIPT_LISTEN_SOCKET:-}}" ]; then
  if ! "${LIBSCRIPT_ROOT_DIR}/libscript.sh" netctl --listen "unix:${NGINX_LISTEN_SOCKET:-${LIBSCRIPT_LISTEN_SOCKET}}" >/dev/null 2>&1 ; then
    true
  fi
elif [ -n "${NGINX_LISTEN_ADDRESS:-${LIBSCRIPT_LISTEN_ADDRESS:-}}" ] && [ -n "${NGINX_LISTEN_PORT:-${LIBSCRIPT_LISTEN_PORT:-}}" ]; then
  if ! "${LIBSCRIPT_ROOT_DIR}/libscript.sh" netctl --listen "${NGINX_LISTEN_ADDRESS:-${LIBSCRIPT_LISTEN_ADDRESS}}:${NGINX_LISTEN_PORT:-${LIBSCRIPT_LISTEN_PORT}}" >/dev/null 2>&1 ; then
    true
  fi
elif [ -n "${NGINX_LISTEN_PORT:-${LIBSCRIPT_LISTEN_PORT:-}}" ]; then
  if ! "${LIBSCRIPT_ROOT_DIR}/libscript.sh" netctl --listen "${NGINX_LISTEN_PORT:-${LIBSCRIPT_LISTEN_PORT}}" >/dev/null 2>&1 ; then
    true
  fi
fi
