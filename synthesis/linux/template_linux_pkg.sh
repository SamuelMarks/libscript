#!/bin/sh
# ## Overview
# Generates normalized Linux FHS directory definitions, Debian `debconf` (`config` + `templates`)
# and `<name>_preseed.cfg`, `<name>_seed.env.example`, custom `services[]` `systemd` & `OpenRC`
# units, and EULA/port/offline/secret-scrubbing lifecycle hooks from a `packaging.json` manifest.
#
# ## Usage
# ./synthesis/linux/template_linux_pkg.sh <PACKAGING_JSON> --stage-dir <dir> [--preseed-out <file>] [--seed-out <file>] [--variant online|offline]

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

PKG_JSON=''
STAGE_DIR=''
PRESEED_OUT=''
SEED_OUT=''
VARIANT='online'
ONLINE_REMOTE_REPO=0
REPO_BASE_URL=''
APP_NAME_OVR=''
APP_VER_OVR=''
USER_MODE=0

# ## show_help
# Displays CLI options for template_linux_pkg.sh.
show_help() {
  printf 'Usage: %s <PACKAGING_JSON> --stage-dir <dir> [--preseed-out <file>] [--seed-out <file>] [--variant online|offline]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --stage-dir) STAGE_DIR="$2"; shift 2 ;;
    --stage-dir=*) STAGE_DIR="${1#*=}"; shift ;;
    --preseed-out) PRESEED_OUT="$2"; shift 2 ;;
    --preseed-out=*) PRESEED_OUT="${1#*=}"; shift ;;
    --seed-out) SEED_OUT="$2"; shift 2 ;;
    --seed-out=*) SEED_OUT="${1#*=}"; shift ;;
    --variant) VARIANT="$2"; shift 2 ;;
    --variant=*) VARIANT="${1#*=}"; shift ;;
    --online-remote-repo) ONLINE_REMOTE_REPO=1; shift ;;
    --repo-base-url) REPO_BASE_URL="$2"; shift 2 ;;
    --repo-base-url=*) REPO_BASE_URL="${1#*=}"; shift ;;
    --app-name) APP_NAME_OVR="$2"; shift 2 ;;
    --app-name=*) APP_NAME_OVR="${1#*=}"; shift ;;
    --app-version) APP_VER_OVR="$2"; shift 2 ;;
    --app-version=*) APP_VER_OVR="${1#*=}"; shift ;;
    --user-mode) USER_MODE=1; shift ;;
    *)
      [ -z "$PKG_JSON" ] && PKG_JSON="$1"
      shift
      ;;
  esac
done

if [ -z "$PKG_JSON" ] || [ ! -f "$PKG_JSON" ] || [ -z "$STAGE_DIR" ]; then
  printf '[ERROR] PACKAGING_JSON and --stage-dir are required.\n' >&2
  exit 1
fi

mkdir -p "${STAGE_DIR}/debconf" "${STAGE_DIR}/hooks" "${STAGE_DIR}/init_units/systemd" "${STAGE_DIR}/init_units/openrc"

RAW_ID=$(jq -r '.name // .app_id // "libscript-app"' "$PKG_JSON")
APP_ID=$(printf '%s' "$RAW_ID" | tr '[:upper:]_' '[:lower:]-' | sed 's/[^a-z0-9+.-]/-/g; s/^-*//; s/-*$//')
[ -z "$APP_ID" ] && APP_ID='libscript-app'
APP_TITLE="${APP_NAME_OVR:-$(jq -r '.title // .app_title // .name // "LibScript Deployment"' "$PKG_JSON")}"
APP_VERSION="${APP_VER_OVR:-$(jq -r '.version // "1.0.0"' "$PKG_JSON")}"
PUBLISHER=$(jq -r '.publisher // .manufacturer // "LibScript Open Source Project"' "$PKG_JSON")
HOMEPAGE=$(jq -r '.website // .url // "https://github.com/SamuelMarks/libscript"' "$PKG_JSON")
REQ_LIC=$(jq -r 'if .branding.require_all_accepted == false or .require_all_licenses_accepted == false then "0" else "1" end' "$PKG_JSON")
PRIMARY_PORT=$(jq -r '.services[0].port_binding // .wizard_copy.port_1_default // "8000"' "$PKG_JSON")
DB_ENGINE=$(jq -r '.database_contracts[0].engine // .database_contract.engine // "postgres"' "$PKG_JSON")
DB_SCHEMA=$(jq -r --arg d "$APP_ID" '.database_contracts[0].default_schema_name // .database_contract.default_schema_name // ($d | gsub("-"; "_"))' "$PKG_JSON")
VHOST_DOM=$(jq -r '.logical_resources[]? | select(.type=="virtual_host") | .virtual_hosts.server_name // empty' "$PKG_JSON" | head -n 1)
case "$VHOST_DOM" in '['*|'') VHOST_DOM="${APP_ID}.local" ;; esac

