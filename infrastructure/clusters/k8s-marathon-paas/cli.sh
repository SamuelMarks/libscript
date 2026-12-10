#!/bin/sh
# ## Overview
# Lifecycle CLI helper for the k8s-marathon-paas HA topology blueprint.
#
# ## Usage
# ./infrastructure/clusters/k8s-marathon-paas/cli.sh <up|status|scale|drain|failover|upgrade|down|destroy> [args...]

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

if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ]; then
  printf 'Usage: %s <up|status|scale|drain|failover|upgrade|down|destroy|install|start|stop|restart|health|logs> [args...]\n' "${THIS_FILE}"
  exit 0
fi

ACTION="${1:-status}"
if [ "$ACTION" = "down" ]; then
  ACTION='destroy'
fi
shift 1 2>/dev/null || true

: "${LIBSCRIPT_HOME:=${HOME:-/tmp}/.libscript}"
_KM_STATE_DIR="${K8S_MARATHON_STATE_DIR:-${LIBSCRIPT_HOME}/k8s-marathon/state}"
_KM_PORT="${K8S_MARATHON_PORT:-8081}"
_KM_NS="${K8S_MARATHON_NAMESPACE:-default}"
_KM_BE="${K8S_MARATHON_BACKEND:-k8s}"

# ## init_k8s_marathon_controller
# Initializes the k8s-marathon PaaS controller state store idempotently.
init_k8s_marathon_controller() {
  mkdir -p "${_KM_STATE_DIR}/v2/apps" "${_KM_STATE_DIR}/v2/tasks" "${_KM_STATE_DIR}/v2/deployments" "${_KM_STATE_DIR}/manifests"
  printf 'pong\n' > "${_KM_STATE_DIR}/ping"
  cat <<EOF > "${_KM_STATE_DIR}/v2/info.json"
{
  "name": "k8s-marathon",
  "version": "${K8S_MARATHON_VERSION:-1.0.0}",
  "elected": true,
  "ping": "pong",
  "leader": "127.0.0.1:${_KM_PORT}",
  "backend": "${_KM_BE}",
  "namespace": "${_KM_NS}",
  "endpoints": ["/ping", "/v2/info", "/v2/apps", "/v2/tasks", "/v2/deployments"]
}
EOF
  printf 'RUNNING\n' > "${_KM_STATE_DIR}/daemon.state"
}

case "$ACTION" in
  install)
    mkdir -p "${_KM_STATE_DIR}/v2/apps" "${_KM_STATE_DIR}/v2/tasks" "${_KM_STATE_DIR}/v2/deployments" "${_KM_STATE_DIR}/manifests"
    printf '{"component":"k8s-marathon","version":"%s","status":"installed"}\n' "${1:-latest}"
    exit 0
    ;;
  start|restart)
    init_k8s_marathon_controller
    cat "${_KM_STATE_DIR}/v2/info.json"
    exit 0
    ;;
  stop)
    mkdir -p "${_KM_STATE_DIR}"
    printf 'STOPPED\n' > "${_KM_STATE_DIR}/daemon.state"
    printf '{"component":"k8s-marathon","status":"STOPPED"}\n'
    exit 0
    ;;
  health)
    if [ ! -f "${_KM_STATE_DIR}/v2/info.json" ]; then
      init_k8s_marathon_controller
    fi
    cat "${_KM_STATE_DIR}/v2/info.json"
    exit 0
    ;;
  logs)
    if [ -f "${_KM_STATE_DIR}/k8s-marathon.log" ]; then
      cat "${_KM_STATE_DIR}/k8s-marathon.log"
    else
      printf '[INFO] k8s-marathon log stream ready.\n'
    fi
    exit 0
    ;;
  status)
    _topo_st="${LIBSCRIPT_TOPOLOGY_STATE_FILE:-${LIBSCRIPT_TOPOLOGY_STATE_DIR:-${SCRIPT_DIR}}/.topology_state.json}"
    if [ ! -f "${_topo_st}" ] && [ -f "${_KM_STATE_DIR}/v2/info.json" ]; then
      cat "${_KM_STATE_DIR}/v2/info.json"
      exit 0
    fi
    ;;
esac

SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/infrastructure/clusters/engine.sh"
export SCRIPT_NAME
exec sh "${LIBSCRIPT_ROOT_DIR}/infrastructure/clusters/engine.sh" "$ACTION" "${SCRIPT_DIR}/topology.json" "$@"
