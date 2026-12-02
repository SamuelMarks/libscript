#!/bin/sh
# ## Overview
# Unit and integration tests for cross-platform packaging branding assets.
#
# ## Usage
# ./tests/test_packaging_branding.sh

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

TEST_TMP_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_branding_$$"
mkdir -p "$TEST_TMP_DIR"

# ## cleanup
# Cleans up temporary test artifacts upon exit or preserves them on error.
cleanup() {
  trap - EXIT INT TERM
  rm -rf "$TEST_TMP_DIR"
}
trap cleanup EXIT INT TERM

printf '=== Testing Cross-Platform Installer Branding ===\n'

# 1. Setup mock assets
echo "Custom Enterprise License Agreement terms" > "$TEST_TMP_DIR/CUSTOM_LICENSE.txt"
touch "$TEST_TMP_DIR/custom_icon.ico"
touch "$TEST_TMP_DIR/banner_top.bmp"
touch "$TEST_TMP_DIR/banner_side.bmp"

export APP_NAME='BrandApp'
export APP_VERSION='2.5.0'
export APP_PUBLISHER='BrandCorp'
export PRODUCT_CODE="*"
export UPGRADE_CODE='12345678-1234-5678-1234-567812345678'
export OUT_FILE="$TEST_TMP_DIR/BrandApp"
export ICON_PATH="$TEST_TMP_DIR/custom_icon.ico"
export BANNER_TOP_PATH="$TEST_TMP_DIR/banner_top.bmp"
export BANNER_SIDE_PATH="$TEST_TMP_DIR/banner_side.bmp"
export LICENSE_PATH="$TEST_TMP_DIR/CUSTOM_LICENSE.txt"

# 2. Test Inno Setup generation
INNO_FILE="${TEST_TMP_DIR}/BrandApp.iss"
"${LIBSCRIPT_ROOT_DIR}/synthesis/msi/template_inno.sh" > "$INNO_FILE"
grep -q "WizardSmallImageFile=$BANNER_TOP_PATH" "$INNO_FILE" || { echo "[FAIL] Inno missing WizardSmallImageFile"; exit 1; }
grep -q "WizardImageFile=$BANNER_SIDE_PATH" "$INNO_FILE" || { echo "[FAIL] Inno missing WizardImageFile"; exit 1; }
grep -q "LicenseFile=$LICENSE_PATH" "$INNO_FILE" || { echo "[FAIL] Inno missing LicenseFile"; exit 1; }
printf '[PASS] Inno Setup branding assertions passed\n'

# 3. Test NSIS generation
NSIS_FILE="${TEST_TMP_DIR}/BrandApp.nsi"
"${LIBSCRIPT_ROOT_DIR}/synthesis/msi/template_nsis.sh" > "$NSIS_FILE"
grep -q "!define MUI_HEADERIMAGE_BITMAP" "$NSIS_FILE" || { echo "[FAIL] NSIS missing MUI_HEADERIMAGE_BITMAP"; exit 1; }
grep -q "!define MUI_WELCOMEFINISHPAGE_BITMAP" "$NSIS_FILE" || { echo "[FAIL] NSIS missing MUI_WELCOMEFINISHPAGE_BITMAP"; exit 1; }
grep -q "Page license" "$NSIS_FILE" || { echo "[FAIL] NSIS missing Page license"; exit 1; }
printf '[PASS] NSIS branding assertions passed\n'

# 4. Test WiX MSI generation
WXS_FILE="${TEST_TMP_DIR}/BrandApp.wxs"
"${LIBSCRIPT_ROOT_DIR}/synthesis/msi/template_msi.sh" "${LIBSCRIPT_ROOT_DIR}/workloads/apps/wordpress" --out "$WXS_FILE"
grep -q 'Dialog Id="Dlg_DatabaseConfig"' "$WXS_FILE" || { echo "[FAIL] MSI missing Dlg_DatabaseConfig"; exit 1; }
grep -q 'PROP_APP_IDENTIFIER' "$WXS_FILE" || { echo "[FAIL] MSI missing PROP_APP_IDENTIFIER"; exit 1; }
printf '[PASS] WiX MSI branding assertions passed\n'

# 4b. Test macOS .pkg & .dmg Branding Synthesis
MACOS_BRAND_DIR="${TEST_TMP_DIR}/macos_brand"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/synthesize_branding.sh" "${LIBSCRIPT_ROOT_DIR}/workloads/apps/wordpress" --output-dir "$MACOS_BRAND_DIR" >/dev/null
for _mfile in \
  app.icns \
  volume.icns \
  shortcut.icns \
  installer_background.png \
  installer_background_dark.png \
  dmg_background.png \
  sla_license.plist \
  sla.r \
  Resources/en.lproj/welcome.html \
  Resources/en.lproj/license.html \
  Resources/en.lproj/license.rtf \
  Resources/en.lproj/conclusion.html; do
  if [ ! -s "${MACOS_BRAND_DIR}/${_mfile}" ]; then
    printf '[FAIL] Missing or empty macOS branding asset: %s\n' "$_mfile" >&2
    exit 1
  fi
