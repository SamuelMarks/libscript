#!/bin/sh
# ## Overview
# Launches macOS .pkg or .dmg artifacts interactively (Installer.app / Finder) or headlessly
# (installer -pkg -target / -applyChoiceChangesXML / hdiutil attach), mirroring synthesis/msi/run_msi.sh.
#
# ## Usage
# ./synthesis/macos/run_pkg_dmg.sh <path.pkg|path.dmg> [--headless] [--choices-xml <path>] [--agree-licenses] [--dry-run]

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

ARTIFACT=''
HEADLESS=0
CHOICES_XML=''
AGREE_LIC=0
DRY_RUN=0
TARGET_VOL='/'

# ## show_help
# Displays CLI options for running .pkg and .dmg installers.
show_help() {
  printf 'Usage: %s <path.pkg|path.dmg> [--headless] [--choices-xml <path>] [--agree-licenses] [--target <vol>] [--dry-run]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --headless|--quiet|-q) HEADLESS=1; shift ;;
    --choices-xml) CHOICES_XML="$2"; shift 2 ;;
    --choices-xml=*) CHOICES_XML="${1#*=}"; shift ;;
    --agree-licenses) AGREE_LIC=1; shift ;;
    --target) TARGET_VOL="$2"; shift 2 ;;
    --target=*) TARGET_VOL="${1#*=}"; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -*)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
    *)
      [ -z "$ARTIFACT" ] && ARTIFACT="$1"
      shift
      ;;
  esac
done

if [ -z "$ARTIFACT" ] || [ ! -f "$ARTIFACT" ]; then
  printf '[ERROR] Existing .pkg or .dmg file is required.\n' >&2
  exit 1
fi

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/priv.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "$SCRIPT_NAME"

# ## run_pkg_headless
# Executes unattended macOS installer -pkg installation using priv escalation.
run_pkg_headless() {
  _pkg_f="$1"
  [ "$AGREE_LIC" -eq 1 ] && export AGREE_ALL_LICENSES=1
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[DRY-RUN] installer -pkg "%s" -target "%s" %s\n' "$_pkg_f" "$TARGET_VOL" "${CHOICES_XML:+-applyChoiceChangesXML $CHOICES_XML}"
    return 0
  fi
  if [ -n "$CHOICES_XML" ] && [ -f "$CHOICES_XML" ]; then
    COMMAND_LINE_INSTALL=1 AGREE_ALL_LICENSES="${AGREE_ALL_LICENSES:-0}" priv installer -pkg "$_pkg_f" -target "$TARGET_VOL" -applyChoiceChangesXML "$CHOICES_XML"
  else
    COMMAND_LINE_INSTALL=1 AGREE_ALL_LICENSES="${AGREE_ALL_LICENSES:-0}" priv installer -pkg "$_pkg_f" -target "$TARGET_VOL"
  fi
}

case "$ARTIFACT" in
  *.pkg|*.mpkg)
    if [ "$HEADLESS" -eq 1 ]; then
      run_pkg_headless "$ARTIFACT"
    elif [ "$DRY_RUN" -eq 1 ]; then
      printf '[DRY-RUN] open -W "%s"\n' "$ARTIFACT"
    else
      open -W "$ARTIFACT"
    fi
    ;;
  *.dmg)
    if [ "$HEADLESS" -eq 1 ]; then
      if [ "$DRY_RUN" -eq 1 ]; then
        printf '[DRY-RUN] hdiutil attach -nobrowse -readonly -noautoopen "%s" && installer -pkg ...\n' "$ARTIFACT"
        exit 0
      fi
      _mnt="$(mktemp -d "${TMPDIR:-/tmp}/ls_run_dmg.XXXXXX")"
      trap 'hdiutil detach "$_mnt" -quiet 2>/dev/null || hdiutil detach "$_mnt" -force 2>/dev/null || true; rmdir "$_mnt" 2>/dev/null || true' EXIT INT TERM
      hdiutil attach -nobrowse -readonly -noautoopen -mountpoint "$_mnt" "$ARTIFACT" >/dev/null
      _inner_pkg=''
      set +f
      for _p in "$_mnt"/*.pkg; do
        if [ -f "$_p" ]; then _inner_pkg="$_p"; break; fi
      done
      set -f
      if [ -n "$_inner_pkg" ]; then
        [ -z "$CHOICES_XML" ] && [ -f "${_mnt}/choices.xml" ] && CHOICES_XML="${_mnt}/choices.xml"
        run_pkg_headless "$_inner_pkg"
      else
        set +f
        for _app in "$_mnt"/*.app; do
          if [ -d "$_app" ]; then
            priv cp -Rf "$_app" "/Applications/$(basename "$_app")"
          fi
        done
        set -f
      fi
    elif [ "$DRY_RUN" -eq 1 ]; then
      printf '[DRY-RUN] open "%s"\n' "$ARTIFACT"
    else
      open "$ARTIFACT"
    fi
    ;;
  *)
    printf '[ERROR] Unsupported macOS installer extension: %s\n' "$ARTIFACT" >&2
    exit 1
    ;;
esac
