#!/bin/sh
# ## Overview
# Main entry point for the libscript framework.
# ## Usage
# Execute this script to access global libscript functionality.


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
LIBSCRIPT_ENTRY_FILE="${THIS_FILE}"
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
LIBSCRIPT_CLI_DIR="${SCRIPT_DIR}"
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR

# Source logging
for LIB in "engine/common/log.sh" ${_LIBSCRIPT_DUMMY_NO_RUN:-}; do
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
  export SCRIPT_NAME
  # shellcheck disable=SC1090
  . "${SCRIPT_NAME}"
done
unset SCRIPT_NAME || true

# ## show_help
# Displays command-line usage instructions and available options.
show_help() {
  printf '%s\n' 'LibScript Global CLI'
  printf '%s\n' '===================='
  printf '%s\n' ""
  printf '%s\n' "Usage: ${LIBSCRIPT_ENTRY_FILE##*/} [COMMAND] [ARGS...]"
  printf '%s\n' ""
  printf '%s\n' 'Commands:'
  printf '%s\n' '  list                        List all available components'
  printf '%s\n' '  search <query>              Search available components by name or description'
  printf '%s\n' '  process-downloads [file]    Process an aria2-formatted download list'
  printf '%s\n' '  env <component> <version>   Print environment variables for a component'
  printf '%s\n' '  depends <package_name...>   Resolve and install component or OS dependencies (target-aware)'
  printf '%s\n' '  install-deps [file]         Install all dependencies defined in a JSON file (default: libscript.json)'
  printf '%s\n' '  package-as <format> [args]  Package stack (msi, deb, rpm, apk, pkg, dmg, docker [--monolithic|--compose], docker_compose)'
  printf '%s\n' '  scaffold [options]          Generate a new component-package-manager interactively or from JSON'
  printf '%s\n' '  install <package_name> <version> Install a specific version of a component'
  printf '%s\n' '  use <package_name> <version> Set the default version of a component'
  printf '%s\n' '  download <package_name> <version> Download artifacts for a component to the local cache without installing'
  printf '%s\n' '  start [package_name...]     Start services (or all deps in json)'
  printf '%s\n' '  stop [package_name...]      Stop services'
  printf '%s\n' '  status [package_name...]    Show service status'
  printf '%s\n' '  health [package_name...]    Check service health'
  printf '%s\n' '  restart [package_name...]   Restart services'
  printf '%s\n' '  logs [-f] [package_name...]  Show service logs (real-time stream)'
  printf '%s\n' '  up [package_name...]        Alias for start'
  printf '%s\n' '  down [package_name...]      Alias for stop'
  printf '%s\n' '  provision <provider> ...    Provision a cloud environment'
  printf '%s\n' '  deprovision <provider> ...  Deprovision a cloud environment'
  printf '%s\n' '  deploy [repo_or_path] ...   Git-driven application and cloud deployment workflow'
  printf '%s\n' '  deploy-remote <user@host>   Idempotently deploy multiple apps to a remote host'
  printf '%s\n' '  benchmark-ml [options...]   Run TFRC zero-cost or local multi-backend ML benchmarks'
  printf '%s\n' '  <component> [OPTIONS...]    Invoke the CLI for a specific component'
  printf '%s\n' ""
  printf '%s\n' 'Options:'
  printf '%s\n' '  --help, -h, /?, -?          Show this extensive help text'
  printf '%s\n' '  --offline, -o               Enable offline execution mode (prohibits remote network requests)'
  printf '%s\n' '  --force-offline             Strictly abort execution if network calls are attempted'
  printf '%s\n' '  --online                    Explicitly enable online execution mode'
  printf '%s\n' '  --cache-dir=<dir>           Set local artifact cache directory (LIBSCRIPT_CACHE_DIR)'
  printf '%s\n' '  --download-dir=<dir>        Set temporary download staging directory (DOWNLOAD_DIR)'
  printf '%s\n' '  --prefix=<dir>              Set local installation prefix'
  printf '%s\n' '  --log-format=<text|json>    Set log output format'
  printf '%s\n' '  --log-level=<0-4>           Set minimum log level (0=DEBUG, 1=INFO, etc)'
  printf '%s\n' '  --log-file=<path>           Set a file to mirror all logs to'
  printf '%s\n' '  --service-name=<name>       Set a custom service/daemon name'
  printf '%s\n' '  --secrets=<dir|url>         Save generated secrets to a directory or OpenBao/Vault URL'
  printf '%s\n' "  --listen=<str>                Global listen (port, addr:port, unix:socket)
  --listen-port=<port>        Global port to listen on"
  printf '%s\n' '  --listen-address=<addr>     Global address to listen on'
  printf '%s\n' '  --listen-socket=<socket>    Global unix socket to listen on'
  printf '%s\n' '  --variant=<mode>            Global variant policy (libscript, distro, distro-backing, distro-runtimes, vendor-repo, from-source)'
  printf '%s\n' '  --prefer-distro             Shorthand for --variant=distro (alias: --choose-official)'
  printf '%s\n' '  --prefer-libscript          Shorthand for --variant=libscript'
  printf '%s\n' '  --distro-components=<csv>   Comma-separated components forced to use distro variant'
  printf '%s\n' '  --libscript-components=<csv> Comma-separated components forced to use libscript variant'
  printf '%s\n' '  --version-policy=<pol>      Distro version satisfaction policy (exact, major, distro-default)'
  printf '%s\n' '  --strict-variant            Abort with exit 65 instead of falling back to libscript (alias: --no-variant-fallback)'
  printf '%s\n' ""
  printf '%s\n' 'Examples:'
  printf '%s\n' "  ${LIBSCRIPT_ENTRY_FILE##*/} list"
  printf '%s\n' "  ${LIBSCRIPT_ENTRY_FILE##*/} search ruby"
  printf '%s\n' "  ${LIBSCRIPT_ENTRY_FILE##*/} ruby --help"
  printf '%s\n' "  ${LIBSCRIPT_ENTRY_FILE##*/} postgres --help"
  printf '%s\n' ""
  printf '%s\n' "You can specify components by their short name (e.g., 'ruby' instead of '_lib/languages/ruby')."
  printf '%s\n' 'If there are multiple matches, it will ask you to be more specific.'
  printf '%s\n' ""
}