LINUX_APP_DIR=$(jq -r --arg a "$APP_ID" '.directories.linux_app_default // .install_dir_default // ("/opt/libscript/" + $a)' "$PKG_JSON" | sed "s/\[ProductName\]/${APP_ID}/g")
LINUX_DATA_DIR=$(jq -r --arg a "$APP_ID" '.directories.linux_data_default // ("/var/lib/libscript/" + $a + "/data")' "$PKG_JSON" | sed "s/\[ProductName\]/${APP_ID}/g")
LINUX_LOGS_DIR=$(jq -r --arg a "$APP_ID" '.directories.linux_logs_default // ("/var/log/libscript/" + $a)' "$PKG_JSON" | sed "s/\[ProductName\]/${APP_ID}/g")
LINUX_BACKUPS_DIR=$(jq -r --arg a "$APP_ID" '.directories.linux_backups_default // ("/var/backups/libscript/" + $a)' "$PKG_JSON" | sed "s/\[ProductName\]/${APP_ID}/g")
LINUX_CONF_DIR=$(jq -r --arg a "$APP_ID" '.directories.linux_config_default // ("/etc/libscript/" + $a)' "$PKG_JSON" | sed "s/\[ProductName\]/${APP_ID}/g")

if [ "$USER_MODE" -eq 1 ]; then
  LINUX_APP_DIR="/opt/libscript-user/${APP_ID}"
  LINUX_CONF_DIR="${LINUX_APP_DIR}/etc"
fi

CHAINED_CSV=$(jq -r '([.chained_packages[]? | (.id // (.component | split("/") | last))] | join(",")) // ""' "$PKG_JSON")
RECOMMENDS_CSV=$(jq -r '([.linux_package.recommends[]?] | join(", ")) // ""' "$PKG_JSON")
SUGGESTS_CSV=$(jq -r '([.linux_package.suggests[]?] | join(", ")) // ""' "$PKG_JSON")
CONFLICTS_CSV=$(jq -r '([.linux_package.conflicts[]?] | join(", ")) // ""' "$PKG_JSON")
SECTION=$(jq -r '.linux_package.section // "admin"' "$PKG_JSON")
PRIORITY=$(jq -r '.linux_package.priority // "optional"' "$PKG_JSON")
RPM_GROUP=$(jq -r '.linux_package.rpm_group // "Applications/System"' "$PKG_JSON")
MAINT_EMAIL=$(jq -r '.linux_package.maintainer_email // "libscript@local"' "$PKG_JSON")

cat << EOF_DIRS > "${STAGE_DIR}/directories.env"
APP_ID='${APP_ID}'
APP_TITLE='${APP_TITLE}'
APP_VERSION='${APP_VERSION}'
PUBLISHER='${PUBLISHER}'
HOMEPAGE='${HOMEPAGE}'
REQ_LIC='${REQ_LIC}'
PRIMARY_PORT='${PRIMARY_PORT}'
DB_ENGINE='${DB_ENGINE}'
DB_SCHEMA='${DB_SCHEMA}'
VHOST_DOM='${VHOST_DOM}'
LINUX_APP_DIR='${LINUX_APP_DIR}'
LINUX_DATA_DIR='${LINUX_DATA_DIR}'
LINUX_LOGS_DIR='${LINUX_LOGS_DIR}'
LINUX_BACKUPS_DIR='${LINUX_BACKUPS_DIR}'
LINUX_CONF_DIR='${LINUX_CONF_DIR}'
CHAINED_CSV='${CHAINED_CSV}'
RECOMMENDS_CSV='${RECOMMENDS_CSV}'
SUGGESTS_CSV='${SUGGESTS_CSV}'
CONFLICTS_CSV='${CONFLICTS_CSV}'
SECTION='${SECTION}'
PRIORITY='${PRIORITY}'
RPM_GROUP='${RPM_GROUP}'
MAINT_EMAIL='${MAINT_EMAIL}'
REPO_BASE_URL='${REPO_BASE_URL}'
EOF_DIRS

