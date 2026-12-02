#!/bin/sh
# ## Overview
# Templates the FHS staging root, `systemd` & `OpenRC` service units, DEP-5/`%license` files,
# and reference-counted POSIX `/bin/sh` lifecycle scripts (`preinst`, `postinst`, `prerm`, `postrm`)
# for a standalone reusable modular Linux component (`libscript-<component>`).
#
# ## Usage
# ./synthesis/linux/template_component_linux_pkg.sh --component <name> --version <ver> --stage-dir <dir> [--variant online|offline] [--offline-source <dir>]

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
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

COMP_NAME=''
COMP_VER='1.0.0'
STAGE_DIR=''
VARIANT='online'
OFFLINE_SRC=''
REG_JSON="${SCRIPT_DIR}/linux_receipt_registry.json"

# ## show_help
# Displays CLI options for template_component_linux_pkg.sh.
show_help() {
  printf 'Usage: %s --component <name> --version <ver> --stage-dir <dir> [--variant online|offline] [--offline-source <dir>]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --component) COMP_NAME="$2"; shift 2 ;;
    --component=*) COMP_NAME="${1#*=}"; shift ;;
    --version) COMP_VER="$2"; shift 2 ;;
    --version=*) COMP_VER="${1#*=}"; shift ;;
    --stage-dir) STAGE_DIR="$2"; shift 2 ;;
    --stage-dir=*) STAGE_DIR="${1#*=}"; shift ;;
    --variant) VARIANT="$2"; shift 2 ;;
    --variant=*) VARIANT="${1#*=}"; shift ;;
    --offline-source) OFFLINE_SRC="$2"; shift 2 ;;
    --offline-source=*) OFFLINE_SRC="${1#*=}"; shift ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

if [ -z "$COMP_NAME" ] || [ -z "$STAGE_DIR" ]; then
  printf '[ERROR] --component and --stage-dir are required.\n' >&2
  exit 1
fi

PKG_NAME="libscript-${COMP_NAME}"
COMP_TITLE="${COMP_NAME} Service/Runtime"
INST_PREFIX="/opt/libscript/${COMP_NAME}"
DATA_DIR="/var/lib/libscript/${COMP_NAME}/data"
SYSD_UNIT=''
OPENRC_SVC=''
PROVIDES_CSV=''

if command -v jq >/dev/null 2>&1 && [ -f "$REG_JSON" ]; then
  PKG_NAME=$(jq -r --arg c "$COMP_NAME" '.components[$c].pkg_name // ("libscript-" + $c)' "$REG_JSON")
  COMP_TITLE=$(jq -r --arg c "$COMP_NAME" '.components[$c].title // ($c + " Service/Runtime")' "$REG_JSON")
  INST_PREFIX=$(jq -r --arg c "$COMP_NAME" '.components[$c].install_prefix // ("/opt/libscript/" + $c)' "$REG_JSON")
  DATA_DIR=$(jq -r --arg c "$COMP_NAME" '.components[$c].data_dir // empty' "$REG_JSON")
  SYSD_UNIT=$(jq -r --arg c "$COMP_NAME" '.components[$c].systemd_unit // empty' "$REG_JSON")
  OPENRC_SVC=$(jq -r --arg c "$COMP_NAME" '.components[$c].openrc_service // empty' "$REG_JSON")
  PROVIDES_CSV=$(jq -r --arg c "$COMP_NAME" '([.components[$c].virtual_provides[]?] | join(", ")) // ""' "$REG_JSON")
fi

ROOT_DIR="${STAGE_DIR}/root"
HOOKS_DIR="${STAGE_DIR}/hooks"
REL_PREFIX="${INST_PREFIX#/}"
mkdir -p "${ROOT_DIR}/${REL_PREFIX}" \
  "${ROOT_DIR}/usr/share/doc/${PKG_NAME}" \
  "${ROOT_DIR}/usr/share/licenses/${PKG_NAME}" \
  "${ROOT_DIR}/var/lib/libscript/receipts/${COMP_NAME}" \
  "$HOOKS_DIR"

printf 'component=%s\nversion=%s\nvariant=%s\n' "$COMP_NAME" "$COMP_VER" "$VARIANT" > "${ROOT_DIR}/${REL_PREFIX}/component.meta"

