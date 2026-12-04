#!/bin/sh
# ## Overview
# Structural auditor for synthesized Dockerfile and docker-compose.yml artifacts.
# ## Usage
# ./devtools/audit/docker_validation.sh <TARGET_FILE> [--mode <online|offline>] [--expect-official <csv>] [--expect-custom <csv>]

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
    if (return 0 2>/dev/null); then return 0; else exit 0; fi ;;
  *) printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2 ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

# ## show_validation_help
# Displays CLI usage instructions for the Docker and Compose structural validator.
show_validation_help() {
  cat << 'EOF_HELP'
Usage: docker_validation.sh <TARGET_FILE> [OPTIONS]

Options:
  --mode <online|offline>     Connectivity mode invariants to enforce (default: online)
  --expect-official <csv>     Assert listed Compose services use official `image:` without Dockerfile.<svc>
  --expect-custom <csv>       Assert listed Compose services build from existing `Dockerfile.<svc>`
  --type <dockerfile|compose> Override automatic file-type detection
  --help, -h                  Show this help text
EOF_HELP
}

TARGET_FILE=''
VAL_MODE='online'
EXPECT_OFFICIAL=''
EXPECT_CUSTOM=''
VAL_TYPE='auto'
ERRORS=0

# ## fail_val
# Emits a validation error message to stderr and increments ERRORS.
fail_val() {
  printf '[DOCKER VALIDATION FAIL] %s: %s\n' "$1" "$2" >&2
  ERRORS=$((ERRORS + 1))
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?')
      show_validation_help
      exit 0
      ;;
    --mode) VAL_MODE="${2:-online}"; shift 2 ;;
    --mode=*) VAL_MODE="${1#*=}"; shift ;;
    --expect-official) EXPECT_OFFICIAL="${2:-}"; shift 2 ;;
    --expect-official=*) EXPECT_OFFICIAL="${1#*=}"; shift ;;
    --expect-custom) EXPECT_CUSTOM="${2:-}"; shift 2 ;;
    --expect-custom=*) EXPECT_CUSTOM="${1#*=}"; shift ;;
    --type) VAL_TYPE="${2:-auto}"; shift 2 ;;
    --type=*) VAL_TYPE="${1#*=}"; shift ;;
    -*)
      printf 'Error: Unknown option %s\n' "$1" >&2
      exit 1
      ;;
    *)
      [ -z "$TARGET_FILE" ] && TARGET_FILE="$1"
      shift
      ;;
  esac
done

if [ -z "$TARGET_FILE" ] || [ ! -f "$TARGET_FILE" ]; then
  printf 'Error: Target Dockerfile or docker-compose.yml not found: %s\n' "${TARGET_FILE:-<empty>}" >&2
  exit 1
fi

if [ "$VAL_TYPE" = 'auto' ]; then
  _bn=$(basename -- "$TARGET_FILE")
  case "$_bn" in
    *.yml|*.yaml|*compose*) VAL_TYPE='compose' ;;
    *)
      if grep -Eq '^services:' "$TARGET_FILE" 2>/dev/null; then
        VAL_TYPE='compose'
      else
        VAL_TYPE='dockerfile'
      fi
      ;;
  esac
fi

