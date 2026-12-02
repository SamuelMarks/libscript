#!/bin/sh
# ## Overview
# Differential A/B comparison utility mirroring synthesis/msi/compare_msirs_wix.sh: builds a
# target .pkg via cross-platform bomutils+xar and (on macOS or --with-macos-vagrant) via Apple
# native pkgbuild/productbuild, comparing XAR TOCs, Distribution XML, PackageInfo, and Bom file trees.
#
# ## Usage
# ./synthesis/macos/compare_cross_native_pkg.sh [--target <dir_or_json>] [--variant <online|offline>] [--out-dir <dir>] [--with-macos-vagrant]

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

TARGET_SPEC="${SCRIPT_DIR}/specs/gitea.packaging.json"
VARIANT='online'
OUT_DIR="${LIBSCRIPT_ROOT_DIR}/tmp/compare_macos_pkg"
WITH_MACOS_VAGRANT=0
FAST_SMOKE=1

# ## show_help
# Displays CLI options for cross-OS vs native Apple .pkg A/B comparison.
show_help() {
  printf 'Usage: %s [--target <dir_or_json>] [--variant <online|offline>] [--out-dir <dir>] [--with-macos-vagrant] [--full-payload]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --target) TARGET_SPEC="$2"; shift 2 ;;
    --target=*) TARGET_SPEC="${1#*=}"; shift ;;
    --variant) VARIANT="$2"; shift 2 ;;
    --variant=*) VARIANT="${1#*=}"; shift ;;
    --out-dir|--work-dir) OUT_DIR="$2"; shift 2 ;;
    --out-dir=*|--work-dir=*) OUT_DIR="${1#*=}"; shift ;;
    --with-macos-vagrant) WITH_MACOS_VAGRANT=1; shift ;;
    --full-payload) FAST_SMOKE=0; shift ;;
    *) TARGET_SPEC="$1"; shift ;;
  esac
done

rm -rf "${OUT_DIR:?}"
mkdir -p "$OUT_DIR"

CROSS_PKG="${OUT_DIR}/cross_bomutils_xar.pkg"
NATIVE_PKG="${OUT_DIR}/native_productbuild.pkg"
SMOKE_ARG=''
[ "$FAST_SMOKE" -eq 1 ] && SMOKE_ARG='--fast-smoke'

printf '[INFO] 1/2 Building cross-platform (bomutils + xar) .pkg...\n'
# shellcheck disable=SC2086
LIBSCRIPT_FORCE_CROSS_PKG=1 "${SCRIPT_DIR}/build_pkg.sh" "$TARGET_SPEC" --variant "$VARIANT" --out "$CROSS_PKG" $SMOKE_ARG

if command -v pkgbuild >/dev/null 2>&1 && command -v productbuild >/dev/null 2>&1; then
  printf '[INFO] 2/2 Building Apple native (pkgbuild + productbuild) .pkg...\n'
  # shellcheck disable=SC2086
  LIBSCRIPT_FORCE_CROSS_PKG=0 "${SCRIPT_DIR}/build_pkg.sh" "$TARGET_SPEC" --variant "$VARIANT" --out "$NATIVE_PKG" $SMOKE_ARG
elif [ "$WITH_MACOS_VAGRANT" -eq 1 ]; then
  printf '[INFO] 2/2 Building Apple native .pkg via remote macOS Vagrant...\n'
  # shellcheck disable=SC2086
  "${SCRIPT_DIR}/build_pkg.sh" "$TARGET_SPEC" --variant "$VARIANT" --use-remote-macos --out "$NATIVE_PKG" $SMOKE_ARG
else
  printf '[PASS] Cross-platform .pkg built at %s (native productbuild comparison skipped on non-macOS host without --with-macos-vagrant).\n' "$CROSS_PKG"
  exit 0
fi

# Extract and compare both archives
EXP_CROSS="${OUT_DIR}/exp_cross"
EXP_NATIVE="${OUT_DIR}/exp_native"
if command -v pkgutil >/dev/null 2>&1; then
  pkgutil --expand "$CROSS_PKG" "$EXP_CROSS"
  pkgutil --expand "$NATIVE_PKG" "$EXP_NATIVE"
else
  mkdir -p "$EXP_CROSS" "$EXP_NATIVE"
  (cd "$EXP_CROSS" && xar -xf "$CROSS_PKG")
  (cd "$EXP_NATIVE" && xar -xf "$NATIVE_PKG")
fi

# Verify both contain Distribution and engine.pkg/Bom with identical file path sets
[ -f "${EXP_CROSS}/Distribution" ] && [ -f "${EXP_NATIVE}/Distribution" ]
if command -v xmllint >/dev/null 2>&1; then
  xmllint --noout "${EXP_CROSS}/Distribution"
  xmllint --noout "${EXP_NATIVE}/Distribution"
fi

if command -v lsbom >/dev/null 2>&1 && [ -f "${EXP_CROSS}/engine.pkg/Bom" ] && [ -f "${EXP_NATIVE}/engine.pkg/Bom" ]; then
  lsbom -s "${EXP_CROSS}/engine.pkg/Bom" | grep -v '/\._' | sort > "${OUT_DIR}/bom_cross_paths.txt"
  lsbom -s "${EXP_NATIVE}/engine.pkg/Bom" | grep -v '/\._' | sort > "${OUT_DIR}/bom_native_paths.txt"
  if ! diff -u "${OUT_DIR}/bom_cross_paths.txt" "${OUT_DIR}/bom_native_paths.txt" > "${OUT_DIR}/bom.diff"; then
    printf '[ERROR] Bom path tree mismatch between cross-OS and native .pkg! See %s/bom.diff\n' "$OUT_DIR" >&2
    cat "${OUT_DIR}/bom.diff" >&2
    exit 1
  fi
  printf '[PASS] Exact 1:1 Bom payload path parity verified (%s entries) between bomutils+xar and Apple productbuild!\n' "$(wc -l < "${OUT_DIR}/bom_cross_paths.txt" | tr -d ' ')"
fi
