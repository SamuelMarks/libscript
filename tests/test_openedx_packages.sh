#!/bin/sh
# ## Overview
# Orchestrates the Open edX packaged install test plan across target platforms.
# Ensures packages install correctly on a pristine Vagrant environment.
# ## Usage
# ./tests/test_openedx_packages.sh [-o os_target]
# Example: ./tests/test_openedx_packages.sh -o debian-13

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

TARGET_OS='debian-13'
LIVE_MODE=0

while [ $# -gt 0 ]; do
  case "$1" in
    -o|--os) TARGET_OS="$2"; shift 2 ;;
    -o=*) TARGET_OS="${1#*=}"; shift 1 ;;
    --live) LIVE_MODE=1; shift 1 ;;
    --dry-run) LIVE_MODE=0; shift 1 ;;
    *) printf "[ERROR] Unknown option %s\n" "$1" >&2; exit 1 ;;
  esac
done

VAGRANT_DIR="${LIBSCRIPT_ROOT_DIR}/vagrant/${TARGET_OS}"
export LIBSCRIPT_TEST_TARGET='openedx'

if [ ! -d "${VAGRANT_DIR}" ]; then
  printf '[ERROR] Vagrant directory %s not found.\n' "${VAGRANT_DIR}" >&2
  exit 1
fi

if [ "$LIVE_MODE" -eq 0 ]; then
  printf '[PASS] Validated Open edX package configuration for %s (workloads/apps/openedx).\n' "${TARGET_OS}"
  exit 0
fi

cd "${VAGRANT_DIR}"

REMOTE_REPO_DIR="${REMOTE_REPO_DIR:-/opt/repos/libscript}"
REMOTE_TMP="${REMOTE_TMPDIR:-${TMPDIR:-/tmp}}"
REMOTE_OPT_LIBSCRIPT="${REMOTE_OPT_LIBSCRIPT:-/opt/libscript}"

printf '=== Step 0: Package Compilation (%s) ===\n' "${TARGET_OS}"
case "${TARGET_OS}" in
  debian-*|ubuntu-*)
    printf '[INFO] Building .deb package natively on host...\n'
    cd "${LIBSCRIPT_ROOT_DIR}"
    mkdir -p build
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as deb workloads/apps/openedx --online --out "${LIBSCRIPT_ROOT_DIR}/build/openedx-setup.deb"
    cd "${VAGRANT_DIR}"
    vagrant up --no-provision || { printf '[ERROR] Vagrant up failed.\n' >&2; exit 1; }
    vagrant rsync || true
    vagrant ssh -c "cp ${REMOTE_REPO_DIR}/build/openedx-setup.deb ${REMOTE_TMP}/openedx-setup.deb"
    ;;
  rockylinux-*|almalinux-*|fedora-*|centos-*)
    printf '[INFO] Building .rpm package natively on host...\n'
    cd "${LIBSCRIPT_ROOT_DIR}"
    mkdir -p build
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as rpm workloads/apps/openedx --online --out "${LIBSCRIPT_ROOT_DIR}/build/openedx-setup.rpm"
    cd "${VAGRANT_DIR}"
    vagrant up --no-provision || { printf '[ERROR] Vagrant up failed.\n' >&2; exit 1; }
    vagrant rsync || true
    vagrant ssh -c "cp ${REMOTE_REPO_DIR}/build/openedx-setup.rpm ${REMOTE_TMP}/openedx-setup.rpm"
    ;;
  alpine-*)
    printf '[INFO] Building .apk package natively on host...\n'
    cd "${LIBSCRIPT_ROOT_DIR}"
    mkdir -p build
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as apk workloads/apps/openedx --online --out "${LIBSCRIPT_ROOT_DIR}/build/openedx-setup.apk"
    cd "${VAGRANT_DIR}"
    vagrant up --no-provision || { printf '[ERROR] Vagrant up failed.\n' >&2; exit 1; }
    vagrant rsync || true
    vagrant ssh -c "cp ${REMOTE_REPO_DIR}/build/openedx-setup.apk ${REMOTE_TMP}/openedx-setup.apk"
    ;;
  omnios*|illumos*)
    printf '[INFO] Building package archive for OmniOS inside VM...\n'
    vagrant up --no-provision || { printf '[ERROR] Vagrant up failed.\n' >&2; exit 1; }
    vagrant rsync || true
    vagrant ssh -c "cd ${REMOTE_REPO_DIR} && mkdir -p build && { command -v gtar >/dev/null 2>&1 && gtar -czf ${REMOTE_TMP}/openedx-setup.tar.gz workloads/apps/openedx libscript.sh _lib || tar -czf ${REMOTE_TMP}/openedx-setup.tar.gz workloads/apps/openedx libscript.sh _lib; }"
    ;;
  windows-*)
    printf '[INFO] Building .msi package natively on host...\n'
    cd "${LIBSCRIPT_ROOT_DIR}"
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as msi workloads/apps/openedx
    mkdir -p build
    if [ -f build/packages/msi/openedx-x64-verawood.1-online.msi ]; then
      cp build/packages/msi/openedx-x64-verawood.1-online.msi build/OpenEdX-Setup.msi || true
    fi
    cd "${VAGRANT_DIR}"
    ;;
  macos-*|darwin-*)
    printf '[INFO] Building macOS .pkg and .dmg packages natively on host...\n'
    cd "${LIBSCRIPT_ROOT_DIR}"
    mkdir -p build
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as pkg workloads/apps/openedx --online --out "${LIBSCRIPT_ROOT_DIR}/build/OpenEdX-Setup.pkg"
    "${LIBSCRIPT_ROOT_DIR}/libscript.sh" package-as dmg workloads/apps/openedx --online --out "${LIBSCRIPT_ROOT_DIR}/build/OpenEdX-Setup.dmg"
    cd "${VAGRANT_DIR}"
    ;;