# ## find_components
# Discovers all component directories containing manifest.json under _lib/.
find_components() {
  find "$LIBSCRIPT_CLI_DIR" -name "cli.sh" ! -path "*/tmp/*" ! -path "*/.*" | while read -r cli_script; do
    dir=$(dirname "$cli_script")
    if [ -f "$dir/vars.schema.json" ] || [ -f "$dir/topology.json" ] || [ -f "$dir/payload.json" ]; then
      rel_dir="${dir#"$LIBSCRIPT_CLI_DIR"/}"
      if [ "$rel_dir" != "$dir" ]; then
        printf '%s\n' "$rel_dir"
      fi
    fi
  done
}

# ## get_desc
# Extracts the human-readable component description from manifest.json or README.md.
get_desc() {
  schema="$LIBSCRIPT_CLI_DIR/$1/vars.schema.json"
  if [ ! -f "$schema" ]; then
    schema="$LIBSCRIPT_CLI_DIR/$1/topology.json"
  fi
  if [ ! -f "$schema" ]; then
    schema="$LIBSCRIPT_CLI_DIR/$1/payload.json"
  fi
  if [ -f "$schema" ] && command -v jq >/dev/null 2>&1; then
    jq -r '
      def aliases: [ .properties[]? | select(.version_aliases) | .version_aliases[] ] | unique | join(", ");
      if .description then
        if (aliases | length > 0) then .description + " [version aliases: " + aliases + "]" else .description end
      else "" end
    ' "$schema" 2>/dev/null || true
  fi
}

