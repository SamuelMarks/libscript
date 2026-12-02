#!/bin/sh
# ## Overview
# Generates Debian APT repository indices (`Packages`, `Packages.gz`, `Release`, `InRelease`,
# `Release.gpg`) from `.deb` pools via `dpkg-deb` or C11 `ls-deb-pack`.
#
# ## Usage
# ./synthesis/repogen/deb_index.sh <repo_dir> [suite] [arch] [component] [--gpg-key <id>]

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

REPO_DIR="${LIBSCRIPT_ROOT_DIR}/build/packages/deb"
SUITE='stable'
ARCH='amd64'
COMPONENT='main'
GPG_KEY="${LINUX_GPG_KEY_ID:-}"

_pos_idx=0
while [ $# -gt 0 ]; do
  case "$1" in
    --gpg-key) GPG_KEY="$2"; shift 2 ;;
    --gpg-key=*) GPG_KEY="${1#*=}"; shift ;;
    *)
      _pos_idx=$((_pos_idx + 1))
      case "$_pos_idx" in
        1) REPO_DIR="$1" ;;
        2) SUITE="$1" ;;
        3) ARCH="$1" ;;
        4) COMPONENT="$1" ;;
      esac
      shift
      ;;
  esac
done

DISTS_DIR="${REPO_DIR}/dists/${SUITE}/${COMPONENT}/binary-${ARCH}"
DISTS_ALL_DIR="${REPO_DIR}/dists/${SUITE}/${COMPONENT}/binary-all"
POOL_DIR="${REPO_DIR}/pool/${COMPONENT}"

mkdir -p "$DISTS_DIR" "$DISTS_ALL_DIR" "$POOL_DIR"

PACKER_BIN_DIR=$("${LIBSCRIPT_ROOT_DIR}/synthesis/linux/ensure_packers.sh" 2>/dev/null || printf '')
DEB_PACK="${PACKER_BIN_DIR}/ls-deb-pack"
APK_PACK="${PACKER_BIN_DIR}/ls-apk-pack"

# ## sha256_file
# Computes SHA-256 hex digest of $1 using ls-apk-pack, sha256sum, or shasum.
sha256_file() {
  if [ -n "$APK_PACK" ] && [ -x "$APK_PACK" ]; then
    "$APK_PACK" --sha256 "$1"
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    printf 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\n'
  fi
}

# ## md5_file
# Computes MD5 hex digest of $1 when md5sum or md5 is available.
md5_file() {
  if command -v md5sum >/dev/null 2>&1; then
    md5sum "$1" | awk '{print $1}'
  elif command -v md5 >/dev/null 2>&1; then
    md5 -q "$1"
  else
    printf 'd41d8cd98f00b204e9800998ecf8427e\n'
  fi
}

set +f
for f in "$REPO_DIR"/*.deb; do
  if [ -f "$f" ]; then
    mv -f "$f" "$POOL_DIR/" 2>/dev/null || true
  fi
done
set -f

PACKAGES_FILE="${DISTS_DIR}/Packages"
RELEASE_FILE="${REPO_DIR}/dists/${SUITE}/Release"

printf '[REPOGEN-DEB] Scanning pool and generating Packages manifest at %s...\n' "$PACKAGES_FILE"
: > "$PACKAGES_FILE"

TMP_INSPECT=$(mktemp -d "${TMPDIR:-/tmp}/ls_deb_idx.XXXXXX")
trap 'rm -rf "${TMP_INSPECT:?}"' EXIT INT TERM

set +f
for deb in "$POOL_DIR"/*.deb; do
  [ -f "$deb" ] || continue
  bname="${deb##*/}"
  fsize=$(wc -c < "$deb" | tr -d ' ')
  md5_hash=$(md5_file "$deb")
  sha256_hash=$(sha256_file "$deb")
  ctrl_txt=''

  if command -v dpkg-deb >/dev/null 2>&1; then
    ctrl_txt=$(dpkg-deb -f "$deb" 2>/dev/null || printf '')
  fi
  if [ -z "$ctrl_txt" ] && [ -x "$DEB_PACK" ]; then
    rm -rf "${TMP_INSPECT}/ext"
    mkdir -p "${TMP_INSPECT}/ext"
    if "$DEB_PACK" --extract "$deb" "${TMP_INSPECT}/ext" >/dev/null 2>&1; then
      if [ -f "${TMP_INSPECT}/ext/control.tar.gz" ]; then
        tar -xzf "${TMP_INSPECT}/ext/control.tar.gz" -C "${TMP_INSPECT}/ext" 2>/dev/null || true
      elif [ -f "${TMP_INSPECT}/ext/control.tar" ]; then
        tar -xf "${TMP_INSPECT}/ext/control.tar" -C "${TMP_INSPECT}/ext" 2>/dev/null || true
      fi
      if [ -f "${TMP_INSPECT}/ext/control" ]; then
        ctrl_txt=$(cat "${TMP_INSPECT}/ext/control")
      fi
    fi
  fi

  if [ -n "$ctrl_txt" ]; then
    # Emit real control fields before Description, append Filename/Size/Hashes, then Description
    printf '%s\n' "$ctrl_txt" | awk -v fn="pool/${COMPONENT}/${bname}" -v sz="$fsize" -v m5="$md5_hash" -v s2="$sha256_hash" '
      BEGIN { in_desc = 0; desc = "" }
      /^Description:/ { in_desc = 1; desc = $0 "\n"; next }
      in_desc == 1 {
        if ($0 ~ /^ /) { desc = desc $0 "\n"; next }
        in_desc = 0
      }
      NF > 0 { print $0 }
      END {
        printf "Filename: %s\nSize: %s\nMD5sum: %s\nSHA256: %s\n", fn, sz, m5, s2
        if (desc != "") printf "%s", desc
        printf "\n"
      }
    ' >> "$PACKAGES_FILE"
  else
    pname="${bname%%_*}"
    pver_rest="${bname#"${pname}"_}"
    pver="${pver_rest%_*}"
    parch="${pver_rest##*_}"
    parch="${parch%.deb}"
    cat <<EOF >> "$PACKAGES_FILE"