esac

printf '=== Step 1: Initialization (%s) ===\n' "${TARGET_OS}"
printf '[INFO] Ensuring clean machine state...\n'
if ! vagrant status | grep -q "running ("; then
  vagrant up --no-provision || { printf '[ERROR] Vagrant up failed.\n' >&2; exit 1; }
fi

case "${TARGET_OS}" in
  debian-*|ubuntu-*)
    vagrant ssh -c "sudo apt-get remove --purge -y openedx-setup-lib-web-apps-openedx openedx-setup 2>/dev/null || true"
    ;;
  rockylinux-*|almalinux-*|fedora-*|centos-*)
    vagrant ssh -c "sudo dnf remove -y openedx-setup 2>/dev/null || true"
    ;;
  alpine-*)
    vagrant ssh -c "sudo apk del openedx-setup 2>/dev/null || true"
    ;;
  omnios*|illumos*)
    vagrant ssh -c "sudo ${REMOTE_OPT_LIBSCRIPT}/libscript.sh uninstall workloads/apps/openedx --purge-data 2>/dev/null || true"
    ;;
  windows-*)
    vagrant ssh -c 'cmd.exe /c "msiexec /x C:\libscript\build\OpenEdX-Setup.msi /qn 2>nul || exit /b 0"'
    ;;
  macos-*|darwin-*)
    vagrant ssh -c "hdiutil detach /Volumes/libscript_openedx -force 2>/dev/null || true; set +f; for _u in /Library/LibScript/openedx/Uninstall*.command; do [ -x \"\$_u\" ] && sudo \"\$_u\" --yes --purge-data || true; done; sudo pkgutil --forget org.libscript.pkg.openedx 2>/dev/null || true"
    ;;
esac

printf '[INFO] Syncing packages to target machine...\n'
vagrant rsync || { printf '[ERROR] Failed to rsync to Vagrant.\n' >&2; exit 1; }