# 1. Debian Debconf templates + config + preseed
DEB_PKG_NAME="${APP_ID}"
cat << EOF_TPL > "${STAGE_DIR}/debconf/templates"
Template: ${DEB_PKG_NAME}/agree_eula
Type: boolean
Default: false
Description: Do you accept all bundled software license agreements for ${APP_TITLE}?
 ${APP_TITLE} bundles components governed by open-source and upstream EULAs
 installed under /usr/share/doc/${DEB_PKG_NAME}/copyright.

Template: ${DEB_PKG_NAME}/http_port
Type: string
Default: ${PRIMARY_PORT}
Description: Primary HTTP port for ${APP_TITLE}:
 Specify the TCP port on which ${APP_TITLE} should listen.

Template: ${DEB_PKG_NAME}/db_strategy
Type: select
Choices: local, remote
Default: local
Description: Database provisioning strategy for ${APP_TITLE}:
 Choose 'local' to share or install a local ${DB_ENGINE} service, or 'remote'
 to connect to an external managed database (RDS / Cloud SQL).

Template: ${DEB_PKG_NAME}/db_password
Type: password
Default:
Description: Database password for tenant ${DB_SCHEMA} (masked):
 Leave blank to generate a random credential stored with 0600 permissions.
EOF_TPL

cat << EOF_CFG > "${STAGE_DIR}/debconf/config"
#!/bin/sh
# ## Overview
# Debian debconf interactive configuration wizard for ${APP_TITLE} (${DEB_PKG_NAME}).
# ## Usage
# Invoked automatically by dpkg-preconfigure / dpkg prior to preinst.
set -fe
if [ -f /usr/share/debconf/confmodule ]; then
  # shellcheck disable=SC1091
  . /usr/share/debconf/confmodule
  db_input high '${DEB_PKG_NAME}/agree_eula' || true
  db_input medium '${DEB_PKG_NAME}/http_port' || true
  db_input medium '${DEB_PKG_NAME}/db_strategy' || true
  db_input medium '${DEB_PKG_NAME}/db_password' || true
  db_go || true
fi
exit 0
EOF_CFG
chmod 0755 "${STAGE_DIR}/debconf/config"

if [ -n "$PRESEED_OUT" ]; then
  mkdir -p "$(dirname "$PRESEED_OUT")"
  _preseed_bn=$(basename "$PRESEED_OUT")
  cat << EOF_PRE_CFG > "$PRESEED_OUT"
# Debconf unattended preseed answers for ${APP_TITLE} (${DEB_PKG_NAME})
# Usage: debconf-set-selections < ${_preseed_bn}
${DEB_PKG_NAME} ${DEB_PKG_NAME}/agree_eula boolean true
${DEB_PKG_NAME} ${DEB_PKG_NAME}/http_port string ${PRIMARY_PORT}
${DEB_PKG_NAME} ${DEB_PKG_NAME}/db_strategy select local
EOF_PRE_CFG
fi

if [ -n "$SEED_OUT" ]; then
  mkdir -p "$(dirname "$SEED_OUT")"
  cat << EOF_SEED > "$SEED_OUT"
# Universal headless seed configuration for ${APP_TITLE} (.deb, .rpm, .apk)
# Copy to ${LINUX_CONF_DIR}/seed.env (chmod 0600) prior to non-interactive installation.
AGREE_ALL_LICENSES=1
PORT_CONFLICT_POLICY=warn
USER_DB_STRATEGY=local
PORT_1=${PRIMARY_PORT}
DB_ENGINE=${DB_ENGINE}
DB_NAME=${DB_SCHEMA}
LAUNCH_PORTAL=0
EOF_SEED
fi

# 2. Synthesize custom application service units (`services[]` in packaging.json, or default stack service)
SVC_COUNT=$(jq '(.services // []) | length' "$PKG_JSON")
AFTER_UNITS='network.target'
for _c in $(printf '%s' "$CHAINED_CSV" | tr ',' ' '); do
  case "$_c" in
    postgres|mysql|redis|mongodb|meilisearch)
      AFTER_UNITS="${AFTER_UNITS} libscript-${_c}.service"
      ;;
  esac
done

