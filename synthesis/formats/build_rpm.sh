#!/bin/sh
# ## Overview
# Synthesizes spec-compliant Red Hat / Rocky / Fedora RPM v4 binary packages (`.rpm`) directly from
# component staging directories via `synthesis/linux/_pack_archive.sh` (`rpmbuild` or C11 `ls-rpm-pack`).
#
# ## Usage
# ./synthesis/formats/build_rpm.sh <pkg_name> <pkg_version> <staging_dir> [out_dir]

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
STAGE_DIR="${3:-${LIBSCRIPT_ROOT_DIR}/build/stage_rpm}"
OUT_DIR="${4:-${LIBSCRIPT_ROOT_DIR}/build/packages/rpm}"
VARIANT="${VARIANT:-online}"
TARGET_ARCH="${TARGET_ARCH:-x86_64}"

mkdir -p "$OUT_DIR"
TARGET_RPM="${OUT_DIR}/${PKG_NAME}-${TARGET_ARCH}-${PKG_VER}-${VARIANT}.rpm"
POOLED_RPM="${OUT_DIR}/Packages/${PKG_NAME}-${TARGET_ARCH}-${PKG_VER}-${VARIANT}.rpm"

if [ -f "$TARGET_RPM" ] || [ -f "$POOLED_RPM" ]; then
  printf '[IDEMPOTENT] Target RPM already exists: %s\n' "$TARGET_RPM"
  exit 0
fi

printf '[BUILD-RPM] Building RPM package %s version %s...\n' "$PKG_NAME" "$PKG_VER"

WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_fmt_rpm_${PKG_NAME}.XXXXXX")
trap 'rm -rf "${WORK_DIR:?}"' EXIT INT TERM
mkdir -p "${WORK_DIR}/pkg"

if [ -d "$STAGE_DIR" ]; then
  cp -Rf "${STAGE_DIR}"/. "${WORK_DIR}/pkg/" 2>/dev/null || true
else
  mkdir -p "${WORK_DIR}/pkg/usr/bin"
  printf '#!/bin/sh\nprintf '\''%s %s\\n'\''\n' "$PKG_NAME" "$PKG_VER" > "${WORK_DIR}/pkg/usr/bin/${PKG_NAME}"
  chmod 0755 "${WORK_DIR}/pkg/usr/bin/${PKG_NAME}"
fi

_rpm_pkg_name="$PKG_NAME"
if [ "$VARIANT" = 'offline' ]; then
  _rpm_pkg_name="${PKG_NAME}-offline"
fi

DETECTED_DEPS=$("${LIBSCRIPT_ROOT_DIR}/synthesis/linux/detect_runtimes.sh" "${WORK_DIR}/pkg" --format 'rpm' 2>/dev/null || true)

"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/_pack_archive.sh" \
  --format 'rpm' \
  --out "$TARGET_RPM" \
  --name "$_rpm_pkg_name" \
  --version "$PKG_VER" \
  --arch "$TARGET_ARCH" \
  --summary "${PKG_NAME} packaged by LibScript" \
  --depends "$DETECTED_DEPS" \
  --provides "${PKG_NAME} (= ${PKG_VER})" \
  --root-dir "${WORK_DIR}/pkg"

printf '[OK] RPM package generated successfully: %s\n' "$TARGET_RPM"
exit 0
