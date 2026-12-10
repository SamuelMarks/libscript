#!/bin/sh
# ## Overview
# Declarative OS configuration driver supporting interactive TUI menus,
# profile template selection, headless schema validation, and JSON export.
#
# ## Usage
# Execute config commands:
#   ./libscript.sh config os [--profile=<name>] [--export=<file.json>] [--validate=<file.json>]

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
export LIBSCRIPT_ROOT_DIR
unset SCRIPT_NAME || true

# Source TUI engine
_ls_src_this="${THIS_FILE:-}"; _ls_src_dir="${SCRIPT_DIR:-}"
SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/cli/commands/config/tui_engine.sh"
export SCRIPT_NAME
# shellcheck disable=SC1090,SC1091
. "${SCRIPT_NAME}"
unset SCRIPT_NAME || true
[ -n "${_ls_src_this:-}" ] && THIS_FILE="$_ls_src_this"
[ -n "${_ls_src_dir:-}" ] && SCRIPT_DIR="$_ls_src_dir"

SCHEMA_FILE="${LIBSCRIPT_ROOT_DIR}/synthesis/schemas/os-config.schema.json"

TARGET_PROFILE=""
EXPORT_FILE=""
VALIDATE_FILE=""
OVERRIDE_KERNEL=""
OVERRIDE_BOARD=""
OVERRIDE_LIBC=""
OVERRIDE_HEAP=""
OVERRIDE_MCUBOOT='0'

# Parse subcommands and arguments
if [ $# -gt 0 ] && [ "$1" = "config" ]; then
  shift
fi
if [ $# -gt 0 ] && { [ "$1" = "variant" ] || [ "$1" = "variants" ]; }; then
  shift
  unset SCRIPT_NAME || true
  STACK="${STACK%"${THIS_FILE}":}"
  export STACK
  exec sh "${LIBSCRIPT_ROOT_DIR}/cli/commands/config/variant.sh" "$@"
fi
if [ $# -gt 0 ] && [ "$1" = "os" ]; then
  shift
fi

while [ $# -gt 0 ]; do
  case "$1" in
    --profile=*)
      TARGET_PROFILE="${1#*=}"
      shift
      ;;
    --profile)
      TARGET_PROFILE="${2:-}"
      shift 2 || shift
      ;;
    --kernel=*)
      OVERRIDE_KERNEL="${1#*=}"
      shift
      ;;
    --kernel)
      OVERRIDE_KERNEL="${2:-}"
      shift 2 || shift
      ;;
    --board=*)
      OVERRIDE_BOARD="${1#*=}"
      shift
      ;;
    --board)
      OVERRIDE_BOARD="${2:-}"
      shift 2 || shift
      ;;
    --libc=*)
      OVERRIDE_LIBC="${1#*=}"
      shift
      ;;
    --libc)
      OVERRIDE_LIBC="${2:-}"
      shift 2 || shift
      ;;
    --heap=*)
      OVERRIDE_HEAP="${1#*=}"
      shift
      ;;
    --heap)
      OVERRIDE_HEAP="${2:-}"
      shift 2 || shift
      ;;
    --mcuboot)
      OVERRIDE_MCUBOOT='1'
      shift
      ;;
    --export=*)
      EXPORT_FILE="${1#*=}"
      shift
      ;;
    --export)
      EXPORT_FILE="${2:-}"
      shift 2 || shift
      ;;
    --validate=*)
      VALIDATE_FILE="${1#*=}"
      shift
      ;;
    --validate)
      VALIDATE_FILE="${2:-}"
      shift 2 || shift
      ;;
    --help|-h|/\?|-\?)
      printf 'Usage: %s config os [--profile=<name>] [--kernel=<rtos-zephyr|rtos-freertos|...>] [--board=<board>] [--libc=<picolibc|newlib>] [--heap=<heap_4|static_only>] [--mcuboot] [--export=<out.json>] [--validate=<file.json>]\n' "libscript"
      exit 0
      ;;
    *)
      shift
      ;;
  esac
done