# Pre-scan arguments for global offline, cache, and variant flags
for _scan_arg in "$@"; do
  case "$_scan_arg" in
    --offline|-o) export LIBSCRIPT_OFFLINE=1 ;;
    --force-offline) export LIBSCRIPT_FORCE_OFFLINE=1; export LIBSCRIPT_OFFLINE=1 ;;
    --online) export LIBSCRIPT_OFFLINE=0 ;;
    --prefer-distro|--choose-official) export LIBSCRIPT_CLI_VARIANT='distro'; export LIBSCRIPT_VARIANT='distro' ;;
    --prefer-libscript) export LIBSCRIPT_CLI_VARIANT='libscript'; export LIBSCRIPT_VARIANT='libscript' ;;
    --strict-variant|--no-variant-fallback) export LIBSCRIPT_STRICT_VARIANT=1; export LIBSCRIPT_CLI_VARIANT_FALLBACK='error'; export LIBSCRIPT_VARIANT_FALLBACK='error' ;;
    --distro-components=*) export LIBSCRIPT_DISTRO_COMPONENTS="${LIBSCRIPT_DISTRO_COMPONENTS:+${LIBSCRIPT_DISTRO_COMPONENTS},}${_scan_arg#*=}" ;;
    --libscript-components=*) export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:+${LIBSCRIPT_LIBSCRIPT_COMPONENTS},}${_scan_arg#*=}" ;;
    --version-policy=*) export LIBSCRIPT_CLI_VERSION_POLICY="${_scan_arg#*=}"; export LIBSCRIPT_VERSION_POLICY="${_scan_arg#*=}" ;;
    --variant=*)
      _sv_v="${_scan_arg#*=}"
      case "$_sv_v" in
        online|offline) ;;
        *) export LIBSCRIPT_CLI_VARIANT="$_sv_v"; export LIBSCRIPT_VARIANT="$_sv_v" ;;
      esac
      ;;
  esac
done

while [ $# -gt 0 ]; do
  case "$1" in
    --offline|-o)
      export LIBSCRIPT_OFFLINE=1
      shift
      ;;
    --force-offline)
      export LIBSCRIPT_FORCE_OFFLINE=1
      export LIBSCRIPT_OFFLINE=1
      shift
      ;;
    --online)
      export LIBSCRIPT_OFFLINE=0
      shift
      ;;
    --cache-dir=*)
      export LIBSCRIPT_CACHE_DIR="${1#*=}"
      shift
      ;;
    --cache-dir)
      shift
      export LIBSCRIPT_CACHE_DIR="${1:-}"
      shift
      ;;
    --download-dir=*)
      export DOWNLOAD_DIR="${1#*=}"
      export LIBSCRIPT_DOWNLOAD_DIR="${1#*=}"
      shift
      ;;
    --download-dir)
      shift
      export DOWNLOAD_DIR="${1:-}"
      export LIBSCRIPT_DOWNLOAD_DIR="${DOWNLOAD_DIR}"
      shift
      ;;
    --log-format=*)
      export LIBSCRIPT_LOG_FORMAT="${1#*=}"
      shift
      ;;
    --log-level=*)
      export LIBSCRIPT_LOG_LEVEL="${1#*=}"
      shift
      ;;
    --log-file=*)
      export LIBSCRIPT_LOG_FILE="${1#*=}"
      shift
      ;;
    --prefix=*)
      export PREFIX="${1#*=}"
      shift
      ;;
    --listen=*)
      LISTEN_STR="${1#*=}"
      if printf '%s\n' "$LISTEN_STR" | grep -q "^unix:"; then
        export LIBSCRIPT_LISTEN_SOCKET="${LISTEN_STR#unix:}"
      elif printf '%s\n' "$LISTEN_STR" | grep -q ":"; then
        export LIBSCRIPT_LISTEN_ADDRESS="${LISTEN_STR%%:*}"
        export LIBSCRIPT_LISTEN_PORT="${LISTEN_STR##*:}"
      else
        export LIBSCRIPT_LISTEN_PORT="$LISTEN_STR"
      fi
      shift
      ;;
    --listen-port=*)
      export LIBSCRIPT_LISTEN_PORT="${1#*=}"
      shift
      ;;
    --listen-address=*)
      export LIBSCRIPT_LISTEN_ADDRESS="${1#*=}"
      shift
      ;;
    --listen-socket=*)
      export LIBSCRIPT_LISTEN_SOCKET="${1#*=}"
      shift
      ;;
    --service-name=*)
      export LIBSCRIPT_SERVICE_NAME="${1#*=}"
      shift
      ;;
    --secrets=*)
      export LIBSCRIPT_SECRETS="${1#*=}"
      shift
      ;;
    --variant=*)
      export LIBSCRIPT_CLI_VARIANT="${1#*=}"
      export LIBSCRIPT_VARIANT="${1#*=}"
      shift
      ;;
    --variant)
      shift
      export LIBSCRIPT_CLI_VARIANT="${1:-}"
      export LIBSCRIPT_VARIANT="${1:-}"
      shift
      ;;
    --prefer-distro|--choose-official)
      export LIBSCRIPT_CLI_VARIANT='distro'
      export LIBSCRIPT_VARIANT='distro'
      shift
      ;;
    --prefer-libscript)
      export LIBSCRIPT_CLI_VARIANT='libscript'
      export LIBSCRIPT_VARIANT='libscript'
      shift
      ;;
    --distro-components=*)
      export LIBSCRIPT_DISTRO_COMPONENTS="${LIBSCRIPT_DISTRO_COMPONENTS:+${LIBSCRIPT_DISTRO_COMPONENTS},}${1#*=}"
      shift
      ;;
    --distro-components)
      shift
      export LIBSCRIPT_DISTRO_COMPONENTS="${LIBSCRIPT_DISTRO_COMPONENTS:+${LIBSCRIPT_DISTRO_COMPONENTS},}${1:-}"
      shift
      ;;
    --libscript-components=*)
      export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:+${LIBSCRIPT_LIBSCRIPT_COMPONENTS},}${1#*=}"
      shift
      ;;
    --libscript-components)
      shift
      export LIBSCRIPT_LIBSCRIPT_COMPONENTS="${LIBSCRIPT_LIBSCRIPT_COMPONENTS:+${LIBSCRIPT_LIBSCRIPT_COMPONENTS},}${1:-}"
      shift
      ;;
    --version-policy=*)
      export LIBSCRIPT_CLI_VERSION_POLICY="${1#*=}"
      export LIBSCRIPT_VERSION_POLICY="${1#*=}"
      shift
      ;;
    --version-policy)
      shift
      export LIBSCRIPT_CLI_VERSION_POLICY="${1:-}"
      export LIBSCRIPT_VERSION_POLICY="${1:-}"
      shift
      ;;
    --strict-variant|--no-variant-fallback)
      export LIBSCRIPT_STRICT_VARIANT=1
      export LIBSCRIPT_CLI_VARIANT_FALLBACK='error'
      export LIBSCRIPT_VARIANT_FALLBACK='error'
      shift
      ;;
    *)
      break
      ;;
  esac
