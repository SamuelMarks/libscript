#!/bin/sh
# ## Overview
# Shared arguments and utility functions for package installers (.msi, .pkg, .dmg, .deb, .rpm, .apk, .exe).
#
# ## Usage
# Sourced by synthesis/formats/*.sh to parse installer CLI flags and synthesize deterministic IDs.

set -feu; __common_installer_args_caller_this="${THIS_FILE:-}"; __common_installer_args_caller_dir="${SCRIPT_DIR:-}"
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
    [ -n "${__common_installer_args_caller_dir:-}" ] && SCRIPT_DIR="${__common_installer_args_caller_dir}"; [ -n "${__common_installer_args_caller_this:-}" ] && THIS_FILE="${__common_installer_args_caller_this}"; unset SCRIPT_NAME __common_installer_args_caller_this __common_installer_args_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

export install_scope='perMachine'
export inno_priv='admin'
export nsis_admin='admin'
APP_NAME='LibScript Deployment'
APP_VERSION='1.0.0.0'
export APP_PUBLISHER='LibScript'
export APP_URL=''
UPGRADE_CODE='PUT-GUID-HERE'
export OUT_FILE='LibScriptInstaller'
export OUT_DIR=''
_default_out_set='0'
if [ -n "${pkg_type:-}" ]; then
  case "${pkg_type}" in
    msi|exe|pkg|dmg|deb|rpm|apk|txz|p5p|ips|inno|innosetup|nsis)
      _fmt="${pkg_type}"
      if [ "$_fmt" = 'inno' ] || [ "$_fmt" = 'innosetup' ] || [ "$_fmt" = 'nsis' ]; then _fmt='exe'; fi
      if [ "$_fmt" = 'ips' ]; then _fmt='p5p'; fi
      export OUT_FILE="${LIBSCRIPT_ROOT_DIR}/build/packages/${_fmt}/LibScriptInstaller"
      _default_out_set='1'
      ;;
  esac
fi
export ICON_PATH=''
export IMAGE_PATH=''
export LOGO_PATH=''
export BANNER_TOP_PATH=''
export BANNER_SIDE_PATH=''
export LICENSE_PATH=''
export LICENSE_TYPE='text'
export REQUIRE_AGREE='1'
export AGREEMENT_TEXT=''
export WELCOME_TITLE=''
export WELCOME_TEXT='Welcome to the LibScript Deployment Installer'
export FINISH_TITLE=''
export FINISH_TEXT=''
export OFFLINE="${LIBSCRIPT_OFFLINE:-0}"
if [ "$OFFLINE" = '1' ]; then
  export VARIANT='offline'
else
  export VARIANT='online'
fi
export ONLINE_REMOTE_PKGS='0'
export PKG_BASE_URL=''
export ONLINE_REMOTE_REPO='0'
export REPO_BASE_URL=''
export CACHE_DIR=''
export INSTALLER_PROFILE=''
export INSTALLER_FORMAT="${pkg_type:-}"
if [ -z "${ARCH:-}" ]; then
  _cia_self_this="${THIS_FILE}"
  _cia_self_dir="${SCRIPT_DIR}"
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/os_info.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  THIS_FILE="${_cia_self_this}"
  SCRIPT_DIR="${_cia_self_dir}"
  unset _cia_self_this _cia_self_dir || true
fi
case "${ARCH:-x86_64}" in
  arm64|aarch64) export TARGET_ARCH='arm64' ;;
  *) export TARGET_ARCH='x64' ;;
esac
export BUNDLE_ID=''
export DMG_BACKGROUND=''
export DMG_LAYOUT='pkg-suite'
export SIGN_IDENTITY="${MACOS_INSTALLER_IDENTITY:-}"
export APP_SIGN_IDENTITY="${MACOS_APP_IDENTITY:-}"
export NOTARIZE_PROFILE="${MACOS_NOTARIZE_PROFILE:-}"
export USE_REMOTE_MACOS='0'
export GPG_KEY="${LINUX_GPG_KEY_ID:-}"
export APK_KEY="${LINUX_APK_PRIVATE_KEY:-}"
export APK_KEY_NAME="${LINUX_APK_KEY_NAME:-libscript-alpine.rsa.pub}"
export WITH_REPO='0'
export EMIT_SCRIPT='0'
export MULTI_PACKAGE='1'
export APP_PAYLOAD_DIR=''
export USE_REMOTE_LINUX='0'
export FORCE_CROSS="${LIBSCRIPT_FORCE_CROSS_LINUX_PKG:-0}"
export PURGE_ON_UNINSTALL='0'
export EMIT_JAILFILE='0'
export JAILFILE_OUT=''
export JAIL_FORMAT='ocijail'

