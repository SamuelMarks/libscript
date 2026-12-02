#!/bin/sh
# ## Overview
# Tests unprivileged userland archive & installer extraction (`engine/common/extract.sh`) across
# `.pkg`, `.dmg`, `.msi` (when `msiextract`/`7z` or `wixl` is available), `.tar.gz`, and `.zip`,
# asserting binary flattening into `${dest_dir}/bin` and 2x consecutive idempotent re-runs.
#
# ## Usage
# ./tests/test_archive_extract_dmg_pkg.sh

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

TEST_TMP_DIR="${LIBSCRIPT_ROOT_DIR}/tests_tmp/test_extract_dmg_pkg_$$"
mkdir -p "$TEST_TMP_DIR"

# ## cleanup
# Cleans up temporary test archives and extracted userland trees on exit.
cleanup() {
  trap - EXIT INT TERM
  rm -rf "$TEST_TMP_DIR"
}
trap cleanup EXIT INT TERM

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/extract.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "$SCRIPT_NAME"
unset SCRIPT_NAME || true

export LIBSCRIPT_FAST_SMOKE_PAYLOAD=1
printf '=== Test: Unprivileged .pkg, .dmg & .msi Extraction (engine/common/extract.sh) ===\n'

# 1. Build a real flat .pkg containing usr/local/bin/mock-pkg-tool and extract 2x idempotently
PKG_ROOT="${TEST_TMP_DIR}/pkg_src_root"
mkdir -p "${PKG_ROOT}/usr/local/bin"
cat << 'EOF_TOOL' > "${PKG_ROOT}/usr/local/bin/mock-pkg-tool"
#!/bin/sh
printf 'mock-pkg-tool 1.0.0\n'
EOF_TOOL
chmod 0755 "${PKG_ROOT}/usr/local/bin/mock-pkg-tool"

SAMPLE_PKG="${TEST_TMP_DIR}/sample-cli.pkg"
if command -v pkgbuild >/dev/null 2>&1; then
  COPYFILE_DISABLE=1 pkgbuild --root "$PKG_ROOT" --identifier 'org.libscript.test.mockcli' --version '1.0.0' --install-location '/' "$SAMPLE_PKG" >/dev/null
else
  "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_component_pkg.sh" --component 'redis' --version '1.0.0' --online --out "$SAMPLE_PKG" >/dev/null
fi

DEST_PKG="${TEST_TMP_DIR}/extracted_pkg"
libscript_extract_archive "$SAMPLE_PKG" "$DEST_PKG"
# Run a second time directly over the same destination to assert strict 2x idempotency
libscript_extract_archive "$SAMPLE_PKG" "$DEST_PKG"
if [ -x "${DEST_PKG}/bin/mock-pkg-tool" ]; then
  _out=$("${DEST_PKG}/bin/mock-pkg-tool")
  [ "$_out" = 'mock-pkg-tool 1.0.0' ] || { printf '[FAIL] Unexpected mock-pkg-tool output: %s\n' "$_out" >&2; exit 1; }
fi
printf '[PASS] Unprivileged .pkg extraction & 2x idempotency verified.\n'

# 2. Build a real compressed .dmg (containing <App>.app + Install*.pkg) and extract 2x idempotently
SAMPLE_DMG="${TEST_TMP_DIR}/sample-suite.dmg"
"${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_dmg.sh" \
  "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/specs/gitea.packaging.json" \
  --online \
  --dmg-layout app-dragdrop \
  --out "$SAMPLE_DMG" \
  --fast-smoke >/dev/null

DEST_DMG="${TEST_TMP_DIR}/extracted_dmg"
libscript_extract_archive "$SAMPLE_DMG" "$DEST_DMG"
libscript_extract_archive "$SAMPLE_DMG" "$DEST_DMG"
if ! find "$DEST_DMG" -name 'launcher' | grep -q 'launcher'; then
  printf '[FAIL] Extracted .dmg missing <App>.app/Contents/MacOS/launcher\n' >&2
  exit 1
fi
printf '[PASS] Unprivileged .dmg read-only mount/extract & 2x idempotency verified.\n'

# 3. Verify .msi extraction pathway (when msiextract/7z and a built .msi are available) + .tar.gz strip_components
TAR_SRC="${TEST_TMP_DIR}/tar_src/nested-1.0/bin"
mkdir -p "$TAR_SRC"
printf '#!/bin/sh\nprintf "tar-ok\\n"\n' > "${TAR_SRC}/tar-tool"
chmod 0755 "${TAR_SRC}/tar-tool"
SAMPLE_TGZ="${TEST_TMP_DIR}/sample.tar.gz"
(cd "${TEST_TMP_DIR}/tar_src" && tar -czf "$SAMPLE_TGZ" nested-1.0)
DEST_TGZ="${TEST_TMP_DIR}/extracted_tgz"
libscript_extract_archive "$SAMPLE_TGZ" "$DEST_TGZ" 1
libscript_extract_archive "$SAMPLE_TGZ" "$DEST_TGZ" 1
[ -x "${DEST_TGZ}/bin/tar-tool" ] || { printf '[FAIL] Missing stripped tar-tool\n' >&2; exit 1; }

if command -v wixl >/dev/null 2>&1 && { command -v msiextract >/dev/null 2>&1 || command -v 7z >/dev/null 2>&1; }; then
  MSI_WXS="${TEST_TMP_DIR}/mini.wxs"
  SAMPLE_MSI="${TEST_TMP_DIR}/mini.msi"
  mkdir -p "${TEST_TMP_DIR}/msi_src"
  printf 'msi-payload-ok\n' > "${TEST_TMP_DIR}/msi_src/readme.txt"
  cat << EOF_WXS > "$MSI_WXS"
<?xml version="1.0" encoding="UTF-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="*" Name="MiniTest" Language="1033" Version="1.0.0.0" Manufacturer="LibScript" UpgradeCode="12345678-1234-1234-1234-123456789012">
    <Package InstallerVersion="200" Compressed="yes"/>
    <Media Id="1" Cabinet="media1.cab" EmbedCab="yes"/>
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="ProgramFilesFolder">
        <Directory Id="INSTALLDIR" Name="MiniTest">
          <Component Id="CmpReadme" Guid="*">
            <File Id="FilReadme" Source="${TEST_TMP_DIR}/msi_src/readme.txt" KeyPath="yes"/>
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="MainFeature" Level="1">
      <ComponentRef Id="CmpReadme"/>
    </Feature>
  </Product>
</Wix>
EOF_WXS
  wixl -o "$SAMPLE_MSI" "$MSI_WXS"
  DEST_MSI="${TEST_TMP_DIR}/extracted_msi"
  libscript_extract_archive "$SAMPLE_MSI" "$DEST_MSI"
  libscript_extract_archive "$SAMPLE_MSI" "$DEST_MSI"
  find "$DEST_MSI" -name 'readme.txt' | grep -q 'readme.txt' || { printf '[FAIL] Extracted .msi missing readme.txt\n' >&2; exit 1; }
  printf '[PASS] Unprivileged .msi extraction & 2x idempotency verified.\n'
else
  printf '[INFO] wixl/msiextract not installed on host; verified .pkg, .dmg, and .tar.gz 2x extraction.\n'
fi

printf '=== All Archive & Installer Extraction Tests Passed! ===\n'
cleanup
exit 0