if [ "$SVC_COUNT" -gt 0 ]; then
  _si=0
  while [ "$_si" -lt "$SVC_COUNT" ]; do
    _sid=$(jq -r ".services[$_si].id" "$PKG_JSON" | tr '[:upper:]_' '[:lower:]-')
    _sport=$(jq -r ".services[$_si].port_binding // \"${PRIMARY_PORT}\"" "$PKG_JSON")
    _wsgi=$(jq -r ".services[$_si].wsgi_entrypoint // empty" "$PKG_JSON")
    _unit_name="${APP_ID}-${_sid}"
    [ "$_sid" = "$APP_ID" ] && _unit_name="$APP_ID"
    _exec_cmd="${LINUX_APP_DIR}/bin/${APP_ID}-cli start ${_sid}"
    if [ -n "$_wsgi" ]; then
      _exec_cmd="${LINUX_APP_DIR}/venv/bin/gunicorn --bind 0.0.0.0:${_sport} ${_wsgi}"
    fi
    cat << EOF_SUNIT > "${STAGE_DIR}/init_units/systemd/${_unit_name}.service"
[Unit]
Description=${APP_TITLE} - ${_sid} Service
After=${AFTER_UNITS}

[Service]
Type=simple
EnvironmentFile=-${LINUX_CONF_DIR}/seed.env
WorkingDirectory=${LINUX_APP_DIR}
ExecStart=${_exec_cmd}
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF_SUNIT

    cat << EOF_SORC > "${STAGE_DIR}/init_units/openrc/${_unit_name}"
#!/sbin/openrc-run
# ## Overview
# Alpine OpenRC service unit for ${APP_TITLE} (${_sid}).
# ## Usage
# rc-service ${_unit_name} <start|stop|status>
name="${APP_TITLE} (${_sid})"
command="${LINUX_APP_DIR}/bin/${APP_ID}-cli"
command_args="start ${_sid}"
command_background="yes"
pidfile="/run/${_unit_name}.pid"

depend() {
  need net
}
EOF_SORC
    chmod 0755 "${STAGE_DIR}/init_units/openrc/${_unit_name}"
    _si=$((_si + 1))
  done
elif [ "$APP_ID" = 'openedx' ]; then
  for _ox in lms cms workers; do
    cat << EOF_OX > "${STAGE_DIR}/init_units/systemd/openedx-${_ox}.service"
[Unit]
Description=Open edX ${_ox} Service
After=${AFTER_UNITS}

[Service]
Type=simple
EnvironmentFile=-${LINUX_CONF_DIR}/seed.env
ExecStart=${LINUX_APP_DIR}/bin/openedx-cli start ${_ox}
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF_OX
    cat << EOF_OXRC > "${STAGE_DIR}/init_units/openrc/openedx-${_ox}"
#!/sbin/openrc-run
# ## Overview
# Alpine OpenRC service unit for Open edX (${_ox}).
# ## Usage
# rc-service openedx-${_ox} <start|stop|status>
name="Open edX (${_ox})"
command="${LINUX_APP_DIR}/bin/openedx-cli"
command_args="start ${_ox}"
command_background="yes"
pidfile="/run/openedx-${_ox}.pid"

depend() {
  need net
}
EOF_OXRC
    chmod 0755 "${STAGE_DIR}/init_units/openrc/openedx-${_ox}"
  done
fi

# 3. Synthesize EULA-guarded, port-checked, secret-scrubbing lifecycle hooks
_prop_offline='0'
[ "$VARIANT" = 'offline' ] && _prop_offline='1'
ENGINE_DEST="${LINUX_APP_DIR}/libscript"

cat << EOF_H_PRE > "${STAGE_DIR}/hooks/preinst"
#!/bin/sh
# ## Overview
# Pre-installation validation hook for ${APP_TITLE} (${APP_ID}).
# Enforces unattended AGREE_ALL_LICENSES=1 EULA acceptance guard, TCP port conflict policy,
# and online/offline preflight checks across Debian (.deb), Red Hat (.rpm), and Alpine (.apk).
# ## Usage
# Invoked automatically by dpkg, rpm, or apk prior to unpacking.
set -feu
PROP_OFFLINE='${_prop_offline}'
PROP_REMOTE='${ONLINE_REMOTE_REPO}'
REQUIRE_ALL_ACCEPTED='${REQ_LIC}'
AGREE_EULA="\${AGREE_ALL_LICENSES:-0}"
PORT_POLICY="\${PORT_CONFLICT_POLICY:-warn}"

