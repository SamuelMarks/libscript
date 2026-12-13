#!/bin/sh
# ## Overview
# Creates a Docker-based builder environment for isolated compilation.
# 
# ## Usage
# Execute this script to spin up the Docker builder image.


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
if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ] || [ "${1:-}" = "/?" ] || [ "${1:-}" = "-?" ]; then
  printf '%s\n' "Usage: ${THIS_FILE} [OPTIONS]"
  printf '%s\n' 'See script source or documentation for more details.'
  exit 0
fi

set +f

PREFIX="${DOCKER_IMAGE_PREFIX:-deploysh-}"
SUFFIX="${DOCKER_IMAGE_SUFFIX:--latest}"
DOCKER_BUILDER='docker_builder.sh'
DOCKER_BUILDER_CMD='docker_builder.cmd'
DOCKER_BUILDER_PARALLEL='docker_builder_parallel.sh'
DOCKER_BUILDER_PARALLEL_CMD='docker_builder_parallel.cmd'
HEADER_TPL='###################\n#\t\t%s\t#\n###################\n\n'
HEADER_CMD_TPL='REM ###################\r\nREM #\t%s #\r\nREM ###################\r\n\r\n'

VERBOSE=0
INPUT_DIRECTORY=
HELP=0

while getopts 'p:s:i:vh' opt; do
    case ${opt} in
      'p')  PREFIX="${OPTARG}" ;;
      's')  SUFFIX="${OPTARG}" ;;
      'i')  INPUT_DIRECTORY="${OPTARG}" ;;
      'v')  VERBOSE=$((VERBOSE + 1)) ;;
      'h')  HELP=1 ;;
      *) ;;
    esac
done
export VERBOSE

shift "$((OPTIND - 1))"
REMAINING="$*"

# ## help
# Displays command-line usage instructions and available options.
help() {
    # shellcheck disable=SC2016
    >&2 printf 'Create Docker image builder scripts.\n
\t-p prefix ($DOCKER_IMAGE_PREFIX, default: "deploysh")
\t-s suffix ($DOCKER_IMAGE_SUFFIX, default: "-latest")
\t-i input directory (`cd`s if provided, defaults to current working directory; adds scripts here also)
\t-v verbosity (can be specified multiple times)
\t-h show help text\n\n'
}

if [ "${HELP}" -ge 1 ]; then
  # shellcheck disable=SC2016
  help
  exit 2
fi

if [ -n "${REMAINING}" ]; then
  >&2 printf '[W] Extra arguments provided: %s\n' "${REMAINING}"
fi

previous_wd="$(pwd)"
if [ "${INPUT_DIRECTORY-}" ]; then
  cd -- "${INPUT_DIRECTORY}"
fi