done
CMD="${1:-}"
if [ -z "$CMD" ] || [ "$CMD" = "help" ] || [ "$CMD" = "--help" ] || [ "$CMD" = "-h" ] || [ "$CMD" = "/?" ] || [ "$CMD" = "-?" ]; then
  show_help
  exit 0
fi

if [ "$CMD" = "--version" ] || [ "$CMD" = "-v" ]; then
  printf '%s\n' "${LIBSCRIPT_VERSION:-dev}"
  exit 0
fi

STACK="${STACK%"${LIBSCRIPT_ENTRY_FILE}":}"
case "$CMD" in
  ls-remote|ls|which|env|info|search|db-search|list|semver)
    STACK=''
    ;;
esac
export STACK

[ "$#" -gt 0 ] && shift

# ## libscript_source_cli_cmd
# Sources a CLI command handler script while preserving THIS_FILE, SCRIPT_DIR, and SCRIPT_NAME hygiene.
libscript_source_cli_cmd() {
  _ls_src_this="${THIS_FILE:-}"
  _ls_src_dir="${SCRIPT_DIR:-}"
  unset SCRIPT_NAME || true
  SCRIPT_NAME="$1"
  export SCRIPT_NAME
  shift
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  [ -n "${_ls_src_this:-}" ] && THIS_FILE="$_ls_src_this"
  [ -n "${_ls_src_dir:-}" ] && SCRIPT_DIR="$_ls_src_dir"
}