done
_icns_magic=$(od -An -tx1 -N4 "${MACOS_BRAND_DIR}/app.icns" | tr -d ' \n')
[ "$_icns_magic" = '69636e73' ] || { printf '[FAIL] Invalid .icns magic header: %s\n' "$_icns_magic" >&2; exit 1; }
_png_magic=$(od -An -tx1 -N4 "${MACOS_BRAND_DIR}/installer_background.png" | tr -d ' \n')
[ "$_png_magic" = '89504e47' ] || { printf '[FAIL] Invalid .png magic header: %s\n' "$_png_magic" >&2; exit 1; }

DIST_XML="${TEST_TMP_DIR}/Distribution.xml"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/template_pkg.sh" "${LIBSCRIPT_ROOT_DIR}/workloads/apps/wordpress" --out "$DIST_XML" >/dev/null
grep -q '<background ' "$DIST_XML" || { printf '[FAIL] Distribution.xml missing <background>\n' >&2; exit 1; }
grep -q '<background-darkAqua ' "$DIST_XML" || { printf '[FAIL] Distribution.xml missing <background-darkAqua>\n' >&2; exit 1; }
grep -q '<welcome ' "$DIST_XML" || { printf '[FAIL] Distribution.xml missing <welcome>\n' >&2; exit 1; }
grep -q '<license ' "$DIST_XML" || { printf '[FAIL] Distribution.xml missing <license>\n' >&2; exit 1; }
grep -q '<conclusion ' "$DIST_XML" || { printf '[FAIL] Distribution.xml missing <conclusion>\n' >&2; exit 1; }
printf '[PASS] macOS .pkg & .dmg branding synthesis assertions passed\n'

# 4c. Test Linux .deb, .rpm, & .apk Branding, DEP-5 Copyright, .desktop, & Debconf Synthesis
LINUX_BRAND_DIR="${TEST_TMP_DIR}/linux_brand"
"${LIBSCRIPT_ROOT_DIR}/synthesis/linux/synthesize_branding.sh" "${LIBSCRIPT_ROOT_DIR}/workloads/apps/wordpress" --output-dir "$LINUX_BRAND_DIR" >/dev/null
for _lfile in \
  copyright \
  LICENSE.txt \
  spdx_expression.txt \
  welcome.txt \
  conclusion.txt; do
  if [ ! -s "${LINUX_BRAND_DIR}/${_lfile}" ]; then
    printf '[FAIL] Missing or empty Linux branding asset: %s\n' "$_lfile" >&2
    exit 1
  fi
done
grep -q 'copyright-format/1.0' "${LINUX_BRAND_DIR}/copyright" || { printf '[FAIL] Linux copyright missing DEP-5 header\n' >&2; exit 1; }
set +f
_desk_found=0
for _df in "${LINUX_BRAND_DIR}"/applications/*.desktop; do
  if [ -f "$_df" ] && grep -q '^\[Desktop Entry\]' "$_df"; then
    _desk_found=1
  fi
done
set -f
[ "$_desk_found" -eq 1 ] || { printf '[FAIL] Linux branding missing freedesktop.org .desktop launcher\n' >&2; exit 1; }
printf '[PASS] Linux .deb, .rpm, & .apk branding synthesis assertions passed\n'

# 5. Verify companion cc0-assets branding assets if repository is present
if [ -d "${LIBSCRIPT_ROOT_DIR}/../cc0-assets/libscript" ]; then
  for _asset in \
    openedx/assets/openedx.ico \
    openedx/assets/openedx_banner_side.bmp \
    openedx/assets/openedx_banner_top.bmp \
    openedx/assets/openedx_eula.rtf \
    openedx/assets/openedx_lms.ico \
    openedx/assets/openedx_studio.ico \
    wordpress/assets/wordpress.ico \
    wordpress/assets/wordpress_backup.ico \
    wordpress/assets/wordpress_banner_side.bmp \
    wordpress/assets/wordpress_banner_top.bmp \
    wordpress/assets/wordpress_cli.ico \
    wordpress/assets/wordpress_db.ico \
    wordpress/assets/wordpress_eula.rtf \
    wordpress/assets/wordpress_health.ico; do
    if [ ! -s "${LIBSCRIPT_ROOT_DIR}/../cc0-assets/libscript/${_asset}" ]; then
      printf '[FAIL] Missing or empty cc0-assets file: %s\n' "${_asset}" >&2
      exit 1
    fi
  done
  printf '[PASS] Companion cc0-assets branding assets verified\n'
fi

printf '=== All branding tests completed successfully! ===\n'
cleanup
exit 0