# 1. Load pre-seeded configuration file safely without eval
for _seed in '${LINUX_CONF_DIR}/seed.env' '/tmp/libscript_${APP_ID}_seed.env'; do
  if [ -f "\$_seed" ]; then
    while IFS='=' read -r _k _v || [ -n "\$_k" ]; do
      case "\$_k" in ''|'#'*) continue ;; esac
      case "\$_k" in
        AGREE_ALL_LICENSES) AGREE_EULA="\$_v" ;;
        PORT_CONFLICT_POLICY) PORT_POLICY="\$_v" ;;
        USER_DB_STRATEGY) export USER_DB_STRATEGY="\$_v" ;;
      esac
    done < "\$_seed"
  fi
done

# 2. Check Debian debconf preseed answer if confmodule or test preseed file is available
if [ "\$AGREE_EULA" != '1' ] && [ "\${LIBSCRIPT_TEST_DEBCONF_FILE:-}" != '' ]; then
  if grep -Eq '^${DEB_PKG_NAME}[[:space:]]+${DEB_PKG_NAME}/agree_eula[[:space:]]+boolean[[:space:]]+true' "\$LIBSCRIPT_TEST_DEBCONF_FILE" 2>/dev/null; then
    AGREE_EULA='1'
  fi
elif [ "\$AGREE_EULA" != '1' ] && command -v debconf-communicate >/dev/null 2>&1; then
  _dc_ans=\$(printf 'GET %s/agree_eula\n' '${DEB_PKG_NAME}' | debconf-communicate '${DEB_PKG_NAME}' 2>/dev/null || true)
  case "\$_dc_ans" in
    '0 true'*) AGREE_EULA='1' ;;
  esac
fi

# 3. Unattended headless EULA guard (matches Windows MSI CA_AbortNoLicense & macOS preinstall exit 64)
IS_HEADLESS=0
if [ "\${DEBIAN_FRONTEND:-}" = 'noninteractive' ] || [ "\${COMMAND_LINE_INSTALL:-0}" = '1' ]; then
  IS_HEADLESS=1
fi
if [ "\$REQUIRE_ALL_ACCEPTED" = '1' ] && [ "\$IS_HEADLESS" -eq 1 ] && [ "\$AGREE_EULA" != '1' ]; then
  printf '[ERROR] Unattended non-interactive install of ${APP_TITLE} requires AGREE_ALL_LICENSES=1 (via environment, ${LINUX_CONF_DIR}/seed.env, or debconf ${DEB_PKG_NAME}/agree_eula=true).\n' >&2
  exit 64
fi

# 4. TCP port conflict guard when PORT_CONFLICT_POLICY=fail
if [ "\$PORT_POLICY" = 'fail' ]; then
  if command -v ss >/dev/null 2>&1; then
    if ss -tln 2>/dev/null | grep -Eq ':${PRIMARY_PORT}[[:space:]]'; then
      printf '[ERROR] TCP port ${PRIMARY_PORT} is already in use and PORT_CONFLICT_POLICY=fail.\n' >&2
      exit 65
    fi
  elif command -v lsof >/dev/null 2>&1; then
    if lsof -nP -iTCP:'${PRIMARY_PORT}' -sTCP:LISTEN >/dev/null 2>&1; then
      printf '[ERROR] TCP port ${PRIMARY_PORT} is already in use and PORT_CONFLICT_POLICY=fail.\n' >&2
      exit 65
    fi
  fi
fi

# 5. Online reachability advisory (skipped in offline air-gapped mode)
if [ "\$PROP_OFFLINE" = '0' ] && [ "\$PROP_REMOTE" = '0' ] && [ "\${LIBSCRIPT_SKIP_NET_CHECK:-0}" != '1' ]; then
  if [ -f '${ENGINE_DEST}/engine/common/pkg_mgr.sh' ]; then
    SCRIPT_NAME='${ENGINE_DEST}/engine/common/pkg_mgr.sh'
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "\$SCRIPT_NAME"
    libscript_fetch_stdout 'https://github.com' >/dev/null 2>&1 || printf '[WARN] Outbound HTTPS probe failed; use --offline package if air-gapped.\n' >&2
  fi
fi