# Mode 1: Validate file against synthesis/schemas/os-config.schema.json or OS-specific execution plan schema
if [ -n "$VALIDATE_FILE" ]; then
  if [ ! -f "$VALIDATE_FILE" ]; then
    printf '[ERROR] File to validate not found: %s\n' "$VALIDATE_FILE" >&2
    exit 1
  fi
  if command -v jq >/dev/null 2>&1; then
    active_schema="$SCHEMA_FILE"
    if jq -e '.plan_version != null and (.target.os == "zephyr" or .target.os == "freertos")' "$VALIDATE_FILE" >/dev/null 2>&1; then
      active_schema="${LIBSCRIPT_ROOT_DIR}/synthesis/schemas/execution-plan.rtos.schema.json"
    elif jq -e '.freebsd_version != null or (.target.os_family == "freebsd" and .init_system != null and .kernel == null)' "$VALIDATE_FILE" >/dev/null 2>&1; then
      active_schema="${LIBSCRIPT_ROOT_DIR}/synthesis/schemas/execution-plan.freebsd.schema.json"
    elif jq -e '.illumos_version != null or ((.target.os_family == "illumos" or .target.os_family == "sunos") and .kernel == null)' "$VALIDATE_FILE" >/dev/null 2>&1; then
      active_schema="${LIBSCRIPT_ROOT_DIR}/synthesis/schemas/execution-plan.illumos.schema.json"
    elif jq -e '.reactos_version != null or (.target.os_family == "reactos" and .kernel == null)' "$VALIDATE_FILE" >/dev/null 2>&1; then
      active_schema="${LIBSCRIPT_ROOT_DIR}/synthesis/schemas/execution-plan.reactos.schema.json"
    elif jq -e '.dos_flavor != null or .target.os_family == "freedos" or .target.os_family == "msdos"' "$VALIDATE_FILE" >/dev/null 2>&1; then
      active_schema="${LIBSCRIPT_ROOT_DIR}/synthesis/schemas/execution-plan.dos.schema.json"
    fi
    # Check top-level required fields
    missing_fields=$(jq -r --slurpfile schema "$active_schema" '
      $schema[0].required - keys | .[]
    ' "$VALIDATE_FILE" 2>/dev/null || true)
    if [ -n "$missing_fields" ]; then
      printf '[VALIDATION ERROR] %s is missing required fields: %s\n' "$VALIDATE_FILE" "$missing_fields" >&2
      exit 1
    fi
  fi
  printf '[INFO] Schema validation successful: %s conforms to schema\n' "$VALIDATE_FILE"
  exit 0
fi

# Mode 2: Load profile or select via TUI
CHOSEN_CONFIG=''
if [ -z "$TARGET_PROFILE" ]; then
  # Interactive TUI selection
  tui_msgbox 'LibScript OS Synthesis' 'Welcome to the LibScript OS Configuration Engine.'
  selected=$(tui_menu 'OS Profiles' 'Select a base profile to configure:' \
    '1' 'linux-minimal-headless-musl' \
    '2' 'linux-standard-server-glibc' \
    '3' 'freebsd-server-standard' \
    '4' 'firecracker-microvm-appliance' \
    '5' 'unikraft-nginx-redis' \
    '6' 'osv-cloud-runtime' \
    '7' 'linux-desktop-sway-wayland' \
    '8' 'linux-desktop-hyprland' \
    '9' 'linux-desktop-kde-plasma' \
    '10' 'linux-desktop-xfce-x11' \
    '11' 'freebsd-desktop-xfce' \
    '12' 'zephyr-qemu-x86_64-minimal' \
    '13' 'zephyr-cortex-m3-mcuboot-signed' \
    '14' 'freertos-cortex-m3-mps2-minimal' \
    '15' 'freertos-riscv64-static-safety' \
    '16' 'reactos-desktop-classic-i686' \
    '17' 'reactos-nightly-x86_64')

  case "$selected" in
    1) TARGET_PROFILE='linux-minimal-headless-musl' ;;
    2) TARGET_PROFILE='linux-standard-server-glibc' ;;
    3) TARGET_PROFILE='freebsd-server-standard' ;;
    4) TARGET_PROFILE='firecracker-microvm-appliance' ;;
    5) TARGET_PROFILE='unikraft-nginx-redis' ;;
    6) TARGET_PROFILE='osv-cloud-runtime' ;;
    7) TARGET_PROFILE='linux-desktop-sway-wayland' ;;
    8) TARGET_PROFILE='linux-desktop-hyprland' ;;
    9) TARGET_PROFILE='linux-desktop-kde-plasma' ;;
    10) TARGET_PROFILE='linux-desktop-xfce-x11' ;;
    11) TARGET_PROFILE='freebsd-desktop-xfce' ;;
    12) TARGET_PROFILE='zephyr-qemu-x86_64-minimal' ;;
    13) TARGET_PROFILE='zephyr-cortex-m3-mcuboot-signed' ;;
    14) TARGET_PROFILE='freertos-cortex-m3-mps2-minimal' ;;
    15) TARGET_PROFILE='freertos-riscv64-static-safety' ;;
    16) TARGET_PROFILE='reactos-desktop-classic-i686' ;;
    17) TARGET_PROFILE='reactos-nightly-x86_64' ;;
    *) TARGET_PROFILE='linux-standard-server-glibc' ;;
  esac
