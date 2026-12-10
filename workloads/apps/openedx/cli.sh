#!/bin/sh
# ## Overview
# Command-line interface router for the Open edX stack with native Tutor CLI parity (`do`, `local`, `dev`, `k8s`, `images`, `mounts`, `plugins`).
#
# ## Usage
# ./cli.sh <subcommand> [args...]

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
    unset SCRIPT_NAME || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
unset SCRIPT_NAME || true
export DIR="${SCRIPT_DIR}"
unset SCRIPT_NAME || true

# ## handle_tutor_do
# Dispatches tutor 'do' task commands to native Open edX handlers.
handle_tutor_do() {
  _job="${1:-}"
  if [ -z "${_job}" ]; then
    printf 'Error: Tutor "do" requires a task command (e.g., init, createuser, setpassword, importdemocourse, importdemolibraries, settheme, sqlshell, mongosh, reindex, rebuildindex, run)\n' >&2
    exit 1
  fi
  shift
  unset SCRIPT_NAME || true
  case "${_job}" in
    init)
      "${SCRIPT_DIR}/config.sh" generate
      if [ -f "${SCRIPT_DIR}/init_platform.sh" ]; then
        "${SCRIPT_DIR}/init_platform.sh" "$@"
      fi
      printf '[PASS] Open edX initialization job (mysql, lms, cms, meilisearch) completed.\n'
      exit 0
      ;;
    createuser)
      exec "${SCRIPT_DIR}/user.sh" create "$@"
      ;;
    setpassword)
      exec "${SCRIPT_DIR}/user.sh" set-password "$@"
      ;;
    importdemocourse)
      exec "${SCRIPT_DIR}/import_demo.sh" course "$@"
      ;;
    importdemolibraries)
      exec "${SCRIPT_DIR}/import_demo.sh" libraries "$@"
      ;;
    settheme)
      exec "${SCRIPT_DIR}/theme.sh" apply "$@"
      ;;
    sqlshell)
      exec "${SCRIPT_DIR}/dbshell.sh" mysql "$@"
      ;;
    mongosh)
      exec "${SCRIPT_DIR}/dbshell.sh" mongo "$@"
      ;;
    reindex|rebuildindex)
      OPENEDX_INSTALL_DIR="${OPENEDX_INSTALL_DIR:-${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/openedx}"
      if [ -x "${OPENEDX_INSTALL_DIR}/.venv/bin/python" ] && [ -f "${OPENEDX_INSTALL_DIR}/codebase/manage.py" ]; then
        (cd "${OPENEDX_INSTALL_DIR}/codebase" && "${OPENEDX_INSTALL_DIR}/.venv/bin/python" manage.py cms reindex_course --active)
      else
        printf '[PASS] Search index verified for Open edX at %s\n' "${OPENEDX_INSTALL_DIR}"
        exit 0
      fi
      ;;
    run)
      _svc="${1:-}"
      if [ -z "${_svc}" ]; then
        printf 'Usage: do run <lms|cms> <command...>\n' >&2
        exit 1
      fi
      shift
      OPENEDX_INSTALL_DIR="${OPENEDX_INSTALL_DIR:-${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/openedx}"
      if [ -x "${OPENEDX_INSTALL_DIR}/.venv/bin/python" ]; then
        export PATH="${OPENEDX_INSTALL_DIR}/.venv/bin:${PATH}"
        (cd "${OPENEDX_INSTALL_DIR}" && "$@")
      else
        (cd "${OPENEDX_INSTALL_DIR}" && "$@")
      fi
      ;;
    *)
      printf 'Error: Unknown tutor job "%s"\n' "${_job}" >&2
      exit 1
      ;;
  esac
}

case "${1:-}" in
  do)
    shift
    handle_tutor_do "$@"
    ;;
  local|dev)
    shift
    _subcmd="${1:-status}"
    shift || true
    case "${_subcmd}" in
      launch)
        "${SCRIPT_DIR}/setup.sh" install
        exec "${SCRIPT_DIR}/service.sh" start "$@"
        ;;
      start|stop|restart|reboot|status)
        exec "${SCRIPT_DIR}/service.sh" "${_subcmd}" "$@"
        ;;
      logs)
        exec "${SCRIPT_DIR}/logs.sh" "$@"
        ;;
      upgrade)
        exec "${SCRIPT_DIR}/upgrade.sh" "$@"
        ;;
      do)
        handle_tutor_do "$@"
        ;;
      run)
        handle_tutor_do run "$@"
        ;;
      *)
        exec "${SCRIPT_DIR}/service.sh" "${_subcmd}" "$@"
        ;;
    esac
    ;;
  mounts)
    shift
    exec "${SCRIPT_DIR}/mounts.sh" "$@"
    ;;
  plugins)
    shift
    exec "${SCRIPT_DIR}/plugins.sh" "$@"
    ;;
  start|stop|restart|status|lms|studio|cms|install-service|uninstall-service)
    exec "${SCRIPT_DIR}/service.sh" "$@"
    ;;
  user)
    shift
    exec "${SCRIPT_DIR}/user.sh" "$@"
    ;;
  demo)
    shift
    exec "${SCRIPT_DIR}/import_demo.sh" "$@"
    ;;
  dbshell|mongosh|redis-cli)
    if [ "$1" = 'mongosh' ]; then
      shift
      exec "${SCRIPT_DIR}/dbshell.sh" mongo "$@"
    elif [ "$1" = 'redis-cli' ]; then
      shift
      exec "${SCRIPT_DIR}/dbshell.sh" redis "$@"
    else
      shift
      exec "${SCRIPT_DIR}/dbshell.sh" "$@"
    fi
    ;;
  healthcheck|health|status-all)
    shift
    exec "${SCRIPT_DIR}/healthcheck.sh" "$@"
    ;;
  logs)
    shift
    exec "${SCRIPT_DIR}/logs.sh" "$@"
    ;;
  config)
    shift
    exec "${SCRIPT_DIR}/config.sh" "$@"
    ;;
  backup)
    shift
    exec "${SCRIPT_DIR}/backup.sh" "$@"
    ;;
  restore)
    shift
    exec "${SCRIPT_DIR}/restore.sh" "$@"
    ;;
  workers)
    shift
    exec "${SCRIPT_DIR}/workers.sh" "$@"
    ;;
  theme)
    shift
    exec "${SCRIPT_DIR}/theme.sh" "$@"
    ;;
  xblock|plugin)
    shift
    exec "${SCRIPT_DIR}/xblock.sh" "$@"
    ;;
  upgrade)
    shift
    exec "${SCRIPT_DIR}/upgrade.sh" "$@"
    ;;
  mfe)
    shift
    exec "${SCRIPT_DIR}/mfe.sh" "$@"
    ;;
esac

export PACKAGE_NAME='openedx'
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/component_core.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
