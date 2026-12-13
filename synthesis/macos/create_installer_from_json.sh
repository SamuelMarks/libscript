#!/bin/sh
# ## Overview
# Generates deterministic execution plans, synthesized packaging.json metadata, and macOS
# .pkg / .dmg build scripts from a declarative libscript.json manifest via engine/solver/resolve_stack.sh.
#
# ## Usage
# ./synthesis/macos/create_installer_from_json.sh -f <manifest.json> [-o <output_dir>] [-a <0|1>] [--build-pkg] [--build-dmg]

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

ALL_DEPS=0
OUTPUT_FOLDER="${LIBSCRIPT_ROOT_DIR}/tmp"
FILENAME=''
BUILD_PKG=0
BUILD_DMG=0

# ## show_help
# Displays CLI options for generating macOS installer plans and scripts from JSON.
show_help() {
  printf 'Usage: %s -f <manifest.json> [-o <output_dir>] [-a <0|1>] [--build-pkg] [--build-dmg]\n' "$(basename "$THIS_FILE")"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|/\?) show_help; exit 0 ;;
    -a) ALL_DEPS="$2"; shift 2 ;;
    -f|--file) FILENAME="$2"; shift 2 ;;
    -o|--out-dir) OUTPUT_FOLDER="$2"; shift 2 ;;
    --build-pkg) BUILD_PKG=1; shift ;;
    --build-dmg) BUILD_DMG=1; shift ;;
    -v) shift ;;
    *)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 2
      ;;
  esac
done
export ALL_DEPS OUTPUT_FOLDER

if [ -z "$FILENAME" ] || [ ! -f "$FILENAME" ]; then
  show_help >&2
  printf '[ERROR] Existing JSON manifest must be supplied via -f <file>\n' >&2
  exit 2
fi

if ! command -v jq >/dev/null 2>&1; then
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install jq latest >/dev/null 2>&1 || true
fi

mkdir -p "$OUTPUT_FOLDER"
PLAN_OUT="${OUTPUT_FOLDER}/execution-plan.json"
"${LIBSCRIPT_ROOT_DIR}/engine/solver/resolve_stack.sh" "$FILENAME" "$PLAN_OUT"

APP_NAME=$(jq -r '.name // .profile_name // "libscript-stack"' "$FILENAME")
APP_VER=$(jq -r '.version // "1.0.0"' "$FILENAME")
SLUG=$(printf '%s' "$APP_NAME" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g; s/-\{1,\}/-/g; s/^-//; s/-$//')
[ -z "$SLUG" ] && SLUG='stack'

# Deterministic UUIDv5 UpgradeCode via engine/common/uuid_gen.sh
UPG_GUID=$("${LIBSCRIPT_ROOT_DIR}/engine/common/uuid_gen.sh" '6ba7b810-9dad-11d1-80b4-00c04fd430c8' "macos|${SLUG}")

jq -n \
  --arg name "$SLUG" \
  --arg title "$APP_NAME" \
  --arg ver "$APP_VER" \
  --arg upg "$UPG_GUID" \
  --arg bid "org.libscript.pkg.${SLUG}" \
  --slurpfile plan "$PLAN_OUT" \
  '{
    name: $name,
    title: $title,
    version: $ver,
    publisher: "LibScript Open Source Project",
    upgrade_code: $upg,
    bundle_identifier: $bid,
    topology: "standalone",
    features: (($plan[0].selected // []) | map({id: .name, title: .name, description: ("Installs " + .name), default: true, mandatory: false}))
  }' > "${OUTPUT_FOLDER}/packaging.json"

BUILD_MAC_SH="${OUTPUT_FOLDER}/build_macos_${SLUG}.sh"
BUILD_MAC_CMD="${OUTPUT_FOLDER}/build_macos_${SLUG}.cmd"
cat << EOF_BSH > "$BUILD_MAC_SH"
#!/bin/sh
# ## Overview
# Generated macOS .pkg & .dmg builder for ${APP_NAME}.
#
# ## Usage
# ./build_macos_${SLUG}.sh [--online|--offline] [--format pkg|dmg]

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
: "\${LIBSCRIPT_ROOT_DIR:=${LIBSCRIPT_ROOT_DIR}}"
unset SCRIPT_NAME || true
exec "\${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "\${SCRIPT_DIR}/packaging.json" --out-dir "\$SCRIPT_DIR" "\$@"
EOF_BSH
chmod 0755 "$BUILD_MAC_SH"

_WIN_ROOT=$(printf '%s' "$LIBSCRIPT_ROOT_DIR" | tr '/' '\134')
cat << GEN_CMD | awk '{ printf "%s\r\n", $0 }' > "$BUILD_MAC_CMD"
@echo off
REM # build_macos_${SLUG}.cmd
REM
REM ## Overview
REM Generated Windows Batch companion macOS .pkg & .dmg builder for ${APP_NAME}.
REM
REM ## Usage
REM build_macos_${SLUG}.cmd [--online|--offline] [--format pkg|dmg]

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
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" "!SCRIPT_DIR!\packaging.json" --out-dir "!SCRIPT_DIR!" %*
exit /b !ERRORLEVEL!
GEN_CMD

if [ "$BUILD_PKG" -eq 1 ]; then
  "${SCRIPT_DIR}/build_pkg.sh" "${OUTPUT_FOLDER}/packaging.json" --out "${OUTPUT_FOLDER}/${SLUG}-${APP_VER}.pkg"
fi
if [ "$BUILD_DMG" -eq 1 ] && [ -x "${SCRIPT_DIR}/build_dmg.sh" ]; then
  "${SCRIPT_DIR}/build_dmg.sh" "${OUTPUT_FOLDER}/packaging.json" --out "${OUTPUT_FOLDER}/${SLUG}-${APP_VER}.dmg"
fi

printf '[OK] Generated macOS packaging spec, execution plan, and build runner in %s\n' "$OUTPUT_FOLDER"