mkdir -p '${LINUX_DATA_DIR}' '${LINUX_LOGS_DIR}' '${LINUX_BACKUPS_DIR}' '${LINUX_CONF_DIR}' 2>/dev/null || true
exit 0
EOF_H_PRE

cat << EOF_H_POST > "${STAGE_DIR}/hooks/postinst"
#!/bin/sh
# ## Overview
# Post-installation orchestration hook for ${APP_TITLE} (${APP_ID}).
# Enforces air-gapped offline variables, runs pkg_chainer & sql_provisioner, enables init services,
# and scrubs sensitive credentials from 0600 install.log.
# ## Usage
# Invoked automatically by dpkg, rpm, or apk after payload extraction.
set -feu
PROP_OFFLINE='${_prop_offline}'
LOG_DIR='${LINUX_LOGS_DIR}'
mkdir -p "\$LOG_DIR" 2>/dev/null || LOG_DIR="/tmp/libscript_${APP_ID}_logs"
mkdir -p "\$LOG_DIR" 2>/dev/null || true
INSTALL_LOG="\${LOG_DIR}/install.log"
: > "\$INSTALL_LOG"
chmod 0600 "\$INSTALL_LOG" 2>/dev/null || true

USER_DB_STRATEGY="\${USER_DB_STRATEGY:-local}"
DB_URL=''
PORT_1='${PRIMARY_PORT}'
LAUNCH_PORTAL='0'

for _seed in '${LINUX_CONF_DIR}/seed.env' '/tmp/libscript_${APP_ID}_seed.env'; do
  if [ -f "\$_seed" ]; then
    while IFS='=' read -r _k _v || [ -n "\$_k" ]; do
      case "\$_k" in ''|'#'*) continue ;; esac
      case "\$_k" in
        *PASSWORD*|*SECRET*|*TOKEN*|*KEY*)
          printf '[SEED] %s=********\n' "\$_k" >> "\$INSTALL_LOG"
          ;;
        *)
          printf '[SEED] %s=%s\n' "\$_k" "\$_v" >> "\$INSTALL_LOG"
          ;;
      esac
      case "\$_k" in
        USER_DB_STRATEGY) USER_DB_STRATEGY="\$_v" ;;
        DB_URL) DB_URL="\$_v" ;;
        PORT_1) PORT_1="\$_v" ;;
        LAUNCH_PORTAL) LAUNCH_PORTAL="\$_v" ;;
      esac
    done < "\$_seed"
  fi
done
export USER_DB_STRATEGY

if [ "\$PROP_OFFLINE" = '1' ]; then
  PROP_OFFLINE=1
  LIBSCRIPT_OFFLINE=1
  LIBSCRIPT_FORCE_OFFLINE=1
  PIP_NO_INDEX=1
  PIP_FIND_LINKS='${ENGINE_DEST}/cache/wheels'
  npm_config_offline='true'
  export PROP_OFFLINE LIBSCRIPT_OFFLINE LIBSCRIPT_FORCE_OFFLINE PIP_NO_INDEX PIP_FIND_LINKS npm_config_offline
  printf '[OFFLINE] Air-gapped enforcement enabled (PROP_OFFLINE=1, LIBSCRIPT_FORCE_OFFLINE=1, PIP_NO_INDEX=1).\n' >> "\$INSTALL_LOG"
fi

CHAINED_PKGS='${CHAINED_CSV}'
if [ -n "\$CHAINED_PKGS" ] && [ -x '${ENGINE_DEST}/synthesis/linux/pkg_chainer.sh' ] && [ "\${LIBSCRIPT_SKIP_CHAINER_REENTRY:-0}" != '1' ]; then
  if [ "\$(id -u 2>/dev/null || printf '1')" = '0' ]; then
    '${ENGINE_DEST}/synthesis/linux/pkg_chainer.sh' --action install --app-id '${APP_ID}' --packages "\$CHAINED_PKGS" >> "\$INSTALL_LOG" 2>&1 || true
  fi
fi

if [ -x '${ENGINE_DEST}/synthesis/linux/sql_provisioner.sh' ]; then
  LIBSCRIPT_SKIP_DAEMON_EXEC=1 '${ENGINE_DEST}/synthesis/linux/sql_provisioner.sh' \
    --action provision \
    --app-id '${APP_ID}' \
    --engine '${DB_ENGINE}' \
    --db-name '${DB_SCHEMA}' \
    --strategy "\$USER_DB_STRATEGY" \
    --db-url "\$DB_URL" \
    --vhost-domain '${VHOST_DOM}' \
    --upstream-port "\$PORT_1" \
    --venv-dir '${LINUX_APP_DIR}/venv' >> "\$INSTALL_LOG" 2>&1 || true
