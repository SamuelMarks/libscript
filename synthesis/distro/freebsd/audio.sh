#!/bin/sh
# ## Overview
# Configures audio subsystems (native FreeBSD OSS, PipeWire/WirePlumber, or none)
# inside FreeBSD target sysroot.
# ## Usage
# Configure audio subsystem:
#   synthesis/distro/freebsd/audio.sh [sysroot_path] [subsystem]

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
REPO_ROOT="${LIBSCRIPT_ROOT_DIR}"

SYSROOT="${1:-${LIBSCRIPT_TARGET_SYSROOT:-${REPO_ROOT}/build/freebsd-sysroot}}"
SUBSYSTEM="${2:-oss}"

STAMP_DIR="${SYSROOT}/.libscript_stamps"
STAMP_FILE="${STAMP_DIR}/audio_${SUBSYSTEM}.stamp"

mkdir -p "${STAMP_DIR}" "${SYSROOT}/boot" "${SYSROOT}/etc"

if [ -f "${STAMP_FILE}" ]; then
  printf '[SKIP]     FreeBSD audio subsystem %s already configured in %s\n' "${SUBSYSTEM}" "${SYSROOT}"
  exit 0
fi

printf '[AUDIO]    Configuring audio subsystem: %s...\n' "${SUBSYSTEM}"

case "${SUBSYSTEM}" in
  none)
    printf '[AUDIO]    Audio disabled.\n'
    ;;

  oss)
    # Native FreeBSD Open Sound System
    if ! grep -q 'snd_driver_load="YES"' "${SYSROOT}/boot/loader.conf" 2>/dev/null; then
      printf 'snd_driver_load="YES"\n' >> "${SYSROOT}/boot/loader.conf"
    fi
    # Ensure syscons / devfs permissions for /dev/dsp* without clobbering peer rulesets
    if ! grep -Fq '[localrules=10]' "${SYSROOT}/etc/devfs.rules" 2>/dev/null; then
      printf '[localrules=10]\n' >> "${SYSROOT}/etc/devfs.rules"
    fi
    for _audio_rule in \
      "add path 'dsp*' mode 0666 group audio" \
      "add path 'audio*' mode 0666 group audio"
    do
      if ! grep -Fq "$_audio_rule" "${SYSROOT}/etc/devfs.rules" 2>/dev/null; then
        printf '%s\n' "$_audio_rule" >> "${SYSROOT}/etc/devfs.rules"
      fi
    done
    ;;

  pipewire)
    # PipeWire + WirePlumber daemon integration
    if ! grep -q 'snd_driver_load="YES"' "${SYSROOT}/boot/loader.conf" 2>/dev/null; then
      printf 'snd_driver_load="YES"\n' >> "${SYSROOT}/boot/loader.conf"
    fi
    mkdir -p "${SYSROOT}/usr/local/etc/pipewire"
    ;;

  *)
    printf '[WARN]     Unknown audio subsystem "%s", skipping.\n' "${SUBSYSTEM}" >&2
    ;;
esac

date -u +"%Y-%m-%dT%H:%M:%SZ" > "${STAMP_FILE}.tmp"
mv "${STAMP_FILE}.tmp" "${STAMP_FILE}"
printf '[OK]       Audio subsystem %s configured.\n' "${SUBSYSTEM}"
