#!/bin/sh
# ## Overview
# Synthesizes spec-compliant Debian 2.0 `ar` binary packages (`.deb`) directly from
# component staging directories via `synthesis/linux/_pack_archive.sh` (`dpkg-deb` or C11 `ls-deb-pack`).
#
# ## Usage
# ./synthesis/formats/build_deb.sh <pkg_name> <pkg_version> <staging_dir> [out_dir]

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

PKG_NAME="${1:-sample-pkg}"
PKG_VER="${2:-1.0.0}"
STAGE_DIR="${3:-${LIBSCRIPT_ROOT_DIR}/build/stage_deb}"
OUT_DIR="${4:-${LIBSCRIPT_ROOT_DIR}/build/packages/deb}"
VARIANT="${VARIANT:-online}"
TARGET_ARCH="${TARGET_ARCH:-amd64}"

mkdir -p "$OUT_DIR"
_debian_pkg_name="$PKG_NAME"
if [ "$VARIANT" = 'offline' ]; then
  _debian_pkg_name="${PKG_NAME}-offline"
fi
TARGET_DEB="${OUT_DIR}/${_debian_pkg_name}_${PKG_VER}_${TARGET_ARCH}.deb"
POOLED_DEB="${OUT_DIR}/pool/main/${_debian_pkg_name}_${PKG_VER}_${TARGET_ARCH}.deb"

if [ -f "$TARGET_DEB" ] || [ -f "$POOLED_DEB" ]; then
  printf '[IDEMPOTENT] Target DEB already exists: %s\n' "$TARGET_DEB"
  exit 0
fi

printf '[BUILD-DEB] Building Debian package %s version %s...\n' "$PKG_NAME" "$PKG_VER"

WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_fmt_deb_${PKG_NAME}.XXXXXX")
trap 'rm -rf "${WORK_DIR:?}"' EXIT INT TERM
mkdir -p "${WORK_DIR}/data"

if [ -d "$STAGE_DIR" ]; then
  cp -Rf "${STAGE_DIR}"/. "${WORK_DIR}/data/" 2>/dev/null || true
else
  mkdir -p "${WORK_DIR}/data/usr/bin"
  printf '#!/bin/sh\nprintf '\''%s %s\\n'\''\n' "$PKG_NAME" "$PKG_VER" > "${WORK_DIR}/data/usr/bin/${PKG_NAME}"
  chmod 0755 "${WORK_DIR}/data/usr/bin/${PKG_NAME}"
fi

DETECTED_DEPS=$("${LIBSCRIPT_ROOT_DIR}/synthesis/linux/detect_runtimes.sh" "${WORK_DIR}/data" --format 'deb' 2>/dev/null || true)

"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/_pack_archive.sh" \
  --format 'deb' \
  --out "$TARGET_DEB" \
  --name "$_debian_pkg_name" \
  --version "$PKG_VER" \
  --arch "$TARGET_ARCH" \
  --summary "${PKG_NAME} synthesized by LibScript" \
  --depends "$DETECTED_DEPS" \
  --provides "${PKG_NAME}" \
  --root-dir "${WORK_DIR}/data"

printf '[OK] Debian package generated successfully: %s\n' "$TARGET_DEB"
exit 0