# ## validate_dockerfile
# Validates structural, caching, checksum, and offline invariants on a single Dockerfile ($1).
validate_dockerfile() {
  _vdf="$1"
  _val_mode="$2"

  if ! grep -Eq '^FROM [A-Za-z0-9._/-]+' "$_vdf"; then
    fail_val "$_vdf" 'Missing valid FROM base image instruction.'
  fi
  if ! grep -Fq 'LIBSCRIPT_ROOT_DIR="/opt/libscript"' "$_vdf"; then
    fail_val "$_vdf" 'Missing ENV LIBSCRIPT_ROOT_DIR="/opt/libscript".'
  fi
  if ! grep -Fq 'LIBSCRIPT_CACHE_DIR="/opt/libscript_cache"' "$_vdf"; then
    fail_val "$_vdf" 'Missing ENV LIBSCRIPT_CACHE_DIR="/opt/libscript_cache".'
  fi
  if grep -Fq '/app/libscript.sh' "$_vdf"; then
    fail_val "$_vdf" 'Contains stale /app/libscript.sh path reference.'
  fi
  if grep -Fq 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855' "$_vdf"; then
    fail_val "$_vdf" 'Contains empty-file placeholder SHA-256 hash in ADD --checksum directive.'
  fi

  if grep -Fq '# LIBC_MISMATCH_ERROR:' "$_vdf"; then
    fail_val "$_vdf" 'Multi-stage Dockerfile contains incompatible musl/glibc runtime stages.'
  fi

  # Validate multi-stage COPY --from=<stage> libc ABI compatibility across stages
  _libc_err=$(awk '
    /^FROM / {
      img = $2
      lc = (tolower(img) ~ /alpine/) ? "musl" : "glibc"
      if (NF >= 4 && tolower($3) == "as") {
        stage_libc[$4] = lc
      } else {
        final_libc = lc
      }
    }
    /^COPY --from=/ {
      src = $2
      sub(/^--from=/, "", src)
      src_lc = (src in stage_libc) ? stage_libc[src] : ((tolower(src) ~ /alpine/) ? "musl" : "glibc")
      if (final_libc != "" && src_lc != final_libc) {
        printf "COPY --from=%s (%s) into %s stage", src, src_lc, final_libc
        exit
      }
    }
  ' "$_vdf")
  if [ -n "$_libc_err" ]; then
    fail_val "$_vdf" "Multi-stage libc ABI mismatch: ${_libc_err}."
  fi

  # Validate in-container distro package layer hygiene (cleaned caches / non-interactive)
  if grep -Eq '^RUN .*apt-get install' "$_vdf"; then
    if ! grep -Eq '^RUN .*apt-get install.*--no-install-recommends' "$_vdf"; then
      fail_val "$_vdf" 'Dockerfile apt-get install layer missing --no-install-recommends.'
    fi
    if ! grep -Fq '/var/lib/apt/lists/*' "$_vdf"; then
      fail_val "$_vdf" 'Dockerfile apt-get install layer missing rm -rf /var/lib/apt/lists/* cleanup.'
    fi
  fi
  if grep -Eq '^RUN .*apk add' "$_vdf" && ! grep -Eq '^RUN .*apk add.*--no-cache' "$_vdf"; then
    fail_val "$_vdf" 'Dockerfile apk add layer missing --no-cache.'
  fi
  if grep -Eq '^RUN .*dnf install' "$_vdf" && ! grep -Eq '^RUN .*dnf clean all' "$_vdf"; then
    fail_val "$_vdf" 'Dockerfile dnf install layer missing dnf clean all.'
  fi

  if [ "$_val_mode" = 'offline' ]; then
    if ! grep -Fq 'LIBSCRIPT_OFFLINE="1"' "$_vdf"; then
      fail_val "$_vdf" 'Offline Dockerfile missing ENV LIBSCRIPT_OFFLINE="1".'
    fi
    if ! grep -Fq 'COPY cache/ /opt/libscript_cache/' "$_vdf"; then
      fail_val "$_vdf" 'Offline Dockerfile missing COPY cache/ /opt/libscript_cache/.'
    fi
    if grep -Eq '^ADD (--checksum=[^ ]+ )?https?://' "$_vdf"; then
      fail_val "$_vdf" 'Offline Dockerfile must not contain remote HTTP/HTTPS ADD directives.'
    fi
    if grep -Eq '(^|[^A-Za-z0-9_-])(curl|wget|git clone)([^A-Za-z0-9_-]|$)' "$_vdf"; then
      fail_val "$_vdf" 'Offline Dockerfile must not invoke curl, wget, or git clone.'
    fi
  else
    _last_add_ln=$(awk '/^ADD / { ln = NR } END { print (ln + 0) }' "$_vdf")
    _first_copy_ln=$(awk '/^COPY / && $2 !~ /^--from=/ { print NR; exit }' "$_vdf")
    : "${_first_copy_ln:=0}"
    if [ "$_last_add_ln" -gt 0 ] && [ "$_first_copy_ln" -gt 0 ] && [ "$_last_add_ln" -ge "$_first_copy_ln" ]; then
      fail_val "$_vdf" "ADD directive on line ${_last_add_ln} appears after COPY on line ${_first_copy_ln} (breaks download layer caching)."
    fi
    if [ "$_last_add_ln" -gt 0 ] && ! grep -Fq 'chmod -R a+rX /opt/libscript_cache' "$_vdf"; then
      fail_val "$_vdf" 'Missing chmod -R a+rX /opt/libscript_cache readability fix after ADD layers.'
    fi
  fi

  if grep -Fq '/usr/local/bin/libscript-mega-entrypoint.sh' "$_vdf" && command -v shellcheck >/dev/null 2>&1; then
    _ep_tmp=$(mktemp "${TMPDIR:-/tmp}/ls_docker_val_ep.XXXXXX")
    awk -v sq="'" '
      /^RUN printf .* > \/usr\/local\/bin\/libscript-mega-entrypoint\.sh/ {
        s = $0
        sub("^RUN printf " sq "%s\\\\n" sq " ", "", s)
        sub(/ > \/usr\/local\/bin\/libscript-mega-entrypoint\.sh.*$/, "", s)
        pat = sq "([^" sq "]|" sq "\\\\" sq sq ")*" sq
        esc = sq "\\\\" sq sq
        while (match(s, pat)) {
          tok = substr(s, RSTART + 1, RLENGTH - 2)
          gsub(esc, sq, tok)
          print tok
          s = substr(s, RSTART + RLENGTH)
        }
      }
    ' "$_vdf" > "$_ep_tmp" 2>/dev/null || true
    if [ -s "$_ep_tmp" ] && ! shellcheck -s sh "$_ep_tmp" >/dev/null 2>&1; then
      fail_val "$_vdf" 'Generated mega-entrypoint script failed shellcheck -s sh validation.'
    fi
    rm -f "$_ep_tmp"
  fi
}

# ## validate_compose
# Validates docker-compose.yml sections, service references, official image reuse, and companion Dockerfiles.
validate_compose() {
  _vc_file="$1"
  _vc_mode="$2"
  _vc_dir=$(cd -- "$(dirname -- "$_vc_file")" && pwd)

  for _sec in 'services:' 'networks:' 'volumes:'; do
    if ! grep -Eq "^${_sec}" "$_vc_file"; then
      fail_val "$_vc_file" "Missing required top-level '${_sec}' block."
    fi
  done
  if grep -Fq '/app/libscript.sh' "$_vc_file"; then
    fail_val "$_vc_file" 'Contains stale /app/libscript.sh reference.'
  fi

  # Extract defined service names and check duplicates
  _svcs=$(awk '
    /^services:/ { in_s = 1; next }
    /^[A-Za-z0-9_-]+:/ { in_s = 0 }
    in_s && /^  [A-Za-z0-9_-]+:$/ {
      s = $1; sub(/:$/, "", s); print s
    }
  ' "$_vc_file")

  if [ -z "$_svcs" ]; then
    fail_val "$_vc_file" 'No services defined under services: block.'
  fi

  _dup_svcs=$(printf '%s\n' "$_svcs" | sort | uniq -d)
  if [ -n "$_dup_svcs" ]; then
    fail_val "$_vc_file" "Duplicate service keys detected: ${_dup_svcs}"
  fi

  # Validate every referenced dockerfile: exists and passes validate_dockerfile
  _df_list=$(awk '/^[[:space:]]+dockerfile:[[:space:]]*/ { print $2 }' "$_vc_file")
  for _df_rel in $_df_list; do
    _df_full="${_vc_dir}/${_df_rel}"
    if [ ! -f "$_df_full" ]; then
      fail_val "$_vc_file" "Referenced Dockerfile '${_df_rel}' does not exist at ${_df_full}."
    else
      validate_dockerfile "$_df_full" "$_vc_mode"
    fi
  done

  # Validate depends_on targets exist and have no self-dependency
  _dep_pairs=$(awk '
    /^services:/ { in_s = 1; next }
    /^[A-Za-z0-9_-]+:/ { in_s = 0 }
    in_s && /^  [A-Za-z0-9_-]+:$/ { cur = $1; sub(/:$/, "", cur); in_d = 0; next }
    in_s && /^    [A-Za-z0-9_-]+:/ {
      if ($1 == "depends_on:") { in_d = 1 } else { in_d = 0 }
      next
    }
    in_s && in_d && /^      [A-Za-z0-9_-]+:$/ {
      t = $1; sub(/:$/, "", t); print cur ":" t
    }
    in_s && in_d && /^      - [A-Za-z0-9_-]+$/ {
      print cur ":" $2
    }
  ' "$_vc_file")

  for _pair in $_dep_pairs; do
    _src="${_pair%%:*}"
    _dst="${_pair#*:}"
    if [ "$_src" = "$_dst" ]; then
      fail_val "$_vc_file" "Service '${_src}' declares self-dependency in depends_on."
    fi
    if ! printf '%s\n' "$_svcs" | grep -Fxq "$_dst"; then
      fail_val "$_vc_file" "Service '${_src}' depends_on undefined service '${_dst}'."
    fi
    if printf '%s\n' "$_dep_pairs" | grep -Fxq "${_dst}:${_src}"; then
      fail_val "$_vc_file" "Direct dependency cycle detected between '${_src}' and '${_dst}'."
    fi
  done

  if [ -n "$EXPECT_OFFICIAL" ]; then
    _old_ifs="$IFS"
    IFS=','
    for _eo in $EXPECT_OFFICIAL; do
      [ -n "$_eo" ] || continue
      if ! awk -v s="$_eo" '
        $0 == ("  " s ":") { f = 1; next }
        f && /^  [A-Za-z0-9_-]+:/ { f = 0 }
        f && /^    image:[[:space:]]+/ { found = 1 }
        END { exit(found ? 0 : 1) }
      ' "$_vc_file"; then
        fail_val "$_vc_file" "Expected service '${_eo}' to reuse an official 'image:' reference."
      fi
      if [ -f "${_vc_dir}/Dockerfile.${_eo}" ]; then
        fail_val "$_vc_file" "Redundant custom Dockerfile.${_eo} found despite official image reuse."
      fi
    done
    IFS="$_old_ifs"
  fi

  if [ -n "$EXPECT_CUSTOM" ]; then
    _old_ifs="$IFS"
    IFS=','
    for _ec in $EXPECT_CUSTOM; do
      [ -n "$_ec" ] || continue
      if [ ! -f "${_vc_dir}/Dockerfile.${_ec}" ]; then
        fail_val "$_vc_file" "Expected custom Dockerfile.${_ec} to exist in ${_vc_dir}."
      fi
    done
    IFS="$_old_ifs"
  fi

  if [ "$_vc_mode" = 'offline' ]; then
    if ! grep -Eq '^[[:space:]]+internal:[[:space:]]*true' "$_vc_file"; then
      fail_val "$_vc_file" 'Offline Compose file missing networks.*.internal: true isolation.'
    fi
  fi

  if command -v docker >/dev/null 2>&1; then
    if docker compose version >/dev/null 2>&1; then
      if ! (cd "$_vc_dir" && docker compose -f "$_vc_file" config >/dev/null 2>&1); then
        # Only fail if docker compose config failed due to YAML syntax rather than missing daemon socket
        _cfg_err=$(cd "$_vc_dir" && docker compose -f "$_vc_file" config 2>&1 || true)
        case "$_cfg_err" in
          *'Cannot connect'*|*'daemon'*|*'permission denied'*) ;;
          *) fail_val "$_vc_file" "docker compose config rejected YAML: ${_cfg_err}" ;;
        esac
      fi
    fi
  fi
}

if [ "$VAL_TYPE" = 'compose' ]; then
  validate_compose "$TARGET_FILE" "$VAL_MODE"
else
  validate_dockerfile "$TARGET_FILE" "$VAL_MODE"
fi

if [ "$ERRORS" -gt 0 ]; then
  printf '[FAIL] Docker validation failed with %d error(s) for %s.\n' "$ERRORS" "$TARGET_FILE" >&2
  exit 1
fi

printf '[PASS] Structural Docker/Compose validation passed for %s (%s mode).\n' "$TARGET_FILE" "$VAL_MODE"
exit 0