_out_explicit='0'
pos_args=''
while [ $# -gt 0 ]; do
  case "$1" in
    --user-mode) export install_scope='perUser'; export inno_priv='lowest'; export nsis_admin='user'; shift ;;
    --elevated-mode) export install_scope='perMachine'; export inno_priv='admin'; export nsis_admin='admin'; shift ;;
    --app-name) APP_NAME="$2"; shift 2 ;;
    --app-name=*) APP_NAME="${1#*=}"; shift ;;
    --app-version) APP_VERSION="$2"; shift 2 ;;
    --app-version=*) APP_VERSION="${1#*=}"; shift ;;
    --app-publisher) export APP_PUBLISHER="$2"; shift 2 ;;
    --app-publisher=*) export APP_PUBLISHER="${1#*=}"; shift ;;
    --app-url) export APP_URL="$2"; shift 2 ;;
    --app-url=*) export APP_URL="${1#*=}"; shift ;;
    --upgrade-code) UPGRADE_CODE="$2"; shift 2 ;;
    --upgrade-code=*) UPGRADE_CODE="${1#*=}"; shift ;;
    --out|--output|--out-file) export OUT_FILE="$2"; _out_explicit='1'; shift 2 ;;
    --out=*|--output=*|--out-file=*) export OUT_FILE="${1#*=}"; _out_explicit='1'; shift ;;
    --out-dir) export OUT_DIR="$2"; shift 2 ;;
    --out-dir=*) export OUT_DIR="${1#*=}"; shift ;;
    --cache-dir) export CACHE_DIR="$2"; shift 2 ;;
    --cache-dir=*) export CACHE_DIR="${1#*=}"; shift ;;
    --profile) export INSTALLER_PROFILE="$2"; shift 2 ;;
    --profile=*) export INSTALLER_PROFILE="${1#*=}"; shift ;;
    --format) export INSTALLER_FORMAT="$2"; shift 2 ;;
    --format=*) export INSTALLER_FORMAT="${1#*=}"; shift ;;
    --arch) export TARGET_ARCH="$2"; shift 2 ;;
    --arch=*) export TARGET_ARCH="${1#*=}"; shift ;;
    --bundle-id) export BUNDLE_ID="$2"; shift 2 ;;
    --bundle-id=*) export BUNDLE_ID="${1#*=}"; shift ;;
    --dmg-background) export DMG_BACKGROUND="$2"; shift 2 ;;
    --dmg-background=*) export DMG_BACKGROUND="${1#*=}"; shift ;;
    --dmg-layout) export DMG_LAYOUT="$2"; shift 2 ;;
    --dmg-layout=*) export DMG_LAYOUT="${1#*=}"; shift ;;
    --sign-identity) export SIGN_IDENTITY="$2"; shift 2 ;;
    --sign-identity=*) export SIGN_IDENTITY="${1#*=}"; shift ;;
    --app-sign-identity) export APP_SIGN_IDENTITY="$2"; shift 2 ;;
    --app-sign-identity=*) export APP_SIGN_IDENTITY="${1#*=}"; shift ;;
    --notarize-profile) export NOTARIZE_PROFILE="$2"; shift 2 ;;
    --notarize-profile=*) export NOTARIZE_PROFILE="${1#*=}"; shift ;;
    --use-remote-macos) export USE_REMOTE_MACOS='1'; shift ;;
    --icon) export ICON_PATH="$2"; shift 2 ;;
    --icon=*) export ICON_PATH="${1#*=}"; shift ;;
    --image) export IMAGE_PATH="$2"; shift 2 ;;
    --image=*) export IMAGE_PATH="${1#*=}"; shift ;;
    --logo) export LOGO_PATH="$2"; shift 2 ;;
    --logo=*) export LOGO_PATH="${1#*=}"; shift ;;
    --banner-top) export BANNER_TOP_PATH="$2"; shift 2 ;;
    --banner-top=*) export BANNER_TOP_PATH="${1#*=}"; shift ;;
    --banner-side) export BANNER_SIDE_PATH="$2"; shift 2 ;;
    --banner-side=*) export BANNER_SIDE_PATH="${1#*=}"; shift ;;
    --license|--license-file) export LICENSE_PATH="$2"; shift 2 ;;
    --license=*|--license-file=*) export LICENSE_PATH="${1#*=}"; shift ;;
    --license-type) export LICENSE_TYPE="$2"; shift 2 ;;
    --license-type=*) export LICENSE_TYPE="${1#*=}"; shift ;;
    --require-agree) export REQUIRE_AGREE='1'; shift ;;
    --no-require-agree) export REQUIRE_AGREE='0'; shift ;;
    --agreement-text) export AGREEMENT_TEXT="$2"; shift 2 ;;
    --agreement-text=*) export AGREEMENT_TEXT="${1#*=}"; shift ;;
    --welcome-title) export WELCOME_TITLE="$2"; shift 2 ;;
    --welcome-title=*) export WELCOME_TITLE="${1#*=}"; shift ;;
    --welcome|--welcome-body|--welcome-text) export WELCOME_TEXT="$2"; shift 2 ;;
    --welcome=*|--welcome-body=*|--welcome-text=*) export WELCOME_TEXT="${1#*=}"; shift ;;
    --finish-title) export FINISH_TITLE="$2"; shift 2 ;;
    --finish-title=*) export FINISH_TITLE="${1#*=}"; shift ;;
    --finish-body) export FINISH_TEXT="$2"; shift 2 ;;
    --finish-body=*) export FINISH_TEXT="${1#*=}"; shift ;;
    --offline) export OFFLINE='1'; export VARIANT='offline'; export ONLINE_REMOTE_PKGS='0'; export ONLINE_REMOTE_REPO='0'; shift ;;
    --online) export OFFLINE='0'; export VARIANT='online'; shift ;;
    --variant)
      _cia_v="$2"
      case "$_cia_v" in
        offline)
          export VARIANT='offline'; export OFFLINE='1'; export ONLINE_REMOTE_PKGS='0'; export ONLINE_REMOTE_REPO='0'
          ;;
        online)
          export VARIANT='online'; export OFFLINE='0'
          ;;
        *)
          export LIBSCRIPT_CLI_VARIANT="$_cia_v"
          export LIBSCRIPT_VARIANT="$_cia_v"
          ;;
      esac
      shift 2
      ;;
    --variant=*)
      _cia_v="${1#*=}"
      case "$_cia_v" in
        offline)
          export VARIANT='offline'; export OFFLINE='1'; export ONLINE_REMOTE_PKGS='0'; export ONLINE_REMOTE_REPO='0'
          ;;
        online)
          export VARIANT='online'; export OFFLINE='0'
          ;;
        *)
          export LIBSCRIPT_CLI_VARIANT="$_cia_v"
          export LIBSCRIPT_VARIANT="$_cia_v"
          ;;
      esac
      shift
      ;;
    --prefer-distro|--choose-official)
      export LIBSCRIPT_CLI_VARIANT='distro'
      export LIBSCRIPT_VARIANT='distro'
      shift
      ;;
    --prefer-libscript)
      export LIBSCRIPT_CLI_VARIANT='libscript'
      export LIBSCRIPT_VARIANT='libscript'
      shift
      ;;
    --distro-components)
      export LIBSCRIPT_DISTRO_COMPONENTS="${LIBSCRIPT_DISTRO_COMPONENTS:+${LIBSCRIPT_DISTRO_COMPONENTS},}$2"
      shift 2
      ;;
    --distro-components=*)
      export LIBSCRIPT_DISTRO_COMPONENTS="${LIBSCRIPT_DISTRO_COMPONENTS:+${LIBSCRIPT_DISTRO_COMPONENTS},}${1#*=}"
      shift
      ;;
    --libscript-components)
      export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:+${LIBSCRIPT_LIBSCRIPT_COMPONENTS},}$2"
      shift 2
      ;;
    --libscript-components=*)
      export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:+${LIBSCRIPT_LIBSCRIPT_COMPONENTS},}${1#*=}"
      shift
      ;;
    --version-policy)
      export LIBSCRIPT_CLI_VERSION_POLICY="$2"
      export LIBSCRIPT_VERSION_POLICY="$2"
      shift 2
      ;;
    --version-policy=*)
      export LIBSCRIPT_CLI_VERSION_POLICY="${1#*=}"
      export LIBSCRIPT_VERSION_POLICY="${1#*=}"
      shift
      ;;
    --strict-variant|--no-variant-fallback)
      export LIBSCRIPT_STRICT_VARIANT='1'
      export LIBSCRIPT_CLI_VARIANT_FALLBACK='error'
      export LIBSCRIPT_VARIANT_FALLBACK='error'
      shift
      ;;
    --target-distro)
      export LIBSCRIPT_TARGET_DISTRO="$2"
      shift 2
      ;;
    --target-distro=*)
      export LIBSCRIPT_TARGET_DISTRO="${1#*=}"
      shift
      ;;
    --pkg-mgr)
      export LIBSCRIPT_PKG_MGR="$2"
      shift 2
      ;;
    --pkg-mgr=*)
      export LIBSCRIPT_PKG_MGR="${1#*=}"
      shift
      ;;
    --docker-runtime-reuse)
      export DOCKER_RUNTIME_REUSE="$2"
      shift 2
      ;;
    --docker-runtime-reuse=*)
      export DOCKER_RUNTIME_REUSE="${1#*=}"
      shift
      ;;
    --online-remote-pkgs) export ONLINE_REMOTE_PKGS='1'; export OFFLINE='0'; export VARIANT='online'; shift ;;
    --pkg-base-url) export PKG_BASE_URL="$2"; shift 2 ;;
    --pkg-base-url=*) export PKG_BASE_URL="${1#*=}"; shift ;;
    --online-remote-repo) export ONLINE_REMOTE_REPO='1'; export OFFLINE='0'; export VARIANT='online'; shift ;;
    --repo-base-url) export REPO_BASE_URL="$2"; shift 2 ;;
    --repo-base-url=*) export REPO_BASE_URL="${1#*=}"; shift ;;
    --gpg-key) export GPG_KEY="$2"; shift 2 ;;
    --gpg-key=*) export GPG_KEY="${1#*=}"; shift ;;
    --apk-key) export APK_KEY="$2"; shift 2 ;;
    --apk-key=*) export APK_KEY="${1#*=}"; shift ;;
    --apk-key-name) export APK_KEY_NAME="$2"; shift 2 ;;
    --apk-key-name=*) export APK_KEY_NAME="${1#*=}"; shift ;;
    --with-repo) export WITH_REPO='1'; shift ;;
    --emit-script) export EMIT_SCRIPT='1'; shift ;;
    --multi-package|--multi-dockerfile|--compose) export MULTI_PACKAGE='1'; export DOCKER_TOPOLOGY='compose'; shift ;;
    --monolithic|--mega-dockerfile|--single-dockerfile) export MULTI_PACKAGE='0'; export DOCKER_TOPOLOGY='monolithic'; shift ;;
    --topology) export DOCKER_TOPOLOGY="$2"; shift 2 ;;
    --topology=*) export DOCKER_TOPOLOGY="${1#*=}"; shift ;;
    --image-strategy) export DOCKER_IMAGE_STRATEGY="$2"; shift 2 ;;
    --image-strategy=*) export DOCKER_IMAGE_STRATEGY="${1#*=}"; shift ;;
    --reuse-official-images) export DOCKER_IMAGE_STRATEGY='official-backing'; shift ;;
    --no-official-images|--all-custom) export DOCKER_IMAGE_STRATEGY='all-custom'; shift ;;
    --official-components) export DOCKER_OFFICIAL_COMPONENTS="$2"; shift 2 ;;
    --official-components=*) export DOCKER_OFFICIAL_COMPONENTS="${1#*=}"; shift ;;
    --custom-components) export DOCKER_CUSTOM_COMPONENTS="$2"; shift 2 ;;
    --custom-components=*) export DOCKER_CUSTOM_COMPONENTS="${1#*=}"; shift ;;
    --add-checksum) export DOCKER_ADD_CHECKSUM='1'; shift ;;
    --no-add-checksum) export DOCKER_ADD_CHECKSUM='0'; shift ;;
    --app-payload-dir) export APP_PAYLOAD_DIR="$2"; shift 2 ;;
    --app-payload-dir=*) export APP_PAYLOAD_DIR="${1#*=}"; shift ;;
    --use-remote-linux) export USE_REMOTE_LINUX='1'; shift ;;
    --force-cross) export FORCE_CROSS='1'; shift ;;
    --fast-smoke) export LIBSCRIPT_FAST_SMOKE_PAYLOAD='1'; shift ;;
    --purge-on-uninstall) export PURGE_ON_UNINSTALL='1'; shift ;;
    --jailfile|--with-jailfile) export EMIT_JAILFILE='1'; shift ;;
    --jailfile=*|--with-jailfile=*) export EMIT_JAILFILE='1'; export JAILFILE_OUT="${1#*=}"; shift ;;
    --jail-format) export EMIT_JAILFILE='1'; export JAIL_FORMAT="$2"; shift 2 ;;
    --jail-format=*) export EMIT_JAILFILE='1'; export JAIL_FORMAT="${1#*=}"; shift ;;
    --ocijail) export EMIT_JAILFILE='1'; export JAIL_FORMAT='ocijail'; shift ;;
    --bastillefile) export EMIT_JAILFILE='1'; export JAIL_FORMAT='bastille'; shift ;;
    -*)
      printf 'Error: Unknown option %s\n' "$1" >&2
      exit 1
      ;;
    *)
      pos_args="${pos_args}${pos_args:+ }$1"
      shift
      ;;
  esac
