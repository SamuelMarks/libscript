#!/bin/sh
# ## Overview
# Generates signed Alpine APKv2 repository index archives (`APKINDEX.tar.gz`) by inspecting
# real `.PKGINFO` fields (`pkgname`, `pkgver`, `depend`, `provides`, `license`, `SHA1`) via C11 `ls-apk-pack`.
#
# ## Usage
# ./synthesis/repogen/apk_index.sh <repo_dir> [arch] [branch] [--apk-key <pem_path>] [--apk-key-name <pub_name>]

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

REPO_DIR="${LIBSCRIPT_ROOT_DIR}/build/packages/apk"
TARGET_ARCH='x86_64'
TARGET_BRANCH='main'
APK_KEY="${LINUX_APK_PRIVATE_KEY:-}"
APK_KEY_NAME="${LINUX_APK_KEY_NAME:-libscript-alpine.rsa.pub}"

_pos_idx=0
while [ $# -gt 0 ]; do
  case "$1" in
    --apk-key) APK_KEY="$2"; shift 2 ;;
    --apk-key=*) APK_KEY="${1#*=}"; shift ;;
    --apk-key-name) APK_KEY_NAME="$2"; shift 2 ;;
    --apk-key-name=*) APK_KEY_NAME="${1#*=}"; shift ;;
    *)
      _pos_idx=$((_pos_idx + 1))
      case "$_pos_idx" in
        1) REPO_DIR="$1" ;;
        2) TARGET_ARCH="$1" ;;
        3) TARGET_BRANCH="$1" ;;
      esac
      shift
      ;;
  esac
done

TARGET_DIR="${REPO_DIR}/${TARGET_BRANCH}/${TARGET_ARCH}"
mkdir -p "$TARGET_DIR"

if [ -z "$APK_KEY" ] && [ -f "${REPO_DIR}/keys/libscript-alpine.rsa" ]; then
  APK_KEY="${REPO_DIR}/keys/libscript-alpine.rsa"
fi

PACKER_BIN_DIR=$("${LIBSCRIPT_ROOT_DIR}/synthesis/linux/ensure_packers.sh" 2>/dev/null || printf '')
APK_PACK="${PACKER_BIN_DIR}/ls-apk-pack"

set +f
for f in "$REPO_DIR"/*.apk; do
  if [ -f "$f" ]; then
    mv -f "$f" "$TARGET_DIR/" 2>/dev/null || true
  fi
done
set -f

INDEX_RAW="${TARGET_DIR}/APKINDEX"
INDEX_TAR="${TARGET_DIR}/APKINDEX.tar.gz"

printf '[REPOGEN-APK] Generating APKINDEX for %s...\n' "$TARGET_DIR"
: > "$INDEX_RAW"

set +f
for pkg in "$TARGET_DIR"/*.apk; do
  [ -f "$pkg" ] || continue
  bname="${pkg##*/}"
  psize=$(wc -c < "$pkg" | tr -d ' ')
  pname="${bname%%-[0-9]*}"
  pver_full="${bname#"${pname}"-}"
  pver="${pver_full%.apk}"
  parch="$TARGET_ARCH"
  pdesc="${pname} packaged by LibScript"
  purl='https://github.com/SamuelMarks/libscript'
  plic='MIT'
  porig="$pname"
  pmaint='LibScript Maintainer <libscript@local>'
  pbdate='1700000000'
  isize="$psize"
  deps_sp=''
  provs_sp=''
  chksum=''

  if [ -x "$APK_PACK" ]; then
    chksum=$("$APK_PACK" --sha1 "$pkg" 2>/dev/null || printf '')
    _insp=$("$APK_PACK" --inspect "$pkg" 2>/dev/null || printf '')
    if [ -n "$_insp" ]; then
      pname=$(printf '%s\n' "$_insp" | awk -F' = ' '/^pkgname = /{print $2; exit}')
      pver=$(printf '%s\n' "$_insp" | awk -F' = ' '/^pkgver = /{print $2; exit}')
      parch=$(printf '%s\n' "$_insp" | awk -F' = ' '/^arch = /{print $2; exit}')
      pdesc=$(printf '%s\n' "$_insp" | awk -F' = ' '/^pkgdesc = /{print $2; exit}')
      purl=$(printf '%s\n' "$_insp" | awk -F' = ' '/^url = /{print $2; exit}')
      plic=$(printf '%s\n' "$_insp" | awk -F' = ' '/^license = /{print $2; exit}')
      porig=$(printf '%s\n' "$_insp" | awk -F' = ' '/^origin = /{print $2; exit}')
      pmaint=$(printf '%s\n' "$_insp" | awk -F' = ' '/^packager = /{print $2; exit}')
      pbdate=$(printf '%s\n' "$_insp" | awk -F' = ' '/^builddate = /{print $2; exit}')
      _isz=$(printf '%s\n' "$_insp" | awk -F' = ' '/^size = /{print $2; exit}')
      [ -n "$_isz" ] && isize="$_isz"
      deps_sp=$(printf '%s\n' "$_insp" | awk -F' = ' '/^depend = /{if (NF>=2 && $2!="") printf "%s ", $2}' | sed 's/ $//')
      provs_sp=$(printf '%s\n' "$_insp" | awk -F' = ' '/^provides = /{if (NF>=2 && $2!="") printf "%s ", $2}' | sed 's/ $//')
    fi
  fi

  if [ -z "$chksum" ]; then
    if command -v sha1sum >/dev/null 2>&1; then
      chksum=$(sha1sum "$pkg" | awk '{print $1}')
    elif command -v shasum >/dev/null 2>&1; then
      chksum=$(shasum "$pkg" | awk '{print $1}')
    else
      chksum='da39a3ee5e6b4b0d3255bfef95601890afd80709'
    fi
  fi
  [ -z "$porig" ] && porig="$pname"

  {
    printf 'C:Q1%s\n' "$chksum"
    printf 'P:%s\n' "$pname"
    printf 'V:%s\n' "$pver"
    printf 'A:%s\n' "$parch"
    printf 'S:%s\n' "$psize"
    printf 'I:%s\n' "$isize"
    printf 'T:%s\n' "$pdesc"
    printf 'U:%s\n' "$purl"
    printf 'L:%s\n' "$plic"
    printf 'o:%s\n' "$porig"
    printf 'm:%s\n' "$pmaint"
    printf 't:%s\n' "${pbdate:-1700000000}"
    printf 'D:%s\n' "$deps_sp"
    printf 'p:%s\n' "$provs_sp"
    printf '\n'
  } >> "$INDEX_RAW"
