#!/bin/sh
# ## Overview
# Generates deterministic POSIX (.sh) and Windows Batch (.cmd) stack installer packages
# from a JSON manifest using _lib/utilities/jq and engine/solver/resolve_stack.sh.
#
# ## Usage
# ./synthesis/msi/create_installer_from_json.sh -f <manifest.json> [-o <output_dir>] [-a <0|1>]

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

VERBOSE=0
ALL_DEPS=0
HELP=0
OUTPUT_FOLDER="${LIBSCRIPT_ROOT_DIR}/tmp"
BASE="${BASE:-alpine:latest debian:bookworm-slim}"
FILENAME=""

# ## show_help
# Displays command-line usage instructions and available options.
show_help() {
  printf 'Create install scripts from JSON.\n\n'
  printf '  -a <0|1>   whether to install all dependencies (required AND optional)\n'
  printf '  -f <file>  path to JSON manifest\n'
  printf '  -o <dir>   output folder (defaults to ./tmp)\n'
  printf '  -b <list>  base images for docker (default: "%s")\n' "$BASE"
  printf '  -v         increase verbosity\n'
  printf '  -h, --help show help text\n'
}

for _arg in "$@"; do
  if [ "$_arg" = "--help" ] || [ "$_arg" = "-h" ] || [ "$_arg" = "/?" ] || [ "$_arg" = "-?" ]; then
    show_help
    exit 0
  fi
done

while getopts 'a:b:f:o:vh' opt; do
  case "${opt}" in
    a) ALL_DEPS="${OPTARG}" ;;
    b) BASE="${OPTARG}" ;;
    f) FILENAME="${OPTARG}" ;;
    o) OUTPUT_FOLDER="${OPTARG}" ;;
    v) VERBOSE=$((VERBOSE + 1)) ;;
    h) HELP=1 ;;
    *) ;;
  esac
done
export ALL_DEPS OUTPUT_FOLDER BASE VERBOSE

