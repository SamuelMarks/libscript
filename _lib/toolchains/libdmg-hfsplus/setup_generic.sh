#!/bin/sh
# ## Overview
# Generic setup script for the libdmg-hfsplus component implementing the Version Manager Contract.
#
# ## Usage
# This script is typically called internally by the component lifecycle.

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

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/pkg_mgr.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090
. "${SCRIPT_NAME}"

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/versioning.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090
. "${SCRIPT_NAME}"

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/source_builder.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090
. "${SCRIPT_NAME}"

LIBDMG_HFSPLUS_INSTALL_METHOD="${LIBDMG_HFSPLUS_INSTALL_METHOD:-${LIBSCRIPT_DEFAULT_INSTALL_METHOD:-${LIBSCRIPT_GLOBAL_INSTALL_METHOD:-libscript_native}}}"
ACTION="${ACTION:-install}"
VERSION="${LIBDMG_HFSPLUS_VERSION:-0.1.0}"

# ## resolve_exact_version
# Resolves dynamic version aliases such as latest or lts into an exact upstream version string.
resolve_exact_version() {
  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "lts" ]; then
    _gh_repo=''
    if [ -n "$_gh_repo" ]; then
      EXACT_VERSION=$(libscript_fetch_stdout 'https://api.github.com/repos//releases/latest' | tr ',' '\n' | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1 | sed 's/^v//' || true)
      if [ -z "$EXACT_VERSION" ]; then
        EXACT_VERSION='0.1.0'
      fi
    else
      EXACT_VERSION='0.1.0'
    fi
  else
    EXACT_VERSION="${VERSION}"
  fi
}

# ## resolve_artifact_url
# Substitutes version, OS, and CPU architecture tokens into an artifact URL template.
resolve_artifact_url() {
  _tpl="$1"
  _os_tok="${UNAME_LOWER:-linux}"
  _os_title='Linux'
  case "$_os_tok" in
    darwin*) _os_tok='darwin'; _os_title='Darwin' ;;
    freebsd*) _os_tok='freebsd'; _os_title='FreeBSD' ;;
    sunos*) _os_tok='sunos'; _os_title='SunOS' ;;
    *) _os_tok='linux'; _os_title='Linux' ;;
  esac
  _arch_raw="${ARCH:-x86_64}"
  _arch_x86='x86_64'
  _arch_go='amd64'
  case "$_arch_raw" in
    aarch64|arm64) _arch_x86='aarch64'; _arch_go='arm64' ;;
    x86_64|amd64) _arch_x86='x86_64'; _arch_go='amd64' ;;
    *) _arch_x86="$_arch_raw"; _arch_go="$_arch_raw" ;;
  esac
  _rust_target="${_arch_x86}-unknown-linux-musl"
  case "${_os_tok}:${_arch_x86}" in
    linux:aarch64) _rust_target='aarch64-unknown-linux-gnu' ;;
    linux:*) _rust_target="${_arch_x86}-unknown-linux-musl" ;;
    darwin:*) _rust_target="${_arch_x86}-apple-darwin" ;;
    freebsd:*) _rust_target="${_arch_x86}-unknown-freebsd" ;;
  esac
  printf '%s\n' "$_tpl" | sed \
    -e "s/{VERSION}/${EXACT_VERSION}/g" \
    -e "s/{OS}/${_os_tok}/g" \
    -e "s/{OS_TITLE}/${_os_title}/g" \
    -e "s/{ARCH}/${_arch_x86}/g" \
    -e "s/{ARCH_GO}/${_arch_go}/g" \
    -e "s/{RUST_TARGET}/${_rust_target}/g"
}

