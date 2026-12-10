#!/bin/sh
# ## Overview
# Delegates safe template rendering to engine/common/envsubst_safe.sh and engine/common/find_replace.sh.
#
# ## Usage
# ./traits/secrets/render.sh <template_file> <output_file> [secrets_kv_file]

set -feu; _tr_caller_this="${THIS_FILE:-}"; _tr_caller_dir="${SCRIPT_DIR:-}"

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
    [ -n "${_tr_caller_dir:-}" ] && SCRIPT_DIR="${_tr_caller_dir}"; [ -n "${_tr_caller_this:-}" ] && THIS_FILE="${_tr_caller_this}"; unset SCRIPT_NAME _tr_caller_this _tr_caller_dir || true
    if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"
export LIBSCRIPT_ROOT_DIR
unset SCRIPT_NAME || true
_render_self_this="${THIS_FILE}"
_render_self_dir="${SCRIPT_DIR}"

# ## print_usage
# Prints usage instructions for traits/secrets/render.sh.
print_usage() {
  printf '%s\n' "Usage: ${THIS_FILE} [--template] <template_file> [--out|--output] <output_file> [secrets_kv_file]"
}

TPL_FILE=''
OUT_FILE=''
SECRETS_FILE=''
while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h)
      print_usage
      exit 0
      ;;
    --template) TPL_FILE="${2:-}"; shift 2 ;;
    --template=*) TPL_FILE="${1#*=}"; shift ;;
    --out|--output) OUT_FILE="${2:-}"; shift 2 ;;
    --out=*|--output=*) OUT_FILE="${1#*=}"; shift ;;
    --source|--secrets) SECRETS_FILE="${2:-}"; shift 2 ;;
    --source=*|--secrets=*) SECRETS_FILE="${1#*=}"; shift ;;
    *)
      if [ -z "$TPL_FILE" ]; then
        TPL_FILE="$1"
      elif [ -z "$OUT_FILE" ]; then
        OUT_FILE="$1"
      elif [ -z "$SECRETS_FILE" ]; then
        SECRETS_FILE="$1"
      fi
      shift
      ;;
  esac
done

if [ -z "$TPL_FILE" ] || [ -z "$OUT_FILE" ]; then
  print_usage >&2
  exit 1
fi

mkdir -p "$(dirname -- "$OUT_FILE")"
cp -f "$TPL_FILE" "$OUT_FILE"
chmod 0600 "$OUT_FILE" 2>/dev/null || true

if [ -n "$SECRETS_FILE" ] && [ -f "$SECRETS_FILE" ]; then
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/find_replace.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  THIS_FILE="${_render_self_this}"
  SCRIPT_DIR="${_render_self_dir}"
  while IFS='=' read -r k v || [ -n "$k" ]; do
    case "$k" in
      ''|'#'*) continue ;;
    esac
    token="\${${k}}"
    find_replace "$token" "$v" "$OUT_FILE" > "${OUT_FILE}.tmp"
    mv -f "${OUT_FILE}.tmp" "$OUT_FILE"
  done < "$SECRETS_FILE"
else
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/engine/common/envsubst_safe.sh"
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
  unset SCRIPT_NAME || true
  THIS_FILE="${_render_self_this}"
  SCRIPT_DIR="${_render_self_dir}"
  rm -f "${OUT_FILE}.es_arg" "${OUT_FILE}.es_stdout"
  envsubst_safe "$TPL_FILE" "${OUT_FILE}.es_arg" > "${OUT_FILE}.es_stdout"
  if [ -f "${OUT_FILE}.es_arg" ]; then
    mv -f "${OUT_FILE}.es_arg" "$OUT_FILE"
    rm -f "${OUT_FILE}.es_stdout"
  else
    mv -f "${OUT_FILE}.es_stdout" "$OUT_FILE"
  fi
  chmod 0600 "$OUT_FILE" 2>/dev/null || true
fi

STACK="${STACK%"${_render_self_this}":}"
export STACK
[ -n "${_tr_caller_dir:-}" ] && SCRIPT_DIR="${_tr_caller_dir}"
[ -n "${_tr_caller_this:-}" ] && THIS_FILE="${_tr_caller_this}"
unset SCRIPT_NAME _tr_caller_this _tr_caller_dir _render_self_this _render_self_dir || true