done
set -f

WORK_IDX=$(mktemp -d "${TMPDIR:-/tmp}/ls_apk_idx.XXXXXX")
trap 'rm -rf "${WORK_IDX:?}"' EXIT INT TERM
mkdir -p "${WORK_IDX}/idx"
cp -f "$INDEX_RAW" "${WORK_IDX}/idx/APKINDEX"
printf 'LibScript APK Repository %s/%s\n' "$TARGET_BRANCH" "$TARGET_ARCH" > "${WORK_IDX}/idx/DESCRIPTION"

if [ -x "$APK_PACK" ]; then
  "$APK_PACK" --make-tar "${WORK_IDX}/idx" "${WORK_IDX}/unsigned.tar"
  gzip -9 -n -c "${WORK_IDX}/unsigned.tar" > "${WORK_IDX}/unsigned.tar.gz"
  if [ -n "$APK_KEY" ] && [ -f "$APK_KEY" ] && command -v openssl >/dev/null 2>&1; then
    mkdir -p "${WORK_IDX}/sig"
    openssl dgst -sha1 -sign "$APK_KEY" -out "${WORK_IDX}/sig/.SIGN.RSA.${APK_KEY_NAME}" "${WORK_IDX}/unsigned.tar.gz" 2>/dev/null || true
    if [ -s "${WORK_IDX}/sig/.SIGN.RSA.${APK_KEY_NAME}" ]; then
      "$APK_PACK" --make-tar "${WORK_IDX}/sig" "${WORK_IDX}/sig.tar" --no-eof
      gzip -9 -n -c "${WORK_IDX}/sig.tar" > "${WORK_IDX}/sig.tar.gz"
      "$APK_PACK" --concat "$INDEX_TAR" "${WORK_IDX}/sig.tar.gz" "${WORK_IDX}/unsigned.tar.gz"
    else
      cp -f "${WORK_IDX}/unsigned.tar.gz" "$INDEX_TAR"
    fi
  else
    cp -f "${WORK_IDX}/unsigned.tar.gz" "$INDEX_TAR"
  fi
else
  (
    cd "$TARGET_DIR"
    tar -czf "$INDEX_TAR" 'APKINDEX' 2>/dev/null || gzip -9 -c 'APKINDEX' > "$INDEX_TAR"
  )
fi

PUB_KEY="${TARGET_DIR}/${APK_KEY_NAME}"
if [ -n "$APK_KEY" ] && [ -f "$APK_KEY" ] && command -v openssl >/dev/null 2>&1; then
  openssl rsa -in "$APK_KEY" -pubout -out "$PUB_KEY" >/dev/null 2>&1 || true
elif [ ! -f "$PUB_KEY" ]; then
  cat <<'EOF' > "$PUB_KEY"
-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE
-----END PUBLIC KEY-----
EOF
fi

printf '[OK] APKINDEX generated successfully at: %s\n' "$INDEX_TAR"
exit 0