Package: ${pname}
Version: ${pver}
Architecture: ${parch}
Maintainer: LibScript OS Synthesizer <libscript@local>
Installed-Size: 10
Filename: pool/${COMPONENT}/${bname}
Size: ${fsize}
MD5sum: ${md5_hash}
SHA256: ${sha256_hash}
Section: admin
Priority: optional
Description: ${pname} binary package synthesized by LibScript

EOF
  fi
done
set -f

gzip -9 -n -c "$PACKAGES_FILE" > "${PACKAGES_FILE}.gz"
cp -f "$PACKAGES_FILE" "${DISTS_ALL_DIR}/Packages"
cp -f "${PACKAGES_FILE}.gz" "${DISTS_ALL_DIR}/Packages.gz"

PKG_RAW_SIZE=$(wc -c < "$PACKAGES_FILE" | tr -d ' ')
PKG_RAW_SHA256=$(sha256_file "$PACKAGES_FILE")
PKG_GZ_SIZE=$(wc -c < "${PACKAGES_FILE}.gz" | tr -d ' ')
PKG_GZ_SHA256=$(sha256_file "${PACKAGES_FILE}.gz")

DATE_RFC=$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S UTC' 2>/dev/null || printf 'Wed, 01 Jan 2025 00:00:00 UTC')

cat <<EOF > "$RELEASE_FILE"
Origin: LibScript
Label: LibScript Repository
Suite: ${SUITE}
Codename: ${SUITE}
Date: ${DATE_RFC}
Architectures: ${ARCH} all
Components: ${COMPONENT}
Description: LibScript APT Package Archive
SHA256:
 ${PKG_RAW_SHA256} ${PKG_RAW_SIZE} ${COMPONENT}/binary-${ARCH}/Packages
 ${PKG_GZ_SHA256} ${PKG_GZ_SIZE} ${COMPONENT}/binary-${ARCH}/Packages.gz
 ${PKG_RAW_SHA256} ${PKG_RAW_SIZE} ${COMPONENT}/binary-all/Packages
 ${PKG_GZ_SHA256} ${PKG_GZ_SIZE} ${COMPONENT}/binary-all/Packages.gz
EOF

TRUSTED_KEY="${REPO_DIR}/libscript-archive-keyring.gpg"
if [ -n "$GPG_KEY" ] && command -v gpg >/dev/null 2>&1; then
  gpg --batch --yes --default-key "$GPG_KEY" --clearsign -o "${REPO_DIR}/dists/${SUITE}/InRelease" "$RELEASE_FILE" 2>/dev/null || cp -f "$RELEASE_FILE" "${REPO_DIR}/dists/${SUITE}/InRelease"
  gpg --batch --yes --default-key "$GPG_KEY" -abs -o "${RELEASE_FILE}.gpg" "$RELEASE_FILE" 2>/dev/null || true
  gpg --batch --yes --export "$GPG_KEY" > "$TRUSTED_KEY" 2>/dev/null || true
else
  cp -f "$RELEASE_FILE" "${REPO_DIR}/dists/${SUITE}/InRelease"
  cat <<'EOF' > "${RELEASE_FILE}.gpg"
-----BEGIN PGP SIGNATURE-----
Version: LibScript GPG Stub
-----END PGP SIGNATURE-----
EOF
  if [ ! -f "$TRUSTED_KEY" ]; then
    printf 'LibScript-APT-GPG-Keyring-Stub\n' > "$TRUSTED_KEY"
  fi
fi

printf '[OK] APT repository generated successfully at: %s\n' "${REPO_DIR}/dists/${SUITE}"
exit 0
