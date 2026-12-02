#!/bin/sh
# ## Overview
# Logical database schema/user and reverse-proxy virtual host provisioner for macOS .pkg / .dmg
# deployments, honoring USER_DB_STRATEGY=local|remote and delegating to T0/T1 hooks.
#
# ## Usage
# ./synthesis/macos/sql_provisioner.sh --action <provision|deprovision> --app-id <id> [--engine <db>] [--strategy <local|remote>] [--db-name <name>] [--vhost-domain <dom>]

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

ACTION='provision'
APP_ID=''
DB_ENGINE='mysql'
DB_STRATEGY="${USER_DB_STRATEGY:-local}"
DB_HOST='127.0.0.1'
DB_PORT='3306'
DB_NAME=''
DB_USER=''
DB_URL=''
VHOST_DOMAIN=''
UPSTREAM_PORT=''
PROXY_ENGINE='nginx'
CONF_FILE=''
DRY_RUN=0

# ## show_help
# Displays CLI options for logical SQL and vhost provisioning on macOS.
show_help() {
  printf 'Usage: %s --action <provision|deprovision> --app-id <id> [OPTIONS]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    provision|deprovision) ACTION="$1"; shift ;;
    --action) ACTION="$2"; shift 2 ;;
    --action=*) ACTION="${1#*=}"; shift ;;
    --app-id) APP_ID="$2"; shift 2 ;;
    --app-id=*) APP_ID="${1#*=}"; shift ;;
    --engine|--db-type) DB_ENGINE="$2"; shift 2 ;;
    --engine=*|--db-type=*) DB_ENGINE="${1#*=}"; shift ;;
    --dry-run) DRY_RUN=1; export LIBSCRIPT_SKIP_DAEMON_EXEC=1; shift ;;
    --strategy) DB_STRATEGY="$2"; shift 2 ;;
    --strategy=*) DB_STRATEGY="${1#*=}"; shift ;;
    --host) DB_HOST="$2"; shift 2 ;;
    --host=*) DB_HOST="${1#*=}"; shift ;;
    --port) DB_PORT="$2"; shift 2 ;;
    --port=*) DB_PORT="${1#*=}"; shift ;;
    --db-name) DB_NAME="$2"; shift 2 ;;
    --db-name=*) DB_NAME="${1#*=}"; shift ;;
    --db-user) DB_USER="$2"; shift 2 ;;
    --db-user=*) DB_USER="${1#*=}"; shift ;;
    --db-url) DB_URL="$2"; shift 2 ;;
    --db-url=*) DB_URL="${1#*=}"; shift ;;
    --vhost-domain) VHOST_DOMAIN="$2"; shift 2 ;;
    --vhost-domain=*) VHOST_DOMAIN="${1#*=}"; shift ;;
    --upstream-port) UPSTREAM_PORT="$2"; shift 2 ;;
    --upstream-port=*) UPSTREAM_PORT="${1#*=}"; shift ;;
    --proxy-engine) PROXY_ENGINE="$2"; shift 2 ;;
    --proxy-engine=*) PROXY_ENGINE="${1#*=}"; shift ;;
    --conf-file) CONF_FILE="$2"; shift 2 ;;
    --conf-file=*) CONF_FILE="${1#*=}"; shift ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

if [ -z "$APP_ID" ]; then
  printf '[ERROR] --app-id is required.\n' >&2
  exit 1
fi
[ -z "$DB_NAME" ] && DB_NAME="$APP_ID"
[ -z "$DB_USER" ] && DB_USER="$APP_ID"

case "$ACTION" in
  provision)
    printf '[INFO] Provisioning logical tenant for %s (engine=%s, strategy=%s)\n' "$APP_ID" "$DB_ENGINE" "$DB_STRATEGY"
    if [ "$DB_STRATEGY" = 'remote' ] && [ "$DB_HOST" = '127.0.0.1' ] && [ -n "$DB_URL" ]; then
      printf '[INFO] Remote DBaaS strategy active via connection URI for %s (local daemon installation skipped).\n' "$APP_ID"
    fi

    # 1. Invoke component tenant hook if present
    _comp_hook="${LIBSCRIPT_ROOT_DIR}/_lib/databases/${DB_ENGINE}/hooks/provision_tenant.sh"
    if [ -x "$_comp_hook" ] && [ "${LIBSCRIPT_SKIP_DAEMON_EXEC:-0}" != '1' ]; then
      "$_comp_hook" --tenant "$APP_ID" --db-name "$DB_NAME" --db-user "$DB_USER" --host "$DB_HOST" --port "$DB_PORT" 2>/dev/null || true
    fi

    # 2. Delegate to engine logical database provisioner
    _log_db="${LIBSCRIPT_ROOT_DIR}/engine/hooks/databases/provision_logical_db.sh"
    if [ -x "$_log_db" ] && [ "$DRY_RUN" -eq 0 ]; then
      if [ -n "$DB_URL" ]; then
        "$_log_db" --host "$DB_HOST" --port "$DB_PORT" --db-name "$DB_NAME" --db-url "$DB_URL"
      else
        "$_log_db" --host "$DB_HOST" --port "$DB_PORT" --db-name "$DB_NAME"
      fi
    fi

    # 3. Provision logical virtual host if requested
    if [ -n "$VHOST_DOMAIN" ]; then
      if [ -n "$CONF_FILE" ] && { [ "$PROXY_ENGINE" = 'nginx' ] || [ "$PROXY_ENGINE" = 'apache2' ]; } && [ "${LIBSCRIPT_SKIP_DAEMON_EXEC:-0}" != '1' ]; then
        "${LIBSCRIPT_ROOT_DIR}/engine/hooks/web-servers/provision_vhost_abstract.sh" \
          --app-id "$APP_ID" \
          --server-name "$VHOST_DOMAIN" \
          --proxy-engine "$PROXY_ENGINE" \
          --target "127.0.0.1:${UPSTREAM_PORT:-8000}" \
          --conf-file "$CONF_FILE" || true
      else
        "${LIBSCRIPT_ROOT_DIR}/engine/hooks/web-servers/provision_logical_vhost.sh" \
          --server-name "$VHOST_DOMAIN" \
          --upstream-port "${UPSTREAM_PORT:-8000}"
      fi
    fi
    printf '[PASS] Logical SQL & vhost provisioning completed for %s.\n' "$APP_ID"
    ;;
  deprovision)
    printf '[INFO] Deprovisioning logical tenant metadata for %s (preserving user database unless explicit drop)...\n' "$APP_ID"
    _deprov_hook="${LIBSCRIPT_ROOT_DIR}/_lib/databases/${DB_ENGINE}/hooks/deprovision_tenant.sh"
    if [ -x "$_deprov_hook" ] && [ "${LIBSCRIPT_SKIP_DAEMON_EXEC:-0}" != '1' ]; then
      "$_deprov_hook" --tenant "$APP_ID" --db-name "$DB_NAME" 2>/dev/null || true
    fi
    printf '[PASS] Logical tenant deprovisioning completed for %s.\n' "$APP_ID"
    ;;
  *)
    printf '[ERROR] Unsupported --action "%s" (expected provision or deprovision)\n' "$ACTION" >&2
    exit 1
    ;;
esac