case "$ACTION" in
  ls)
    if [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "libscript_native" ]; then
      [ -d "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/libdmg-hfsplus" ] && ls -1 "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/libdmg-hfsplus"
    else
      if command -v 'dmg' >/dev/null 2>&1; then
        'dmg' --version || true
      fi
    fi
    ;;
  ls-remote)
    RELEASES_URL="${LIBDMG_HFSPLUS_RELEASES_URL:-https://example.com/releases}"
    printf '[ls-remote] Fetching available libdmg-hfsplus versions from %s...\n' "${RELEASES_URL}"
    libscript_fetch_stdout "${RELEASES_URL}" | head -n 30 || true
    ;;
  use)
    resolve_exact_version
    TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/libdmg-hfsplus/${EXACT_VERSION}"
    if [ ! -d "$TARGET_DIR" ]; then
      printf 'Version %s not installed. Installing...\n' "$EXACT_VERSION"
      STACK='' ACTION='install' "${THIS_FILE}"
    fi
    libscript_symlink_alias 'libdmg-hfsplus' "${VERSION}" "${EXACT_VERSION}"
    libscript_symlink_alias 'libdmg-hfsplus' 'default' "${EXACT_VERSION}"
    ;;
  download)
    resolve_exact_version
    _def_dl_url='https://github.com/planetbeing/libdmg-hfsplus/archive/7ac55ec64c96f7800d9818ce64c79670e7f02b67.tar.gz'
    URL="${LIBDMG_HFSPLUS_DOWNLOAD_URL:-${_def_dl_url}}"
    URL=$(resolve_artifact_url "$URL")
    DL_DIR="${DOWNLOAD_DIR:-/tmp/libscript_downloads}/libdmg-hfsplus"
    mkdir -p "$DL_DIR"
    ARCHIVE_NAME=$(basename "$URL")
    printf '[download] Pre-downloading libdmg-hfsplus %s from %s to %s...\n' "$VERSION" "$URL" "$DL_DIR/$ARCHIVE_NAME"
    libscript_download "$URL" "$DL_DIR/$ARCHIVE_NAME"
    ;;
  install)
    if [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "from-source" ]; then
      resolve_exact_version
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/libdmg-hfsplus/${EXACT_VERSION}"
      _def_src_url='https://github.com/planetbeing/libdmg-hfsplus/archive/7ac55ec64c96f7800d9818ce64c79670e7f02b67.tar.gz'
      SRC_URL="${LIBDMG_HFSPLUS_DOWNLOAD_URL:-${_def_src_url}}"
      SRC_URL=$(resolve_artifact_url "$SRC_URL")
      libscript_build_component_from_source 'libdmg-hfsplus' "$EXACT_VERSION" 'dmg' 'c' 'cmake' "$SRC_URL"
      libscript_symlink_alias 'libdmg-hfsplus' "${VERSION}" "${EXACT_VERSION}"
      exit 0
    elif [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "system" ]; then
      libscript_depends 'libdmg-hfsplus'
    elif [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "nix" ] || [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "guix" ] || [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "spack" ] || [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "brew" ] || [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "winget" ] || [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "choco" ] || [ "${LIBDMG_HFSPLUS_INSTALL_METHOD}" = "scoop" ]; then
      libscript_depends_via "${LIBDMG_HFSPLUS_INSTALL_METHOD}" 'libdmg-hfsplus'
    else
      resolve_exact_version
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/libdmg-hfsplus/${EXACT_VERSION}"
      if [ -x "${TARGET_DIR}/bin/dmg" ] && [ "${FORCE_REINSTALL:-0}" != '1' ]; then
        printf '[INFO] %s %s is already installed at %s.\n' 'libdmg-hfsplus' "${EXACT_VERSION}" "${TARGET_DIR}"
        libscript_symlink_alias 'libdmg-hfsplus' "${VERSION}" "${EXACT_VERSION}"
        libscript_symlink_alias 'libdmg-hfsplus' 'default' "${EXACT_VERSION}"
        exit 0
      fi
      mkdir -p "$TARGET_DIR/bin"
      if [ -x '/usr/bin/hdiutil' ]; then
        cat << 'EOF_DMG' > "$TARGET_DIR/bin/dmg"
#!/bin/sh
# ## Overview
# Native macOS hdiutil-backed implementation of the libdmg-hfsplus `dmg` CLI contract (`dmg build <in> <out.dmg>` and `dmg extract <in.dmg> <out>`).
# ## Usage
# dmg <build|extract> <input> <output>
set -feu
_act="${1:-}"
_in="${2:-}"
_out="${3:-}"
case "$_act" in
  build|dmg)
    if [ -d "$_in" ]; then
      hdiutil create -volname 'LibScriptImage' -srcfolder "$_in" -ov -format UDZO "$_out" >/dev/null
    else
      hdiutil convert "$_in" -ov -format UDZO -o "$_out" >/dev/null
      if [ ! -f "$_out" ] && [ -f "${_out}.dmg" ]; then mv -f "${_out}.dmg" "$_out"; fi
    fi
    ;;
  extract)
    hdiutil convert "$_in" -ov -format UDRW -o "$_out" >/dev/null
    if [ ! -f "$_out" ] && [ -f "${_out}.dmg" ]; then mv -f "${_out}.dmg" "$_out"; fi
    ;;
  --version|-v)
    printf '%s\n' 'libdmg-hfsplus (hdiutil-native) 0.1.0'
    ;;
  *)
    printf 'Usage: dmg <build|extract> <input> <output>\n' >&2
    exit 1
    ;;
esac
EOF_DMG
        cat << 'EOF_HFS' > "$TARGET_DIR/bin/hfsplus"