shift "$((OPTIND - 1))"
if [ $# -gt 0 ]; then
  printf '[WARN] Extra arguments provided: %s\n' "$*" >&2
fi

if [ "$HELP" -ge 1 ]; then
  show_help
  exit 0
fi

if [ -z "$FILENAME" ]; then
  show_help >&2
  printf 'Error: JSON file must be specified with -f\n' >&2
  exit 2
fi

if [ ! -f "$FILENAME" ]; then
  show_help >&2
  printf 'Error: JSON file specified with -f must exist: %s\n' "$FILENAME" >&2
  exit 2
fi

# ## ensure_jq
# Ensures jq is available on PATH, bootstrapping _lib/utilities/jq if required.
ensure_jq() {
  if command -v jq >/dev/null 2>&1; then
    return 0
  fi
  if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1091
    . "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" >/dev/null 2>&1 || true
    unset SCRIPT_NAME || true
  fi
  if ! command -v jq >/dev/null 2>&1; then
    STACK="" "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install jq latest >/dev/null 2>&1
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" ]; then
      SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh"
      export SCRIPT_NAME
      # shellcheck disable=SC1091
      . "${LIBSCRIPT_ROOT_DIR}/_lib/utilities/jq/env.sh" >/dev/null 2>&1 || true
      unset SCRIPT_NAME || true
    fi
  fi
}

ensure_jq
mkdir -p "$OUTPUT_FOLDER"

PLAN_OUT="${OUTPUT_FOLDER}/execution-plan.json"
"${LIBSCRIPT_ROOT_DIR}/engine/solver/resolve_stack.sh" "$FILENAME" "$PLAN_OUT"

APP_NAME=$(jq -r '.name // .profile_name // "libscript-stack"' "$FILENAME")
INSTALL_SH="${OUTPUT_FOLDER}/install_${APP_NAME}.sh"
INSTALL_CMD="${OUTPUT_FOLDER}/install_${APP_NAME}.cmd"

cat << GEN_SH > "$INSTALL_SH"
#!/bin/sh
# ## Overview
# Generated stack installer for ${APP_NAME}.
#
# ## Usage
# ./install_${APP_NAME}.sh [args...]

set -feu

if [ "\${SCRIPT_NAME-}" ]; then
  THIS_FILE="\${SCRIPT_NAME}"
elif [ "\${BASH_SOURCE-}" ]; then
  THIS_FILE="\${BASH_SOURCE}"
elif [ "\${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="\${(%):-%x}"
else
  THIS_FILE="\${0}"
fi

case "\${STACK+x}" in
  *':'"\${THIS_FILE}"':'*)
    printf '[STOP]     processing "%s"\n' "\${THIS_FILE}" >&2
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "\${THIS_FILE}" >&2 ;;
esac
export STACK="\${STACK:-}\${THIS_FILE}"':'
SCRIPT_DIR=\$(cd -- "\$(dirname -- "\${THIS_FILE}")" && pwd)
: "\${LIBSCRIPT_ROOT_DIR:=\$(d="\$SCRIPT_DIR"; while [ ! -f "\$d/libscript.sh" ]; do n="\${d%/*}"; [ -z "\$n" ] && n="/"; [ "\$d" = "\$n" ] && break; d="\$n"; done; if [ -f "\$d/libscript.sh" ]; then printf '%s\n' "\$d"; else printf '%s\n' "${LIBSCRIPT_ROOT_DIR}"; fi)}"
unset SCRIPT_NAME || true

if jq -e '.stages' "\${SCRIPT_DIR}/execution-plan.json" >/dev/null 2>&1; then
  exec "\${LIBSCRIPT_ROOT_DIR}/engine/solver/execute_plan.sh" "\${SCRIPT_DIR}/execution-plan.json" "\$@"
fi
for _pkg in \$(jq -r '.selected[]?.name // empty' "\${SCRIPT_DIR}/execution-plan.json"); do
  "\${LIBSCRIPT_ROOT_DIR}/libscript.sh" install "\$_pkg" latest
done
GEN_SH
chmod +x "$INSTALL_SH"

_WIN_ROOT=$(printf '%s' "$LIBSCRIPT_ROOT_DIR" | tr '/' '\134')
cat << GEN_CMD | awk '{ printf "%s\r\n", $0 }' > "$INSTALL_CMD"
@echo off
REM # install_${APP_NAME}.cmd
REM
REM ## Overview
REM Generated Windows Batch stack installer for ${APP_NAME}.
REM
REM ## Usage
REM install_${APP_NAME}.cmd [args...]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        echo [STOP] processing "!THIS_FILE!" >&2
        exit /b 0
    )
)
set "STACK=%STACK%:!THIS_FILE!:"

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

if not defined LIBSCRIPT_ROOT_DIR (
    set "d=!SCRIPT_DIR!"
    call :find_root
)
goto :root_found

REM ## find_root
REM Ascends the directory tree looking for ROOT or libscript.cmd.
:find_root
if exist "!d!\libscript.cmd" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
if exist "!d!\ROOT" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" (
    set "LIBSCRIPT_ROOT_DIR=${_WIN_ROOT}"
    exit /b 0
)
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
jq -e ".stages" "!SCRIPT_DIR!\execution-plan.json" >nul 2>&1
if not errorlevel 1 (
    call "!LIBSCRIPT_ROOT_DIR!\engine\solver\execute_plan.cmd" "!SCRIPT_DIR!\execution-plan.json" %*
    exit /b !ERRORLEVEL!
)
for /f "usebackq delims=" %%P in (\`jq -r ".selected[]?.name // empty" "!SCRIPT_DIR!\execution-plan.json"\`) do (
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install "%%P" latest || exit /b 1
)
exit /b 0
GEN_CMD

printf '[OK] Generated installer plan and scripts in %s\n' "$OUTPUT_FOLDER"
exit 0