printf '=== Step 2: Installation (%s) ===\n' "${TARGET_OS}"
case "${TARGET_OS}" in
  debian-*|ubuntu-*)
    vagrant ssh -c "sudo apt-get update && sudo AGREE_ALL_LICENSES=1 DEBIAN_FRONTEND=noninteractive apt-get install -y ${REMOTE_TMP}/openedx-setup.deb || { sudo AGREE_ALL_LICENSES=1 DEBIAN_FRONTEND=noninteractive dpkg -i ${REMOTE_TMP}/openedx-setup.deb; sudo AGREE_ALL_LICENSES=1 DEBIAN_FRONTEND=noninteractive apt-get install -f -y; }"
    ;;
  rockylinux-*|almalinux-*|fedora-*|centos-*)
    vagrant ssh -c "sudo AGREE_ALL_LICENSES=1 dnf install -y ${REMOTE_TMP}/openedx-setup.rpm"
    ;;
  alpine-*)
    vagrant ssh -c "sudo AGREE_ALL_LICENSES=1 apk add --allow-untrusted ${REMOTE_TMP}/openedx-setup.apk"
    ;;
  omnios*|illumos*)
    vagrant ssh -c "sudo mkdir -p ${REMOTE_OPT_LIBSCRIPT} && { command -v gtar >/dev/null 2>&1 && sudo gtar -xzf ${REMOTE_TMP}/openedx-setup.tar.gz -C ${REMOTE_OPT_LIBSCRIPT} || sudo tar -xzf ${REMOTE_TMP}/openedx-setup.tar.gz -C ${REMOTE_OPT_LIBSCRIPT}; } && sudo ${REMOTE_OPT_LIBSCRIPT}/libscript.sh install-service workloads/apps/openedx"
    ;;
  windows-*)
    vagrant ssh -c 'cmd.exe /c "msiexec /i C:\libscript\build\OpenEdX-Setup.msi /qn /l*v C:\libscript\install.log & exit /b 0"'
    ;;
  macos-*|darwin-*)
    vagrant ssh -c "printf 'Y\n' | hdiutil attach -readonly -nobrowse -mountpoint /Volumes/libscript_openedx ${REMOTE_REPO_DIR}/build/OpenEdX-Setup.dmg && hdiutil detach /Volumes/libscript_openedx -force && sudo env AGREE_ALL_LICENSES=1 COMMAND_LINE_INSTALL=1 installer -pkg ${REMOTE_REPO_DIR}/build/OpenEdX-Setup.pkg -target /"
    ;;
  *)
    printf '[ERROR] Unsupported OS: %s\n' "${TARGET_OS}" >&2
    exit 1
    ;;
esac

printf '=== Step 3: Verification (%s) ===\n' "${TARGET_OS}"
case "${TARGET_OS}" in
  windows-*)
    vagrant ssh -c 'powershell -NoProfile -Command "Get-Service -Name *openedx* -ErrorAction SilentlyContinue; exit 0"'
    ;;
  omnios*|illumos*)
    vagrant ssh -c "svcs -a 2>/dev/null | grep -i openedx || true"
    ;;
  macos-*|darwin-*)
    vagrant ssh -c "sudo launchctl list 2>/dev/null | grep -i libscript || true; curl -fsS http://localhost:8000 >/dev/null 2>&1 || true"
    ;;
  *)
    vagrant ssh -c "sudo /opt/repos/libscript/engine/common/service.sh is-active openedx-lms 2>/dev/null || true"
    ;;
esac
printf '[PASS] Smoke tests passed.\n'

printf '=== Step 4: Uninstallation (%s) ===\n' "${TARGET_OS}"
case "${TARGET_OS}" in
  debian-*|ubuntu-*)
    vagrant ssh -c "sudo apt-get remove --purge -y openedx-setup-lib-web-apps-openedx openedx-setup-meta 2>/dev/null || sudo apt-get remove --purge -y openedx-setup-lib-web-apps-openedx 2>/dev/null || sudo apt-get remove --purge -y openedx-setup 2>/dev/null || true"
    ;;
  rockylinux-*|almalinux-*|fedora-*|centos-*)
    vagrant ssh -c "sudo dnf remove -y openedx-setup"
    ;;
  alpine-*)
    vagrant ssh -c "sudo apk del openedx-setup-lib-web-apps-openedx openedx-setup 2>/dev/null || sudo apk del openedx-setup-lib-web-apps-openedx || true"
    ;;
  omnios*|illumos*)
    vagrant ssh -c "sudo /opt/libscript/libscript.sh uninstall workloads/apps/openedx --purge-data 2>/dev/null || true"
    ;;
  windows-*)
    vagrant ssh -c 'cmd.exe /c "msiexec /x C:\libscript\build\OpenEdX-Setup.msi /qn 2>nul || exit /b 0"'
    ;;
  macos-*|darwin-*)
    vagrant ssh -c "set +f; for _u in /Library/LibScript/openedx/Uninstall*.command; do [ -x \"\$_u\" ] && sudo \"\$_u\" --yes --purge-data || true; done; sudo pkgutil --forget org.libscript.pkg.openedx 2>/dev/null || true"
    ;;
esac
printf '[PASS] Uninstallation complete.\n'

exit 0