# ## emit_sh_header
# Writes a compliant POSIX /bin/sh header with THIS_FILE, STACK, SCRIPT_DIR, and LIBSCRIPT_ROOT_DIR using LF line endings.
emit_sh_header() {
  _out_sh="$1"
  _desc_sh="$2"
  cat <<EOF_SH_HDR > "${_out_sh}"
#!/bin/sh
# ## Overview
# ${_desc_sh}
#
# ## Usage
# ./${_out_sh}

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
: "\${LIBSCRIPT_ROOT_DIR:=\$(d="\$SCRIPT_DIR"; while [ ! -f "\$d/libscript.sh" ]; do n="\${d%/*}"; [ -z "\$n" ] && n="/"; [ "\$d" = "\$n" ] && break; d="\$n"; done; printf '%s\n' "\$d")}"

EOF_SH_HDR
  chmod +x "${_out_sh}"
}

# ## emit_cmd_header
# Writes a compliant Windows Batch header with STACK guard and :find_root resolution using CRLF line endings.
emit_cmd_header() {
  _out_cmd="$1"
  _desc_cmd="$2"
  awk -v name="${_out_cmd}" -v desc="${_desc_cmd}" 'BEGIN {
    lines[1]  = "@echo off"
    lines[2]  = "REM # " name
    lines[3]  = "REM ## Overview"
    lines[4]  = "REM " desc
    lines[5]  = "REM ## Usage"
    lines[6]  = "REM " name
    lines[7]  = ""
    lines[8]  = "setlocal EnableDelayedExpansion"
    lines[9]  = "set \"THIS_FILE=%~f0\""
    lines[10] = "if defined STACK ("
    lines[11] = "    echo \"%STACK%\" | findstr /I /C:\":%THIS_FILE%:\" >nul 2>&1"
    lines[12] = "    if not errorlevel 1 ("
    lines[13] = "        echo [STOP] processing \"!THIS_FILE!\" >&2"
    lines[14] = "        exit /b 0"
    lines[15] = "    )"
    lines[16] = ")"
    lines[17] = "set \"STACK=%STACK%:!THIS_FILE!:\""
    lines[18] = "set \"SCRIPT_DIR=%~dp0\""
    lines[19] = "if \"%SCRIPT_DIR:~-1%\"==\"\\\" set \"SCRIPT_DIR=%SCRIPT_DIR:~0,-1%\""
    lines[20] = "if not defined LIBSCRIPT_ROOT_DIR ("
    lines[21] = "    set \"d=!SCRIPT_DIR!\""
    lines[22] = "    call :find_root"
    lines[23] = ")"
    lines[24] = "goto :root_found"
    lines[25] = ""
    lines[26] = "REM ## find_root"
    lines[27] = "REM Ascends the directory tree looking for ROOT or libscript.cmd."
    lines[28] = ":find_root"
    lines[29] = "if exist \"!d!\\libscript.cmd\" ("
    lines[30] = "    set \"LIBSCRIPT_ROOT_DIR=!d!\""
    lines[31] = "    exit /b 0"
    lines[32] = ")"
    lines[33] = "if exist \"!d!\\ROOT\" ("
    lines[34] = "    set \"LIBSCRIPT_ROOT_DIR=!d!\""
    lines[35] = "    exit /b 0"
    lines[36] = ")"
    lines[37] = "for %%P in (\"!d!\") do set \"parent=%%~dpP\""
    lines[38] = "set \"d=\" & if defined parent set \"d=!parent:~0,-1!\""
    lines[39] = "if \"!d!\"==\"\" ("
    lines[40] = "    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2"
    lines[41] = "    exit /b 1"
    lines[42] = ")"
    lines[43] = "goto :find_root"
    lines[44] = ""
    lines[45] = "REM ## root_found"
    lines[46] = "REM Continues execution once LIBSCRIPT_ROOT_DIR is verified."
    lines[47] = ":root_found"
    lines[48] = ""
    for (i = 1; i <= 48; i++) {
      printf "%s\r\n", lines[i]
    }
  }' > "${_out_cmd}"
}

emit_sh_header "${DOCKER_BUILDER}" 'Auto-generated serial Docker image build script.'
emit_sh_header "${DOCKER_BUILDER_PARALLEL}" 'Auto-generated parallel Docker image build script.'
emit_cmd_header "${DOCKER_BUILDER_CMD}" 'Auto-generated serial Docker image build script.'
emit_cmd_header "${DOCKER_BUILDER_PARALLEL_CMD}" 'Auto-generated parallel Docker image build script.'

# ## collect_when_pattern
# Extracts conditional matching patterns for Dockerfile generation.
collect_when_pattern() {
  pattern="$1"
    result=''

    # Expand the pattern into positional parameters
    # shellcheck disable=SC2086
    set -- $pattern

    for f in "$@"; do
      # Check if the file exists and is a regular file
      if [ -f "$f" ]; then
        result="${result} $f"
      fi
    done

    # Output the result, trimming leading whitespace
    printf '%s\n' "${result}" | sed 's/^ *//'
}

SERVER_DFS="$(collect_when_pattern 'docker/*.server.Dockerfile')"
STORAGE_DFS="$(collect_when_pattern 'docker/*.storage.Dockerfile')"
THIRD_PARTY_DFS="$(collect_when_pattern 'docker/*.third_party.Dockerfile')"
TOOLCHAIN_DFS="$(collect_when_pattern 'docker/*.toolchain.Dockerfile')"
WWWROOT_DFS="$(collect_when_pattern 'docker/*.wwwroot.Dockerfile')"

if [ ! -d 'docker' ]; then
  SERVER_DFS="$(collect_when_pattern '*.server.Dockerfile')"
  STORAGE_DFS="$(collect_when_pattern '*.storage.Dockerfile')"
  THIRD_PARTY_DFS="$(collect_when_pattern '*.third_party.Dockerfile')"
  TOOLCHAIN_DFS="$(collect_when_pattern '*.toolchain.Dockerfile')"
  WWWROOT_DFS="$(collect_when_pattern '*.wwwroot.Dockerfile')"
fi

PROCESSED=' '"${SERVER_DFS}"' '"${STORAGE_DFS}"' '"${THIRD_PARTY_DFS}"' '"${TOOLCHAIN_DFS}"' '"${WWWROOT_DFS}"' '
REMAINING=''
_df_glob='docker/*Dockerfile'
[ -d 'docker' ] || _df_glob='*Dockerfile'
for dockerfile in ${_df_glob}; do
  case "${PROCESSED}" in
    *[[:space:]]"${dockerfile}"[[:space:]]*|'*Dockerfile'|'docker/*Dockerfile') ;;
    *)
      if [ -f "${dockerfile}" ]; then REMAINING="${REMAINING}${dockerfile}"' ' ; fi
      ;;
  esac
done