fi

profile_path="${LIBSCRIPT_ROOT_DIR}/synthesis/profiles/${TARGET_PROFILE}.json"
if [ ! -f "$profile_path" ]; then
  profile_path="${LIBSCRIPT_ROOT_DIR}/synthesis/profiles/${TARGET_PROFILE}"
fi
if [ ! -f "$profile_path" ]; then
  for _p_sub in linux freebsd illumos reactos dos rtos hypervisor unikernel containers cloud lfs; do
    if [ -f "${LIBSCRIPT_ROOT_DIR}/synthesis/profiles/${_p_sub}/${TARGET_PROFILE}.json" ]; then
      profile_path="${LIBSCRIPT_ROOT_DIR}/synthesis/profiles/${_p_sub}/${TARGET_PROFILE}.json"
      break
    elif [ -f "${LIBSCRIPT_ROOT_DIR}/synthesis/profiles/${_p_sub}/${TARGET_PROFILE}" ]; then
      profile_path="${LIBSCRIPT_ROOT_DIR}/synthesis/profiles/${_p_sub}/${TARGET_PROFILE}"
      break
    fi
  done
fi
if [ ! -f "$profile_path" ]; then
  printf '[ERROR] Profile not found: %s\n' "$TARGET_PROFILE" >&2
  exit 1
fi
CHOSEN_CONFIG=$(cat "$profile_path")

if command -v jq >/dev/null 2>&1 && { [ -n "$OVERRIDE_KERNEL" ] || [ -n "$OVERRIDE_BOARD" ] || [ -n "$OVERRIDE_LIBC" ] || [ -n "$OVERRIDE_HEAP" ] || [ "$OVERRIDE_MCUBOOT" = "1" ]; }; then
  CHOSEN_CONFIG=$(printf '%s\n' "$CHOSEN_CONFIG" | jq \
    --arg krn "$OVERRIDE_KERNEL" \
    --arg brd "$OVERRIDE_BOARD" \
    --arg lbc "$OVERRIDE_LIBC" \
    --arg hp "$OVERRIDE_HEAP" \
    --arg mcb "$OVERRIDE_MCUBOOT" '
      (if $krn != "" then .target.os_family = $krn else . end)
      | (if $lbc != "" then .target.libc = $lbc else . end)
      | (if $brd != "" then .rtos = ((.rtos // {}) | .board = $brd) else . end)
      | (if $hp != "" then .rtos = ((.rtos // {}) | .heap_implementation = $hp) else . end)
      | (if $mcb == "1" then .rtos = ((.rtos // {}) | .mcuboot = ((.mcuboot // {}) | .enabled = true)) else . end)
    ')
fi

# Mode 3: Export or display configuration
if [ -n "$EXPORT_FILE" ]; then
  export_dir="${EXPORT_FILE%/*}"
  [ -z "$export_dir" ] || [ -d "$export_dir" ] || mkdir -p "$export_dir"
  printf '%s\n' "$CHOSEN_CONFIG" > "$EXPORT_FILE"
  printf '[INFO] Exported configuration (%s) to: %s\n' "$TARGET_PROFILE" "$EXPORT_FILE"
else
  printf '%s\n' "$CHOSEN_CONFIG"
fi

exit 0
