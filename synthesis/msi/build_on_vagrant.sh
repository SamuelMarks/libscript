#!/bin/sh
# ## Overview
# Uploads pre-generated WiX (.wxs) manifests to a local Windows 11 Vagrant VM, compiles online and
# offline MSIs via WiX Toolset inside a temporary workspace, and downloads the resulting MSI files.
#
# ## Usage
#   ./synthesis/msi/build_on_vagrant.sh [--out-dir <dir>]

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
WORK_TMP=$(mktemp -d "${TMPDIR:-/tmp}/ls_bov_msi.XXXXXX")
trap 'rm -rf "$WORK_TMP"' EXIT INT TERM

VM_IP='127.0.0.1'
PORT=$(cd "${LIBSCRIPT_ROOT_DIR}/vagrant/windows-11" && vagrant ssh-config | awk '/Port / {print $2}')
KEY="${HOME:-/root}/.vagrant.d/insecure_private_key"

WXS_SRC_DIR="$OUT_DIR"
if [ ! -f "${WXS_SRC_DIR}/OpenEdX-Setup.wxs" ] && [ -f "${SCRIPT_DIR}/OpenEdX-Setup.wxs" ]; then
  WXS_SRC_DIR="$SCRIPT_DIR"
fi

printf '%s\n' '[INFO] Creating directories on VM...'
ssh -p "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" "vagrant@${VM_IP}" \
  'powershell -Command "New-Item -ItemType Directory -Force -Path C:\libscript\synthesis\msi"'

printf '%s\n' '[INFO] Uploading WXS files...'
scp -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" \
  "${WXS_SRC_DIR}/OpenEdX-Setup.wxs" \
  "${WXS_SRC_DIR}/OpenEdX-Setup_payload.wxs" \
  "${WXS_SRC_DIR}/OpenEdX-Setup-Offline.wxs" \
  "${WXS_SRC_DIR}/OpenEdX-Setup-Offline_payload.wxs" \
  "vagrant@${VM_IP}:C:/libscript/synthesis/msi/"

BUILD_PS1="${WORK_TMP}/build.ps1"
cat << 'PS1_EOF' > "$BUILD_PS1"
$env:Path += ';' + $env:USERPROFILE + '\.libscript\wix\3.14\bin'
Set-Location C:\libscript\synthesis\msi
Write-Host "[INFO] Building Online MSI..."
candle.exe -nologo -out OpenEdX-Setup.wixobj OpenEdX-Setup.wxs
candle.exe -nologo -out OpenEdX-Setup_payload.wixobj OpenEdX-Setup_payload.wxs
light.exe -nologo -sval -ext WixUIExtension -out OpenEdX-Setup.msi OpenEdX-Setup.wixobj OpenEdX-Setup_payload.wixobj

Write-Host "[INFO] Building Offline MSI..."
candle.exe -nologo -out OpenEdX-Setup-Offline.wixobj OpenEdX-Setup-Offline.wxs
candle.exe -nologo -out OpenEdX-Setup-Offline_payload.wixobj OpenEdX-Setup-Offline_payload.wxs
light.exe -nologo -sval -ext WixUIExtension -out OpenEdX-Setup-Offline.msi OpenEdX-Setup-Offline.wixobj OpenEdX-Setup-Offline_payload.wixobj
PS1_EOF

scp -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" \
  "$BUILD_PS1" "vagrant@${VM_IP}:C:/libscript/synthesis/msi/build.ps1"
ssh -p "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" "vagrant@${VM_IP}" \
  'powershell -ExecutionPolicy Bypass -File C:\libscript\synthesis\msi\build.ps1'

printf '%s\n' '[INFO] Downloading MSIs...'
scp -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" \
  "vagrant@${VM_IP}:C:/libscript/synthesis/msi/OpenEdX-Setup.msi" "${OUT_DIR}/OpenEdX-Setup.msi"
scp -P "$PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$KEY" \
  "vagrant@${VM_IP}:C:/libscript/synthesis/msi/OpenEdX-Setup-Offline.msi" "${OUT_DIR}/OpenEdX-Setup-Offline.msi"
printf '%s\n' '[PASS] Done!'