# shellcheck disable=SC1091
case "$CMD" in
  list) libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/cli/commands/core/list.sh" "$@" ;;
  process-downloads) libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/cli/commands/deps/process_downloads.sh" "$@" ;;
  provision|deprovision|backup|export-remote|restore|import-remote|cluster|import-image|publish-marketplace)
    exec "$LIBSCRIPT_ROOT_DIR/infrastructure/cli.sh" "$CMD" "$@"
    ;;
  infrastructure) exec "$LIBSCRIPT_ROOT_DIR/infrastructure/cli.sh" "$@" ;;
  rapid-experiment) exec "$LIBSCRIPT_ROOT_DIR/experiments/cli/rapid_experiment.sh" "$@" ;;
  deploy) exec "$LIBSCRIPT_ROOT_DIR/workloads/services/deploy.sh" "$@" ;;
  deploy-remote) exec "$LIBSCRIPT_ROOT_DIR/workloads/services/deploy-remote.sh" "$@" ;;
  netctl) exec "$LIBSCRIPT_ROOT_DIR/_lib/networking/netctl/cli.sh" "$@" ;;
  search) libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/cli/commands/core/search.sh" "$@" ;;
  start|stop|status|health|logs|restart|up|down|deprovision-db|export-state|import-state|prepare-storage)
    libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/workloads/services/actions.sh" "$@"
    ;;
  uninstall-service)
    if [ $# -eq 0 ] || [ "${1:-}" = "libscript.json" ] || [ "${1##*.}" = "json" ] || [ "${1#--}" != "${1:-}" ]; then
      libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/workloads/services/actions.sh" "$@"
    fi
    ;;
  install-deps) libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/cli/commands/deps/install.sh" "$@" ;;
  depends)
    if [ $# -eq 0 ]; then
      printf '%s\n' 'Error: at least one package_name is required for depends' >&2
      exit 1
    fi
    SCRIPT_NAME="$LIBSCRIPT_ROOT_DIR/engine/common/pkg_mgr.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "$SCRIPT_NAME"
    unset SCRIPT_NAME || true
    libscript_depends "$@"
    exit $?
    ;;
  db-search) libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/cli/commands/registry/search.sh" "$@" ;;
  update-db) libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/cli/commands/registry/update.sh" "$@" ;;
  semver) libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/cli/commands/core/semver.sh" "$@" ;;
  synthesize|synthesize-image|build-image|build-installer|hydrate-cache|package-as|distro|repogen)
    exec "$LIBSCRIPT_ROOT_DIR/synthesis/cli.sh" "$CMD" "$@"
    ;;
  scaffold|new-component) exec "$LIBSCRIPT_ROOT_DIR/cli/commands/scaffold/scaffold.sh" "$@" ;;
  config) libscript_source_cli_cmd "$LIBSCRIPT_ROOT_DIR/cli/commands/config/config.sh" "$@"; exit 0 ;;
  workload|payload) exec "$LIBSCRIPT_ROOT_DIR/workloads/engine.sh" "$@" ;;
  constellation) exec "$LIBSCRIPT_ROOT_DIR/workloads/constellations/engine.sh" "$@" ;;
  stack) exec "$LIBSCRIPT_ROOT_DIR/workloads/cli.sh" 'stack' "$@" ;;
  app) exec "$LIBSCRIPT_ROOT_DIR/workloads/cli.sh" 'app' "$@" ;;
  trait) exec "$LIBSCRIPT_ROOT_DIR/traits/engine.sh" "$@" ;;
  experiment|experiments) exec "$LIBSCRIPT_ROOT_DIR/experiments/cli/cli.sh" "$@" ;;
  resolve-env) exec "$LIBSCRIPT_ROOT_DIR/cli/commands/resolve_env.sh" "$@" ;;
  train|infer|serve-ml|eval-ml|benchmark-ml) exec "$LIBSCRIPT_ROOT_DIR/workloads/ai/actions.sh" "$CMD" "$@" ;;
  env)
    if [ "${1:-}" = "--manifest" ] || [ -z "${1:-}" ] || [ -f "${1:-}" ]; then
      _env_manifest='libscript.json'
      _env_fmt='sh'
      if [ "${1:-}" = "--manifest" ]; then
        shift || true
        if [ -n "${1:-}" ] && [ "${1#--}" = "$1" ]; then
          _env_manifest="$1"
          shift || true
        fi
      elif [ -n "${1:-}" ] && [ -f "${1:-}" ]; then
        _env_manifest="$1"
        shift || true
      fi
      for _e_arg in "$@"; do
        case "$_e_arg" in
          --format=*) _env_fmt="${_e_arg#*=}" ;;
          sh|bash|zsh|fish|cmd|powershell|ps1|docker|dockerfile|docker_compose|dotenv|envfile|systemd|json) _env_fmt="$_e_arg" ;;
        esac
      done
      SCRIPT_NAME="$LIBSCRIPT_ROOT_DIR/engine/common/env_printer.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1090,SC1091
      . "$SCRIPT_NAME"
      unset SCRIPT_NAME || true
      libscript_print_manifest_env "$_env_fmt" "$_env_manifest"
      exit 0
    fi
    ;;
