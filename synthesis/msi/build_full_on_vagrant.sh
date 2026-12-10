#!/bin/sh
# ## Overview
# Archives the repository into an isolated temporary workspace, uploads it to a Windows 11 Vagrant VM,
# executes full online and offline Open edX MSI synthesis, and retrieves the compiled MSIs into OUT_DIR.
#
# ## Usage
#   ./synthesis/msi/build_full_on_vagrant.sh [--out-dir <dir>]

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

OUT_DIR="${LIBSCRIPT_BUILD_DIR:-${LIBSCRIPT_ROOT_DIR}/build/msi}"
while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h)
      printf 'Usage: %s [--out-dir <dir>]\n' "$(basename "$THIS_FILE")"
      exit 0
      ;;
    --out-dir) OUT_DIR="$2"; shift 2 ;;
    --out-dir=*) OUT_DIR="${1#*=}"; shift ;;
    *) shift ;;
  esac
done

mkdir -p "$OUT_DIR"
WORK_TMP=$(mktemp -d "${TMPDIR:-/tmp}/ls_bfov_msi.XXXXXX")
trap 'rm -rf "$WORK_TMP"' EXIT INT TERM

VM_IP='127.0.0.1'
# shellcheck disable=SC2009
PORT=$(ps auxww | grep -i 'qemu.*windows-11' | grep -v grep | sed -n 's/.*hostfwd=tcp::\([0-9]*\)-:22.*/\1/p' | head -n 1 || true)
if [ -z "$PORT" ]; then
  PORT=$(cd "${LIBSCRIPT_ROOT_DIR}/vagrant/windows-11" && vagrant ssh-config | awk '/Port / {print $2}')
fi

KEY="${HOME:-/root}/.vagrant.d/insecure_private_key"
PAYLOAD_TAR="${WORK_TMP}/payload.tar.gz"
BUILD_PS1="${WORK_TMP}/build.ps1"

printf '%s\n' '[INFO] Creating directories on VM...'
ssh -p "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" "vagrant@${VM_IP}" \
  'powershell -Command "New-Item -ItemType Directory -Force -Path C:\libscript"'

printf '%s\n' '[INFO] Archiving repo...'
(
  cd "$LIBSCRIPT_ROOT_DIR"
  tar -czf "$PAYLOAD_TAR" --exclude='.git' --exclude='vagrant' --exclude='tests_tmp' --exclude='build' .
)

printf '%s\n' '[INFO] Uploading archive...'
scp -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" \
  "$PAYLOAD_TAR" "vagrant@${VM_IP}:C:/libscript/payload.tar.gz"

printf '%s\n' '[INFO] Extracting archive on VM...'
ssh -p "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" "vagrant@${VM_IP}" \
  'powershell -Command "cd C:\libscript; tar -xzf payload.tar.gz"'

if [ -d "${LIBSCRIPT_ROOT_DIR}/../cc0-assets/libscript/openedx/assets" ]; then
  set +f
  scp -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" \
    "${LIBSCRIPT_ROOT_DIR}/../cc0-assets/libscript/openedx/assets/"* "vagrant@${VM_IP}:C:/libscript/synthesis/msi/assets/"
  set -f
fi

cat << 'EOF' > "$BUILD_PS1"
$env:PATH += ';' + $env:USERPROFILE + '\.libscript\msi-rs\default\bin;' + $env:USERPROFILE + '\.libscript\msi-rs\v0.0.1\bin'
cd C:\libscript
cmd.exe /c synthesis\msi\build_msi.cmd workloads\apps\openedx --online --out OpenEdX-Setup
cmd.exe /c synthesis\msi\build_msi.cmd workloads\apps\openedx --offline --out OpenEdX-Setup-Offline
EOF

scp -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" \
  "$BUILD_PS1" "vagrant@${VM_IP}:C:/libscript/build.ps1"
ssh -p "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" "vagrant@${VM_IP}" \
  'powershell -ExecutionPolicy Bypass -File C:\libscript\build.ps1'

printf '%s\n' '[INFO] Downloading MSIs...'
scp -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" \
  "vagrant@${VM_IP}:C:/libscript/OpenEdX-Setup.msi" "${OUT_DIR}/OpenEdX-Setup.msi"
scp -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" \
  "vagrant@${VM_IP}:C:/libscript/OpenEdX-Setup-Offline.msi" "${OUT_DIR}/OpenEdX-Setup-Offline.msi"
printf '%s\n' '[PASS] Done!'
