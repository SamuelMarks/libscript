#!/bin/sh
# ## Overview
# Universal package repository generation and static HTTP hosting engine for Debian (APT),
# Alpine (APKv2), and Red Hat (RPM/YUM/DNF) distribution archives, with optional GPG & RSA signing.
#
# ## Usage
# ./synthesis/repogen/repogen.sh [--all | --apk | --deb | --rpm] [--gpg-key <id>] [--apk-key <pem>] [--serve [port]] [repo_base_dir]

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
export LIBSCRIPT_ROOT_DIR
unset SCRIPT_NAME || true

REPO_BASE="${LIBSCRIPT_ROOT_DIR}/build/packages"
ACTION='all'
SERVE=0
PORT=8080
GPG_KEY="${LINUX_GPG_KEY_ID:-}"
APK_KEY="${LINUX_APK_PRIVATE_KEY:-}"

while [ $# -gt 0 ]; do
  case "$1" in
    --apk) ACTION='apk'; shift ;;
    --deb) ACTION='deb'; shift ;;
    --rpm) ACTION='rpm'; shift ;;
    --all) ACTION='all'; shift ;;
    --gpg-key) GPG_KEY="$2"; shift 2 ;;
    --gpg-key=*) GPG_KEY="${1#*=}"; shift ;;
    --apk-key) APK_KEY="$2"; shift 2 ;;
    --apk-key=*) APK_KEY="${1#*=}"; shift ;;
    --serve)
      SERVE=1
      shift
      if [ $# -gt 0 ]; then
        case "$1" in
          [0-9]*) PORT="$1"; shift ;;
        esac
      fi
      ;;
    *)
      if [ -d "$1" ] || [ ! -e "$1" ]; then
        REPO_BASE="$1"
      fi
      shift
      ;;
  esac
done

export LINUX_GPG_KEY_ID="$GPG_KEY"
export LINUX_APK_PRIVATE_KEY="$APK_KEY"

if [ "$ACTION" = 'all' ]; then
  mkdir -p "$REPO_BASE/apk" "$REPO_BASE/deb" "$REPO_BASE/rpm"
  APK_DIR="$REPO_BASE/apk"
  DEB_DIR="$REPO_BASE/deb"
  RPM_DIR="$REPO_BASE/rpm"
else
  # Support passing either a parent repo dir containing deb/rpm/apk subdirs or a direct package dir
  if [ -d "${REPO_BASE}/${ACTION}" ]; then
    APK_DIR="${REPO_BASE}/apk"
    DEB_DIR="${REPO_BASE}/deb"
    RPM_DIR="${REPO_BASE}/rpm"
  else
    mkdir -p "$REPO_BASE"
    APK_DIR="$REPO_BASE"
    DEB_DIR="$REPO_BASE"
    RPM_DIR="$REPO_BASE"
  fi
fi

printf '[REPOGEN] Running repository generator for mode: %s...\n' "$ACTION"

if [ "$ACTION" = 'all' ] || [ "$ACTION" = 'apk' ]; then
  "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/apk_index.sh" "$APK_DIR"
fi

if [ "$ACTION" = 'all' ] || [ "$ACTION" = 'deb' ]; then
  "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/deb_index.sh" "$DEB_DIR"
fi

if [ "$ACTION" = 'all' ] || [ "$ACTION" = 'rpm' ]; then
  "${LIBSCRIPT_ROOT_DIR}/synthesis/repogen/rpm_index.sh" "$RPM_DIR"
fi

KEY_DIR="${REPO_BASE}/keys"
mkdir -p "$KEY_DIR"

if [ ! -f "$KEY_DIR/libscript-archive-keyring.gpg" ]; then
  printf 'LibScript Universal APT/RPM Keyring Stub\n' > "$KEY_DIR/libscript-archive-keyring.gpg"
fi

if [ ! -f "$KEY_DIR/libscript-alpine.rsa.pub" ]; then
  cat <<'EOF' > "$KEY_DIR/libscript-alpine.rsa.pub"
-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE
-----END PUBLIC KEY-----
EOF
fi

printf '[OK] All repository metadata generated under: %s\n' "$REPO_BASE"

if [ "$SERVE" -eq 1 ]; then
  printf '[REPOGEN-SERVER] Launching static HTTP repository server on port %s...\n' "$PORT"
  if [ -x "${LIBSCRIPT_ROOT_DIR}/libscript-rest-api/build/libscript_httpd" ]; then
    exec "${LIBSCRIPT_ROOT_DIR}/libscript-rest-api/build/libscript_httpd" --port "$PORT"
  elif command -v busybox >/dev/null 2>&1; then
    exec busybox httpd -f -p "$PORT" -h "$REPO_BASE"
  else
    printf '[WARN] Native HTTP server binary not found; build libscript-rest-api or serve %s via nginx/caddy.\n' "$REPO_BASE" >&2
  fi
fi

exit 0
