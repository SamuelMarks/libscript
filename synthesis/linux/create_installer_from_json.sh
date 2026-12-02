#!/bin/sh
# ## Overview
# Synthesizes `.deb`, `.rpm`, and/or `.apk` packages from an `installer.schema.json` or
# `libscript.json` specification by converting it into a normalized `packaging.json` manifest.
#
# ## Usage
# ./synthesis/linux/create_installer_from_json.sh <INSTALL_JSON> [--format deb|rpm|apk|all] [--out-dir <dir>] [OPTIONS]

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

IN_JSON=''
FWD_TMP=$(mktemp "${TMPDIR:-/tmp}/ls_cifj_args.XXXXXX")
trap 'rm -f "$FWD_TMP"' EXIT INT TERM

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?')
      printf 'Usage: %s [--config] <INSTALL_OR_LIBSCRIPT_JSON> [--format deb|rpm|apk|all] [--out-dir <dir>] [OPTIONS]\n' "$(basename "$THIS_FILE")"
      exit 0
      ;;
    --config|--manifest) IN_JSON="$2"; shift 2 ;;
    --config=*|--manifest=*) IN_JSON="${1#*=}"; shift ;;
    *)
      if [ -z "$IN_JSON" ] && [ "${1#-}" = "$1" ]; then
        IN_JSON="$1"
      else
        printf '%s\n' "$1" >> "$FWD_TMP"
      fi
      shift
      ;;
  esac
done

if [ -z "$IN_JSON" ] || [ ! -f "$IN_JSON" ]; then
  printf '[ERROR] JSON specification not found: %s\n' "${IN_JSON:-<none>}" >&2
  exit 1
fi

set --
while IFS= read -r _fl || [ -n "$_fl" ]; do
  set -- "$@" "$_fl"
done < "$FWD_TMP"
rm -f "$FWD_TMP"

# If already a packaging.json with upgrade_code or chained_packages, forward directly
if jq -e '.chained_packages or .upgrade_code' "$IN_JSON" >/dev/null 2>&1; then
  exec "${SCRIPT_DIR}/build.sh" "$IN_JSON" "$@"
fi

TMP_SPEC_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ls_lnx_from_json.XXXXXX")
trap 'rm -rf "${TMP_SPEC_DIR:?}"' EXIT INT TERM

jq '{
  name: (.name // "libscript-stack"),
  title: (.title // .description // .name // "LibScript Stack"),
  version: (.version // "1.0.0"),
  publisher: (.publisher // "LibScript Packager"),
  topology: "suite_orchestrator",
  chained_packages: (
    [ (.dependencies.required.databases[]? | {id: .name, component: .name, version: (.version // "1.0.0")}),
      (.dependencies.required.toolchains[]? | {id: .name, component: .name, version: (.version // "1.0.0")}),
      (.dependencies.required.servers[]? | select(.name != null) | {id: .name, component: .name, version: "1.0.0"}),
      ((.deps // {}) | to_entries[] | {id: .key, component: .key, version: (if (.value | type) == "string" then .value else (.value.version // "1.0.0") end)})
    ]
  )
}' "$IN_JSON" > "${TMP_SPEC_DIR}/packaging.json"

"${SCRIPT_DIR}/build.sh" "${TMP_SPEC_DIR}/packaging.json" "$@"
