#!/bin/sh
# ## Overview
# Remote macOS compilation driver syncing staged .pkg or .dmg trees to vagrant/macos-14-arm64
# (or SSH target) via engine/common/remote_sync.sh, running native pkgbuild/productbuild/hdiutil/codesign,
# and pulling the compiled macOS installer artifact back to the host.
#
# ## Usage
# ./synthesis/macos/compile_macos_remote.sh --format <pkg|dmg> --stage-dir <dir> --out <path> [--vagrant-dir <dir>] [--ssh-host <user@host>]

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

FORMAT='pkg'
STAGE_DIR=''
OUT_PATH=''
VAGRANT_DIR="${LIBSCRIPT_ROOT_DIR}/vagrant/macos-14-arm64"
SSH_HOST="${MACOS_REMOTE_HOST:-}"
DRY_RUN=0

# ## show_help
# Displays CLI options for remote macOS .pkg/.dmg compilation.
show_help() {
  printf 'Usage: %s --format <pkg|dmg> --stage-dir <dir> --out <path> [--vagrant-dir <dir>] [--ssh-host <user@host>] [--dry-run]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --format) FORMAT="$2"; shift 2 ;;
    --format=*) FORMAT="${1#*=}"; shift ;;
    --stage-dir) STAGE_DIR="$2"; shift 2 ;;
    --stage-dir=*) STAGE_DIR="${1#*=}"; shift ;;
    --out) OUT_PATH="$2"; shift 2 ;;
    --out=*) OUT_PATH="${1#*=}"; shift ;;
    --vagrant-dir) VAGRANT_DIR="$2"; shift 2 ;;
    --vagrant-dir=*) VAGRANT_DIR="${1#*=}"; shift ;;
    --ssh-host) SSH_HOST="$2"; shift 2 ;;
    --ssh-host=*) SSH_HOST="${1#*=}"; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

if [ -z "$STAGE_DIR" ] || [ -z "$OUT_PATH" ]; then
  printf '[ERROR] --stage-dir and --out are required.\n' >&2
  exit 1
fi

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[DRY-RUN] Would sync %s to remote macOS builder (%s) and compile %s -> %s\n' "$STAGE_DIR" "${SSH_HOST:-$VAGRANT_DIR}" "$FORMAT" "$OUT_PATH"
  exit 0
fi

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/remote_sync.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "$SCRIPT_NAME"

REMOTE_WORK="/tmp/libscript_remote_macos_$$"
REMOTE_OUT="${REMOTE_WORK}/output.${FORMAT}"

if [ -n "$SSH_HOST" ]; then
  libscript_remote_sync_push "$STAGE_DIR" "$SSH_HOST" "$REMOTE_WORK"
  if [ "$FORMAT" = 'pkg' ]; then
    # shellcheck disable=SC2029
    ssh "$SSH_HOST" "cd '${REMOTE_WORK}' && productbuild --distribution Distribution.xml --resources Resources '${REMOTE_OUT}'"
  else
    # shellcheck disable=SC2029
    ssh "$SSH_HOST" "cd '${REMOTE_WORK}' && hdiutil create -volname 'LibScript' -srcfolder vol_stage -ov -format UDZO '${REMOTE_OUT}'"
  fi
  libscript_remote_sync_pull "$SSH_HOST" "$REMOTE_OUT" "$OUT_PATH"
  # shellcheck disable=SC2029
  ssh "$SSH_HOST" "rm -rf '${REMOTE_WORK}'" || true
elif command -v vagrant >/dev/null 2>&1 && [ -d "$VAGRANT_DIR" ]; then
  "${SCRIPT_DIR}/spin_up_vagrant.sh" --vagrant-dir "$VAGRANT_DIR"
  (
    cd "$VAGRANT_DIR"
    vagrant upload "$STAGE_DIR" "$REMOTE_WORK"
    if [ "$FORMAT" = 'pkg' ]; then
      vagrant ssh -c "cd '${REMOTE_WORK}' && productbuild --distribution Distribution.xml --resources Resources '${REMOTE_OUT}'"
    else
      vagrant ssh -c "cd '${REMOTE_WORK}' && hdiutil create -volname 'LibScript' -srcfolder vol_stage -ov -format UDZO '${REMOTE_OUT}'"
    fi
    vagrant ssh -c "cat '${REMOTE_OUT}'" > "$OUT_PATH"
    vagrant ssh -c "rm -rf '${REMOTE_WORK}'" || true
  )
else
  printf '[ERROR] Neither --ssh-host nor an active vagrant/macos-14-arm64 environment is available.\n' >&2
  exit 1
fi

printf '[PASS] Remote macOS %s compiled to %s\n' "$FORMAT" "$OUT_PATH"