done
set --
for _pos_arg in ${pos_args:-}; do
  set -- "$@" "$_pos_arg"
done

if [ -n "${OUT_DIR:-}" ]; then
  mkdir -p "$OUT_DIR" 2>/dev/null || true
  if [ "$_out_explicit" = '0' ] && [ "$_default_out_set" = '1' ]; then
    OUT_FILE="${OUT_DIR}/LibScriptInstaller"
    export OUT_FILE
  elif [ "${OUT_FILE#*/}" = "$OUT_FILE" ]; then
    OUT_FILE="${OUT_DIR}/${OUT_FILE}"
    export OUT_FILE
  fi
fi

if [ -n "${OUT_FILE:-}" ] && [ "${EMIT_SCRIPT:-0}" != '1' ]; then
  _out_parent=$(dirname -- "$OUT_FILE")
  if [ -n "$_out_parent" ] && [ "$_out_parent" != '.' ]; then
    mkdir -p "$_out_parent" 2>/dev/null || true
  fi
fi

export APP_NAME APP_VERSION

# Synthesize deterministic reverse-DNS BUNDLE_ID if not explicitly supplied
if [ -z "${BUNDLE_ID:-}" ]; then
  _bundle_slug=$(printf '%s' "$APP_NAME" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g; s/-\{1,\}/-/g; s/^-//; s/-$//')
  [ -z "$_bundle_slug" ] && _bundle_slug='deployment'
  BUNDLE_ID="org.libscript.pkg.${_bundle_slug}"
  export BUNDLE_ID
fi

# ## _ls_sha256_str
# Computes a 64-char lowercase SHA-256 hex digest of an input string using available POSIX tools.
_ls_sha256_str() {
  if command -v sha256sum >/dev/null 2>&1; then
    printf '%s' "$1" | sha256sum | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    printf '%s' "$1" | shasum -a 256 | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    printf '%s' "$1" | openssl dgst -sha256 | awk '{print $NF}'
  else
    printf ''
  fi
}

export PRODUCT_CODE='*'
_SVC_NAME=$(printf '%s\n' "$APP_NAME" | tr ' ' '_')
_UPGRADE_ID="${APP_NAME}|${_SVC_NAME}|x64"
_PRODUCT_ID="${APP_NAME}|${_SVC_NAME}|x64|${APP_VERSION}"

_UPGRADE_HASH=$(_ls_sha256_str "$_UPGRADE_ID")
if command -v jq >/dev/null 2>&1 && [ -n "$_UPGRADE_HASH" ]; then
  if [ "$UPGRADE_CODE" = 'PUT-GUID-HERE' ]; then
    UPGRADE_CODE=$(jq -n -r '
      def hex_to_guid: .[0:8] + "-" + .[8:12] + "-" + .[12:16] + "-" + .[16:20] + "-" + .[20:32];
      def as_uuidv5_bits: .[0:12] + "5" + .[13:] | .[0:16] + "a" + .[17:];
      def guid_from_string: .[0:32] | as_uuidv5_bits | hex_to_guid;
      $ARGS.positional[0] | guid_from_string
    ' --args "$_UPGRADE_HASH")
  fi
  if [ "${pkg_type:-}" = 'msi' ]; then
    _PRODUCT_HASH=$(_ls_sha256_str "$_PRODUCT_ID")
    PRODUCT_CODE=$(jq -n -r '
      def hex_to_guid: .[0:8] + "-" + .[8:12] + "-" + .[12:16] + "-" + .[16:20] + "-" + .[20:32];
      def as_uuidv5_bits: .[0:12] + "5" + .[13:] | .[0:16] + "a" + .[17:];
      def guid_from_string: .[0:32] | as_uuidv5_bits | hex_to_guid;
      $ARGS.positional[0] | guid_from_string
    ' --args "$_PRODUCT_HASH")
  fi
fi
export UPGRADE_CODE PRODUCT_CODE

STACK="${STACK%"${THIS_FILE}":}"
export STACK
[ -n "${__common_installer_args_caller_dir:-}" ] && SCRIPT_DIR="$__common_installer_args_caller_dir"; [ -n "${__common_installer_args_caller_this:-}" ] && THIS_FILE="$__common_installer_args_caller_this"; unset SCRIPT_NAME __common_installer_args_caller_this __common_installer_args_caller_dir || true