if [ "${VERBOSE}" -ge 3 ]; then
  printf 'server_dfs = %s\n' "${SERVER_DFS}"
  printf 'storage_dfs = %s\n' "${STORAGE_DFS}"
  printf 'third_party_dfs = %s\n' "${THIRD_PARTY_DFS}"
  printf 'toolchain_dfs = %s\n' "${TOOLCHAIN_DFS}"
  printf 'wwwroot_dfs = %s\n' "${WWWROOT_DFS}"
  printf 'remaining = %s\n' "${REMAINING}"
fi
NL='
'
# ## process_one_dockerfile
# Renders a single Dockerfile build invocation with directory prefix stripped from image tags.
process_one_dockerfile() {
  dockerfile="${1}"
  end="${2:-${NL}}"
  q="${3:-\'}"
  base_df="${dockerfile##*/}"
  base_df="${base_df##*\\}"
  IFS=. read -r tag name _ <<EOF
${base_df}
EOF
    tag=$(printf '%s' "${tag}" | tr -d '[:space:]')
    if [ "${name}" = 'Dockerfile' ]; then
      name=''
    elif [ "${tag}" = 'Dockerfile' ]; then
      name=''
      tag=''
    fi
    build_args_="${BUILD_ARGS}"
    if [ "${q}" = '"' ]; then
      build_args_="${BUILD_ARGS_DQ}";
      # shellcheck disable=SC1003
      dockerfile="$(printf '%s' "${dockerfile}" | tr '/' '\\')"
    fi
    printf 'docker build --file '"${q}"'%s'"${q}"' %s --tag '"${q}"'%s%s'"${q}"':'"${q}"'%s%s'"${q}"' .%s' "${dockerfile}" "${build_args_}" "${PREFIX}" "${name}" "${tag}" "${SUFFIX}" "${end}"
}

# ## section2name
# Converts a markdown or template section heading into a normalized identifier.
section2name() {
  case "${1}" in
    "${SERVER_DFS}") res='Servers' ;;
    "${STORAGE_DFS}") res='Storage' ;;
    "${THIRD_PARTY_DFS}") res='Third party' ;;
    "${TOOLCHAIN_DFS}") res='Toolchain(s)' ;;
    "${WWWROOT_DFS}") res='WWWROOT(s)' ;;
    "${REMAINING}"|*) res='rest' ;;
  esac
  export res;
}

DOCKER_BUILD_ARGS=${DOCKER_BUILD_ARGS:---progress=\'plain\' --no-cache}
BUILD_ARGS="$(printf '%s' "${DOCKER_BUILD_ARGS}")"
BUILD_ARGS_DQ="$(printf '%s' "${DOCKER_BUILD_ARGS}" | tr "'" '"')"

for section in "${TOOLCHAIN_DFS}" "${SERVER_DFS}" "${STORAGE_DFS}" "${THIRD_PARTY_DFS}" "${WWWROOT_DFS}" "${REMAINING}"; do
  section2name "${section}"
  # shellcheck disable=SC2059
  printf "${HEADER_TPL}" "${res}" | tee -a "${DOCKER_BUILDER}" "${DOCKER_BUILDER_PARALLEL}" >/dev/null
  # shellcheck disable=SC2059
  printf "${HEADER_CMD_TPL}" "${res}" | tee -a "${DOCKER_BUILDER_CMD}" "${DOCKER_BUILDER_PARALLEL_CMD}" >/dev/null
  for dockerfile in ${section}; do
    process_one_dockerfile "${dockerfile}" " &${NL}" "'" >> "${DOCKER_BUILDER_PARALLEL}"
    process_one_dockerfile "${dockerfile}" "${NL}" "'" >> "${DOCKER_BUILDER}"
    process_one_dockerfile "${dockerfile}" "${NL}" '"' >> "${DOCKER_BUILDER_CMD}"
    printf 'start "" /b ' >> "${DOCKER_BUILDER_PARALLEL_CMD}"
    process_one_dockerfile "${dockerfile}" " <NUL${NL}" '"' >> "${DOCKER_BUILDER_PARALLEL_CMD}"
  done
  printf 'wait\n\n' >> "${DOCKER_BUILDER_PARALLEL}"
  printf '\n' >> "${DOCKER_BUILDER}"
  printf '\n' | tee -a "${DOCKER_BUILDER_CMD}" "${DOCKER_BUILDER_PARALLEL_CMD}" >/dev/null
done

printf 'endlocal\nexit /b 0\n' | tee -a "${DOCKER_BUILDER_CMD}" "${DOCKER_BUILDER_PARALLEL_CMD}" >/dev/null

for _gen_cmd in "${DOCKER_BUILDER_CMD}" "${DOCKER_BUILDER_PARALLEL_CMD}"; do
  awk '{ sub(/\r$/, "", $0); printf "%s\r\n", $0 }' "${_gen_cmd}" > "${_gen_cmd}.tmp" && mv "${_gen_cmd}.tmp" "${_gen_cmd}"
done

if [ "${INPUT_DIRECTORY-}" ]; then
  cd -- "${previous_wd}"
fi
