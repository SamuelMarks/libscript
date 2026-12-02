#!/bin/sh
# ## Overview
# Generic setup script for the xar component implementing the Version Manager Contract.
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

XAR_INSTALL_METHOD="${XAR_INSTALL_METHOD:-${LIBSCRIPT_DEFAULT_INSTALL_METHOD:-${LIBSCRIPT_GLOBAL_INSTALL_METHOD:-libscript_native}}}"
ACTION="${ACTION:-install}"
VERSION="${XAR_VERSION:-1.6.1}"

# ## resolve_exact_version
# Resolves dynamic version aliases such as latest or lts into an exact upstream version string.
resolve_exact_version() {
  if [ "${VERSION}" = "latest" ] || [ "${VERSION}" = "lts" ]; then
    _gh_repo='mackyle/xar'
    if [ -n "$_gh_repo" ]; then
      EXACT_VERSION=$(libscript_fetch_stdout 'https://api.github.com/repos/mackyle/xar/releases/latest' | tr ',' '\n' | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1 | sed 's/^xar-//' || true)
      if [ -z "$EXACT_VERSION" ]; then
        EXACT_VERSION='1.6.1'
      fi
    else
      EXACT_VERSION='1.6.1'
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
    if [ "${XAR_INSTALL_METHOD}" = "libscript_native" ]; then
      [ -d "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/xar" ] && ls -1 "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/xar"
    else
      if command -v 'xar' >/dev/null 2>&1; then
        'xar' --version || true
      fi
    fi
    ;;
  ls-remote)
    RELEASES_URL="${XAR_RELEASES_URL:-https://api.github.com/repos/mackyle/xar/releases/latest}"
    printf '[ls-remote] Fetching available xar versions from %s...\n' "${RELEASES_URL}"
    libscript_fetch_stdout "${RELEASES_URL}" | head -n 30 || true
    ;;
  use)
    resolve_exact_version
    TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/xar/${EXACT_VERSION}"
    if [ ! -d "$TARGET_DIR" ]; then
      printf 'Version %s not installed. Installing...\n' "$EXACT_VERSION"
      STACK='' ACTION='install' "${THIS_FILE}"
    fi
    libscript_symlink_alias 'xar' "${VERSION}" "${EXACT_VERSION}"
    libscript_symlink_alias 'xar' 'default' "${EXACT_VERSION}"
    ;;
  download)
    resolve_exact_version
    _def_dl_url='https://github.com/mackyle/xar/archive/refs/tags/xar-{VERSION}.tar.gz'
    URL="${XAR_DOWNLOAD_URL:-${_def_dl_url}}"
    URL=$(resolve_artifact_url "$URL")
    DL_DIR="${DOWNLOAD_DIR:-/tmp/libscript_downloads}/xar"
    mkdir -p "$DL_DIR"
    ARCHIVE_NAME=$(basename "$URL")
    printf '[download] Pre-downloading xar %s from %s to %s...\n' "$VERSION" "$URL" "$DL_DIR/$ARCHIVE_NAME"
    libscript_download "$URL" "$DL_DIR/$ARCHIVE_NAME"
    ;;
  install)
    if [ "${XAR_INSTALL_METHOD}" = "from-source" ]; then
      resolve_exact_version
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/xar/${EXACT_VERSION}"
      _def_src_url='https://github.com/mackyle/xar/archive/refs/tags/xar-{VERSION}.tar.gz'
      SRC_URL="${XAR_DOWNLOAD_URL:-${_def_src_url}}"
      SRC_URL=$(resolve_artifact_url "$SRC_URL")
      libscript_build_component_from_source 'xar' "$EXACT_VERSION" 'xar' 'c' 'autotools' "$SRC_URL"
      libscript_symlink_alias 'xar' "${VERSION}" "${EXACT_VERSION}"
      exit 0
    elif [ "${XAR_INSTALL_METHOD}" = "system" ]; then
      libscript_depends 'xar'
    elif [ "${XAR_INSTALL_METHOD}" = "nix" ] || [ "${XAR_INSTALL_METHOD}" = "guix" ] || [ "${XAR_INSTALL_METHOD}" = "spack" ] || [ "${XAR_INSTALL_METHOD}" = "brew" ] || [ "${XAR_INSTALL_METHOD}" = "winget" ] || [ "${XAR_INSTALL_METHOD}" = "choco" ] || [ "${XAR_INSTALL_METHOD}" = "scoop" ]; then
      libscript_depends_via "${XAR_INSTALL_METHOD}" 'xar'
    else
      resolve_exact_version
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/xar/${EXACT_VERSION}"
      if [ -x "${TARGET_DIR}/bin/xar" ] && [ "${FORCE_REINSTALL:-0}" != '1' ]; then
        printf '[INFO] %s %s is already installed at %s.\n' 'xar' "${EXACT_VERSION}" "${TARGET_DIR}"
        libscript_symlink_alias 'xar' "${VERSION}" "${EXACT_VERSION}"
        libscript_symlink_alias 'xar' 'default' "${EXACT_VERSION}"
        exit 0
      fi
      mkdir -p "$TARGET_DIR/bin"
      if [ -x '/usr/bin/xar' ]; then
        ln -sf '/usr/bin/xar' "$TARGET_DIR/bin/xar"
        libscript_symlink_alias 'xar' "${VERSION}" "${EXACT_VERSION}"
        libscript_symlink_alias 'xar' 'default' "${EXACT_VERSION}"
        exit 0
      fi
      _def_url='https://github.com/mackyle/xar/archive/refs/tags/xar-{VERSION}.tar.gz'
      URL="${XAR_DOWNLOAD_URL:-${_def_url}}"
      URL=$(resolve_artifact_url "$URL")
      if [ -z "$URL" ]; then
        libscript_depends 'xar'
        exit 0
      fi
      ARCHIVE_NAME=$(basename "$URL")
      CACHED_DL="${DOWNLOAD_DIR:-${LIBSCRIPT_CACHE_DIR:-$LIBSCRIPT_ROOT_DIR/cache/downloads}}/xar/$ARCHIVE_NAME"
      if [ -s "$CACHED_DL" ]; then
        TMP_FILE="$CACHED_DL"
      else
        TMP_FILE="${TMPDIR:-/tmp}/xar-$$.archive"
        PACKAGE_NAME='xar' libscript_download "$URL" "$TMP_FILE"
      fi
      _xar_src="${TMPDIR:-/tmp}/xar_build_$$"
      rm -rf "$_xar_src"
      mkdir -p "$_xar_src"
      libscript_extract_archive "$TMP_FILE" "$_xar_src" 1 "$URL"
      _xar_build_dir="$_xar_src"
      if [ -d "$_xar_src/xar" ] && [ -f "$_xar_src/xar/configure.ac" ]; then
        _xar_build_dir="$_xar_src/xar"
      fi
      if [ -f "$_xar_build_dir/configure.ac" ] || [ -f "$_xar_build_dir/configure" ]; then
        if ! command -v make >/dev/null 2>&1; then
          libscript_depends 'make' >/dev/null 2>&1 || true
        fi
        if ! command -v cc >/dev/null 2>&1 && ! command -v gcc >/dev/null 2>&1 && ! command -v clang >/dev/null 2>&1; then
          libscript_depends 'c' >/dev/null 2>&1 || true
        fi
        if [ ! -x "$_xar_build_dir/configure" ]; then
          if ! command -v autoconf >/dev/null 2>&1; then
            libscript_depends 'autoconf' >/dev/null 2>&1 || true
          fi
          (cd "$_xar_build_dir" && { ./autogen.sh --noconfigure 2>/dev/null || autoconf; })
        fi
        (cd "$_xar_build_dir" && ./configure --prefix="$TARGET_DIR" --without-lzma && make && make install)
      fi
      rm -rf "$_xar_src"
      if [ "$TMP_FILE" != "$CACHED_DL" ]; then
        rm -f "$TMP_FILE"
      fi
      libscript_symlink_alias 'xar' "${VERSION}" "${EXACT_VERSION}"
      libscript_symlink_alias 'xar' 'default' "${EXACT_VERSION}"
    fi
    ;;
  start|stop|restart|status|health|logs|up|down|install-service|uninstall-service|uninstall)
    libscript_handle_generic_action 'xar' "$ACTION" "$VERSION" "${XAR_INSTALL_METHOD}" "" "" "" "$@"
    ;;
esac