esac

IS_ACTION=0
export REQ_VERSION=0
case "$CMD" in
  install|install-service|uninstall-service|use|download)
    IS_ACTION=1; export REQ_VERSION=1 ;;
  remove|uninstall|status|health|test|ls|ls-remote|start|stop|restart|logs|up|down|target-add|target-rm|target-ls|component-add|component-ls)
    IS_ACTION=1 ;;
  run|which|exec|env|serve|route|info)
    IS_ACTION=1; export REQ_VERSION=1 ;;
esac

ACTION_PKG="$CMD"
if [ "$IS_ACTION" = "1" ]; then
  ACTION_PKG="$1"
  if [ -z "$ACTION_PKG" ]; then
    printf '%s\n' "Error: package_name is required for $CMD" >&2
    exit 1
  fi
  set -- "$CMD" "$@"
fi

SCRIPT_DIR="$LIBSCRIPT_CLI_DIR"

TARGET=""
if [ "$ACTION_PKG" = "cloud" ]; then
  TARGET="$LIBSCRIPT_CLI_DIR/infrastructure/resources/core"
elif [ -f "$SCRIPT_DIR/$ACTION_PKG/cli.sh" ]; then
  TARGET="$LIBSCRIPT_CLI_DIR/$ACTION_PKG"
elif [ -f "$SCRIPT_DIR/_lib/$ACTION_PKG/cli.sh" ]; then
  TARGET="$LIBSCRIPT_CLI_DIR/_lib/$ACTION_PKG"
elif [ -f "$SCRIPT_DIR/workloads/apps/$ACTION_PKG/cli.sh" ]; then
  TARGET="$LIBSCRIPT_CLI_DIR/workloads/apps/$ACTION_PKG"
elif [ -f "$SCRIPT_DIR/infrastructure/providers/$ACTION_PKG/cli.sh" ]; then
  TARGET="$LIBSCRIPT_CLI_DIR/infrastructure/providers/$ACTION_PKG"
else
  if ! matches=$(find_components | grep -i "$ACTION_PKG"); then
    matches=""
  fi
  if ! count=$(printf '%s\n' "$matches" | grep -c .); then
    count=0
  fi
  if [ "$count" -eq 0 ]; then
    printf '%s\n' "Error: Unknown component '$ACTION_PKG'." >&2
    exit 1
  elif [ "$count" -eq 1 ]; then
    TARGET="$LIBSCRIPT_CLI_DIR/$matches"
  else
    if ! exact_match=$(printf '%s\n' "$matches" | grep "/$ACTION_PKG$"); then
      exact_match=""
    fi
    if ! exact_count=$(printf '%s\n' "$exact_match" | grep -c .); then
      exact_count=0
    fi
    if [ "$exact_count" -eq 1 ]; then
      TARGET="$LIBSCRIPT_CLI_DIR/$exact_match"
    else
      printf '%s\n' "Error: Component '$ACTION_PKG' is ambiguous. Matches:" >&2
      printf '%s\n' "$matches" | sed 's/^/  /' >&2
      exit 1
    fi
  fi
fi

if [ "$CMD" = "use" ] && [ -f "$TARGET/manifest.json" ]; then
  if grep -Eq '"tier"[[:space:]]*:[[:space:]]*"T2"' "$TARGET/manifest.json" 2>/dev/null; then
    printf "Error: Cannot 'use' T2 system/sysroot recipe '%s' in unprivileged userland; install into LIBSCRIPT_TARGET_SYSROOT instead.\n" "$ACTION_PKG" >&2
    exit 2
  fi
fi

if [ -x "$TARGET/cli.sh" ]; then
  exec "$TARGET/cli.sh" "$@"
elif [ -f "$TARGET/cli.sh" ]; then
  exec sh "$TARGET/cli.sh" "$@"
else
  printf '%s\n' "Error: Local CLI not found in $TARGET" >&2
  exit 1
fi