fi

if [ -x '${LINUX_APP_DIR}/bin/${APP_ID}-cli' ]; then
  mkdir -p /usr/local/bin 2>/dev/null || true
  ln -sf '${LINUX_APP_DIR}/bin/${APP_ID}-cli' '/usr/local/bin/${APP_ID}-cli' 2>/dev/null || true
fi

if [ "\$LAUNCH_PORTAL" = '1' ] && [ -x '${ENGINE_DEST}/synthesis/linux/launch_browser_linux.sh' ]; then
  '${ENGINE_DEST}/synthesis/linux/launch_browser_linux.sh' --app-title '${APP_TITLE}' --url "http://localhost:\${PORT_1}/" >> "\$INSTALL_LOG" 2>&1 || true
fi

# Scrub any stray credentials from 0600 install.log
sed -e 's/PASSWORD=[^[:space:]]*/PASSWORD=********/g' -e 's/SECRET=[^[:space:]]*/SECRET=********/g' -e 's/TOKEN=[^[:space:]]*/TOKEN=********/g' -e 's/API_KEY=[^[:space:]]*/API_KEY=********/g' "\$INSTALL_LOG" > "\${INSTALL_LOG}.clean" && mv "\${INSTALL_LOG}.clean" "\$INSTALL_LOG"
chmod 0600 "\$INSTALL_LOG" 2>/dev/null || true
exit 0
EOF_H_POST

cat << EOF_H_PRERM > "${STAGE_DIR}/hooks/prerm"
#!/bin/sh
# ## Overview
# Reference-count-aware pre-removal hook for ${APP_TITLE} (${APP_ID}).
# Decrements shared component receipts via pkg_chainer.sh without purging peer tenant databases.
# ## Usage
# Invoked automatically by dpkg, rpm, or apk prior to removal.
set -feu
ACTION_ARG="\${1:-remove}"
if [ "\$ACTION_ARG" = '1' ] || [ "\$ACTION_ARG" = 'upgrade' ]; then
  exit 0
fi

if [ -x '${ENGINE_DEST}/synthesis/linux/sql_provisioner.sh' ]; then
  LIBSCRIPT_SKIP_DAEMON_EXEC=1 '${ENGINE_DEST}/synthesis/linux/sql_provisioner.sh' \
    --action deprovision --app-id '${APP_ID}' --engine '${DB_ENGINE}' --db-name '${DB_SCHEMA}' >/dev/null 2>&1 || true
fi

if [ -x '${ENGINE_DEST}/synthesis/linux/pkg_chainer.sh' ] && [ "\${LIBSCRIPT_SKIP_CHAINER_REENTRY:-0}" != '1' ]; then
  '${ENGINE_DEST}/synthesis/linux/pkg_chainer.sh' --action uninstall --app-id '${APP_ID}' >/dev/null 2>&1 || true
fi

rm -f '/usr/local/bin/${APP_ID}-cli' 2>/dev/null || true
exit 0
EOF_H_PRERM

cat << EOF_H_POSTRM > "${STAGE_DIR}/hooks/postrm"
#!/bin/sh
# ## Overview
# Post-removal hook for ${APP_TITLE} (${APP_ID}) preserving ${LINUX_DATA_DIR} by default and
# purging persistent state strictly on \`dpkg --purge\` or \`--purge-data\`.
# ## Usage
# Invoked automatically by dpkg, rpm, or apk after removal.
set -feu
ACTION_ARG="\${1:-remove}"
UPPER_PURGE="\${PURGE_ALL_DATA:-}"
if [ "\$ACTION_ARG" = 'purge' ] || [ "\$UPPER_PURGE" = '--purge-data' ]; then
  rm -rf '${LINUX_DATA_DIR}' '${LINUX_BACKUPS_DIR}' '${LINUX_CONF_DIR}' 2>/dev/null || true
fi
exit 0
EOF_H_POSTRM

chmod 0755 "${STAGE_DIR}/hooks/preinst" "${STAGE_DIR}/hooks/postinst" "${STAGE_DIR}/hooks/prerm" "${STAGE_DIR}/hooks/postrm"