if [ "$VARIANT" = 'offline' ] && [ -n "$OFFLINE_SRC" ] && [ -d "$OFFLINE_SRC" ]; then
  mkdir -p "${ROOT_DIR}/${REL_PREFIX}/cache"
  set +f
  for _af in "${OFFLINE_SRC}/${COMP_NAME}"* "${OFFLINE_SRC}"/*"${COMP_NAME}"*; do
    if [ -f "$_af" ]; then
      cp -f "$_af" "${ROOT_DIR}/${REL_PREFIX}/cache/"
    fi
  done
  set -f
fi

# DEP-5 copyright & %license
cat << EOF_CPR > "${ROOT_DIR}/usr/share/doc/${PKG_NAME}/copyright"
Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: ${COMP_NAME}
Source: https://github.com/SamuelMarks/libscript

Files: *
Copyright: Upstream ${COMP_TITLE} Contributors & LibScript Authors
License: MIT
 Permission is hereby granted, free of charge, to any person obtaining a copy
 of this packaging metadata to deal in the Software without restriction.
EOF_CPR
cp -f "${ROOT_DIR}/usr/share/doc/${PKG_NAME}/copyright" "${ROOT_DIR}/usr/share/licenses/${PKG_NAME}/LICENSE"

# Systemd & OpenRC daemon units when component is a service daemon
if [ -n "$SYSD_UNIT" ]; then
  mkdir -p "${ROOT_DIR}/lib/systemd/system"
  cat << EOF_UNIT > "${ROOT_DIR}/lib/systemd/system/${SYSD_UNIT}"
[Unit]
Description=LibScript Managed ${COMP_TITLE} (${COMP_VER})
After=network.target

[Service]
Type=simple
ExecStart=/opt/libscript/engine/libscript.sh start ${COMP_NAME}
ExecStop=/opt/libscript/engine/libscript.sh stop ${COMP_NAME}
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF_UNIT
fi

if [ -n "$OPENRC_SVC" ]; then
  mkdir -p "${ROOT_DIR}/etc/init.d"
  cat << EOF_ORC > "${ROOT_DIR}/etc/init.d/${OPENRC_SVC}"
#!/sbin/openrc-run
# ## Overview
# Alpine OpenRC service script for ${COMP_TITLE} (${PKG_NAME}).
# ## Usage
# rc-service ${OPENRC_SVC} <start|stop|status>
name="${COMP_TITLE}"
command="/opt/libscript/engine/libscript.sh"
command_args="start ${COMP_NAME}"
command_background="yes"
pidfile="/run/${OPENRC_SVC}.pid"

depend() {
  need net
}
EOF_ORC
  chmod 0755 "${ROOT_DIR}/etc/init.d/${OPENRC_SVC}"
fi

# Lifecycle scripts (ShellCheck-clean POSIX /bin/sh)
_prop_off='0'
[ "$VARIANT" = 'offline' ] && _prop_off='1'

cat << EOF_PRE > "${HOOKS_DIR}/preinst"
#!/bin/sh
# ## Overview
# Pre-installation hook for modular component ${PKG_NAME} (${COMP_VER}).
# ## Usage
# Invoked automatically by dpkg, rpm, or apk prior to unpacking.
set -feu
COMP_DATA_DIR='${DATA_DIR}'
mkdir -p '/var/lib/libscript/receipts/${COMP_NAME}' '/var/log/libscript' 2>/dev/null || true
if [ -n "\$COMP_DATA_DIR" ]; then
  mkdir -p "\$COMP_DATA_DIR" 2>/dev/null || true
fi
exit 0
EOF_PRE

cat << EOF_POST > "${HOOKS_DIR}/postinst"
#!/bin/sh
# ## Overview
# Post-installation hook for modular component ${PKG_NAME} (${COMP_VER}) registering reference
# counts and provisioning via LibScript engine when available.
# ## Usage
# Invoked automatically by dpkg, rpm, or apk after payload extraction.
set -feu
PROP_OFFLINE='${_prop_off}'
CALLER_ID="\${LIBSCRIPT_CALLER_APP_ID:-standalone}"
mkdir -p '/var/lib/libscript/receipts/${COMP_NAME}' '/var/log/libscript' 2>/dev/null || true
INSTALL_LOG='/var/log/libscript/${PKG_NAME}-install.log'
: > "\$INSTALL_LOG" 2>/dev/null || INSTALL_LOG="/tmp/${PKG_NAME}-install.log"
chmod 0600 "\$INSTALL_LOG" 2>/dev/null || true

if [ "\$PROP_OFFLINE" = '1' ]; then
  LIBSCRIPT_OFFLINE=1
  LIBSCRIPT_FORCE_OFFLINE=1
  export LIBSCRIPT_OFFLINE LIBSCRIPT_FORCE_OFFLINE
fi

printf 'caller=%s\nversion=${COMP_VER}\n' "\$CALLER_ID" > "/var/lib/libscript/receipts/${COMP_NAME}/\${CALLER_ID}.ref" 2>/dev/null || true

if [ "\${LIBSCRIPT_SKIP_DAEMON_EXEC:-0}" != '1' ]; then
  if [ -x '/opt/libscript/engine/libscript.sh' ]; then
    '/opt/libscript/engine/libscript.sh' install '${COMP_NAME}' '${COMP_VER}' >> "\$INSTALL_LOG" 2>&1 || true
  elif command -v libscript.sh >/dev/null 2>&1; then
    libscript.sh install '${COMP_NAME}' '${COMP_VER}' >> "\$INSTALL_LOG" 2>&1 || true
  fi
fi
exit 0
EOF_POST

cat << EOF_PRERM > "${HOOKS_DIR}/prerm"
#!/bin/sh
# ## Overview
# Reference-count-aware pre-removal hook for ${PKG_NAME} preserving shared services while active
# consumers remain and keeping persistent data unless purge is explicitly requested.
# ## Usage
# Invoked automatically by dpkg, rpm, or apk prior to package removal.
set -feu
ACTION_ARG="\${1:-remove}"
# RPM passes remaining instance count as \$1 (1 = upgrade -> do not tear down!)
if [ "\$ACTION_ARG" = '1' ] || [ "\$ACTION_ARG" = 'upgrade' ]; then
  exit 0
fi

CALLER_ID="\${LIBSCRIPT_CALLER_APP_ID:-standalone}"
rm -f "/var/lib/libscript/receipts/${COMP_NAME}/\${CALLER_ID}.ref" 2>/dev/null || true

REM_REFS=0
if [ -d '/var/lib/libscript/receipts/${COMP_NAME}' ]; then
  set +f
  for _rf in '/var/lib/libscript/receipts/${COMP_NAME}'/*.ref; do
    [ -f "\$_rf" ] && REM_REFS=\$((REM_REFS + 1))
  done
  set -f
fi

if [ "\$REM_REFS" -gt 0 ]; then
  printf '[KEEP] Retaining running ${COMP_NAME} daemon (%s active tenant reference(s)).\n' "\$REM_REFS"
  exit 0
fi

if [ "\${LIBSCRIPT_SKIP_DAEMON_EXEC:-0}" != '1' ]; then
  if [ -x '/opt/libscript/engine/libscript.sh' ]; then
    '/opt/libscript/engine/libscript.sh' stop '${COMP_NAME}' >/dev/null 2>&1 || true
  fi
fi
exit 0
EOF_PRERM

cat << EOF_POSTRM > "${HOOKS_DIR}/postrm"
#!/bin/sh
# ## Overview
# Post-removal hook for ${PKG_NAME} purging persistent state strictly on \`purge\` or \`PURGE_${COMP_NAME}=--purge-data\`.
# ## Usage
# Invoked automatically by dpkg, rpm, or apk after package removal.
set -feu
ACTION_ARG="\${1:-remove}"
COMP_DATA_DIR='${DATA_DIR}'
if [ "\$ACTION_ARG" = 'purge' ] || [ "\${PURGE_${COMP_NAME}:-}" = '--purge-data' ]; then
  if [ -n "\$COMP_DATA_DIR" ]; then
    rm -rf "\$COMP_DATA_DIR" 2>/dev/null || true
  fi
fi
exit 0
EOF_POSTRM

chmod 0755 "${HOOKS_DIR}/preinst" "${HOOKS_DIR}/postinst" "${HOOKS_DIR}/prerm" "${HOOKS_DIR}/postrm"

cat << EOF_META > "${STAGE_DIR}/component_meta.env"
PKG_NAME='${PKG_NAME}'
COMP_NAME='${COMP_NAME}'
COMP_VER='${COMP_VER}'
COMP_TITLE='${COMP_TITLE}'
PROVIDES_CSV='${PROVIDES_CSV}'
SYSD_UNIT='${SYSD_UNIT}'
OPENRC_SVC='${OPENRC_SVC}'
EOF_META