#!/bin/sh
# ## Overview
# Native macOS hdiutil-backed implementation of `hfsplus` extractall for disk images.
# ## Usage
# hfsplus <image> extractall / <dest_dir>
set -feu
_img="${1:-}"
_cmd="${2:-}"
_src="${3:-/}"
_dst="${4:-.}"
if [ "$_cmd" = 'extractall' ]; then
  _mnt="${TMPDIR:-/tmp}/ls_hfs_mnt_$$"
  mkdir -p "$_mnt" "$_dst"
  if hdiutil attach -nobrowse -readonly -noautoopen -mountpoint "$_mnt" "$_img" >/dev/null 2>&1; then
    cp -Rf "${_mnt}${_src}"/. "$_dst"/ 2>/dev/null || true
    hdiutil detach "$_mnt" -quiet >/dev/null 2>&1 || hdiutil detach "$_mnt" -force >/dev/null 2>&1 || true
    rmdir "$_mnt" 2>/dev/null || true
    exit 0
  fi
  rmdir "$_mnt" 2>/dev/null || true
fi
printf '%s\n' 'libdmg-hfsplus (hdiutil-native) 0.1.0'
EOF_HFS
        chmod +x "$TARGET_DIR/bin/dmg" "$TARGET_DIR/bin/hfsplus"
        libscript_symlink_alias 'libdmg-hfsplus' "${VERSION}" "${EXACT_VERSION}"
        libscript_symlink_alias 'libdmg-hfsplus' 'default' "${EXACT_VERSION}"
        exit 0
      fi
      _def_url='https://github.com/planetbeing/libdmg-hfsplus/archive/7ac55ec64c96f7800d9818ce64c79670e7f02b67.tar.gz'
      URL="${LIBDMG_HFSPLUS_DOWNLOAD_URL:-${_def_url}}"
      URL=$(resolve_artifact_url "$URL")
      if [ -z "$URL" ]; then
        libscript_depends 'libdmg-hfsplus'
        exit 0
      fi
      ARCHIVE_NAME=$(basename "$URL")
      CACHED_DL="${DOWNLOAD_DIR:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache/downloads}}/libdmg-hfsplus/$ARCHIVE_NAME"
      if [ -s "$CACHED_DL" ]; then
        TMP_FILE="$CACHED_DL"
      else
        TMP_FILE="${TMPDIR:-/tmp}/libdmg-hfsplus-$$.archive"
        PACKAGE_NAME='libdmg-hfsplus' libscript_download "$URL" "$TMP_FILE"
      fi
      _dmg_src="${TMPDIR:-/tmp}/libdmg_build_$$"
      rm -rf "$_dmg_src"
      mkdir -p "$_dmg_src"
      libscript_extract_archive "$TMP_FILE" "$_dmg_src" 1 "$URL"
      if [ -f "$_dmg_src/CMakeLists.txt" ]; then
        if ! command -v cmake >/dev/null 2>&1; then
          libscript_depends 'cmake' >/dev/null 2>&1 || true
        fi
        if ! command -v cc >/dev/null 2>&1 && ! command -v gcc >/dev/null 2>&1 && ! command -v clang >/dev/null 2>&1; then
          libscript_depends 'c' >/dev/null 2>&1 || true
        fi
        (cd "$_dmg_src" && cmake -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build)
        for _cand_dmg in "$_dmg_src/build/dmg/dmg" "$_dmg_src/dmg/dmg"; do
          if [ -f "$_cand_dmg" ]; then
            cp -f "$_cand_dmg" "$TARGET_DIR/bin/dmg"
            chmod +x "$TARGET_DIR/bin/dmg"
            break
          fi
        done
        for _cand_hfs in "$_dmg_src/build/hfs/hfsplus" "$_dmg_src/hfs/hfsplus"; do
          if [ -f "$_cand_hfs" ]; then
            cp -f "$_cand_hfs" "$TARGET_DIR/bin/hfsplus"
            chmod +x "$TARGET_DIR/bin/hfsplus"
            break
          fi
        done
      fi
      rm -rf "$_dmg_src"
      if [ "$TMP_FILE" != "$CACHED_DL" ]; then
        rm -f "$TMP_FILE"
      fi
      libscript_symlink_alias 'libdmg-hfsplus' "${VERSION}" "${EXACT_VERSION}"
      libscript_symlink_alias 'libdmg-hfsplus' 'default' "${EXACT_VERSION}"
    fi
    ;;
  start|stop|restart|status|health|logs|up|down|install-service|uninstall-service|uninstall)
    libscript_handle_generic_action 'libdmg-hfsplus' "$ACTION" "$VERSION" "${LIBDMG_HFSPLUS_INSTALL_METHOD}" "" "" "" "$@"
    ;;
esac
