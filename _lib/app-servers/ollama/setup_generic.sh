#!/bin/sh
# ## Overview
# Generic setup module for ollama with reuse-else-create semantics.
# 
# ## Usage
# Execute this script to perform generic initialization steps for ollama.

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
export DIR="${SCRIPT_DIR}"

if [ -f "${LIBSCRIPT_ROOT_DIR}/env.sh" ]; then
  SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/env.sh'
  export SCRIPT_NAME
  # shellcheck disable=SC1090,SC1091
  . "${SCRIPT_NAME}"
fi

for LIB in "engine/common/pkg_mgr.sh" "engine/common/os_info.sh" "engine/common/versioning.sh" "engine/common/service_install.sh"; do
  if [ -f "${LIBSCRIPT_ROOT_DIR}/${LIB}" ]; then
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}"'/'"${LIB}"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "${SCRIPT_NAME}"
  fi
done
unset SCRIPT_NAME || true

OLLAMA_INSTALL_METHOD="$(libscript_resolve_install_method "OLLAMA")"
ACTION="${ACTION:-install}"
VERSION="${OLLAMA_VERSION:-latest}"

# ## find_existing_ollama
# Checks LIBSCRIPT_HOME, /usr/local/bin, /usr/bin, and system PATH for an existing ollama binary.
find_existing_ollama() {
  for _feo_cand in \
    "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/ollama/${VERSION}/bin/ollama" \
    "${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/ollama/default/bin/ollama" \
    "/usr/local/bin/ollama" \
    "/usr/bin/ollama" \
    "$(command -v ollama 2>/dev/null || true)"; do
    if [ -n "$_feo_cand" ] && [ -x "$_feo_cand" ] && "$_feo_cand" --version >/dev/null 2>&1; then
      printf '%s\n' "$_feo_cand"
      return 0
    fi
  done
  return 1
}

# ## resolve_exact_version
# Resolves semantic version aliases (such as 'latest' or 'lts') to a concrete release version.
resolve_exact_version() {
  if [ "${FORCE_REINSTALL:-0}" != "1" ] && find_existing_ollama >/dev/null 2>&1; then
    EXACT_VERSION="${VERSION:-latest}"
    return 0
  fi
  if [ "${VERSION:-}" = "latest" ] || [ "${VERSION:-}" = "lts" ] || [ "${VERSION:-}" = "stable" ]; then
    _latest=$("${LIBSCRIPT_ROOT_DIR}/libscript.sh" ls-remote ollama 2>/dev/null | tail -n 1)
    if [ -n "$_latest" ] && [ "$_latest" != "No versions found" ] && [ "$_latest" != "ls-remote not fully implemented natively yet." ]; then
      EXACT_VERSION="$_latest"
    else
      EXACT_VERSION="${VERSION:-latest}"
    fi
  else
    EXACT_VERSION="${VERSION:-latest}"
  fi
}

# ## ensure_ollama_systemd_unit
# Idempotently registers /etc/systemd/system/ollama.service when ollama is installed as a native binary on a systemd system and no unit file exists yet.
ensure_ollama_systemd_unit() {
  if [ "$(libscript_detect_init_system 2>/dev/null || printf 'fallback')" != "systemd" ]; then
    return 0
  fi
  if [ -f "/etc/systemd/system/ollama.service" ] || [ -f "/lib/systemd/system/ollama.service" ]; then
    return 0
  fi
  _eos_bin=$(find_existing_ollama 2>/dev/null || true)
  [ -n "$_eos_bin" ] || return 0
  _eos_user="${SERVICE_USER:-root}"
  if id ollama >/dev/null 2>&1; then
    _eos_user='ollama'
  fi
  libscript_install_service "ollama" "${_eos_bin} serve" "/" "Ollama Service" "" "$_eos_user" || true
  return 0
}

# ## configure_cpu_amx_and_verify_gemma
# Exports GGML_BACKEND_AMX=0 and OLLAMA_LLM_LIBRARY=cpu_avx2 on CPU-only hosts, ensures systemd unit exists, applies service overrides if running, and verifies that gemma:2b has its authentic gemma family/digest (re-pulling if previously aliased to llama3.2:1b).
configure_cpu_amx_and_verify_gemma() {
  export GGML_BACKEND_AMX="${GGML_BACKEND_AMX:-0}"
  if ! command -v nvidia-smi >/dev/null 2>&1; then
    export OLLAMA_LLM_LIBRARY="${OLLAMA_LLM_LIBRARY:-cpu_avx2}"
    export OLLAMA_NUM_GPU="${OLLAMA_NUM_GPU:-0}"
  fi
  ensure_ollama_systemd_unit
  if [ -x "${SCRIPT_DIR}/service.sh" ] && { [ -f "/etc/systemd/system/ollama.service" ] || [ -f "/lib/systemd/system/ollama.service" ] || [ -f "/etc/systemd/system/libscript_ollama.service" ]; }; then
    "${SCRIPT_DIR}/service.sh" configure >/dev/null 2>&1 || true
  fi
  if command -v ollama >/dev/null 2>&1 && [ "${LIBSCRIPT_MOCK_SYSTEMD:-0}" != "1" ] && [ "${LIBSCRIPT_DRY_RUN:-0}" != "1" ]; then
    _cavg_url="${OLLAMA_HOST:-http://127.0.0.1:11434}"
    case "$_cavg_url" in
      http://*|https://*) ;;
      *) _cavg_url="http://${_cavg_url}" ;;
    esac
    _cavg_url="${_cavg_url%/}"
    _cavg_url="${_cavg_url%/v1}"
    _cavg_url="${_cavg_url%/}"
    export OLLAMA_HOST="$_cavg_url"
    _cavg_gemma_id=$(ollama list 2>/dev/null | awk '$1 == "gemma:2b" {print $2}' || true)
    if [ -n "$_cavg_gemma_id" ]; then
      _cavg_llama_id=$(ollama list 2>/dev/null | awk '$1 == "llama3.2:1b" {print $2}' || true)
      _cavg_repull=0
      if [ -n "$_cavg_llama_id" ] && [ "$_cavg_gemma_id" = "$_cavg_llama_id" ]; then
        _cavg_repull=1
      fi
      if [ "$_cavg_repull" -eq 0 ] && command -v curl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
        _cavg_tags=$(curl -sS --connect-timeout 3 --max-time 5 "${_cavg_url%/}/api/tags" 2>/dev/null || true)
        if [ -n "$_cavg_tags" ]; then
          _cavg_fam=$(printf '%s\n' "$_cavg_tags" | jq -r '.models[]? | select(.name == "gemma:2b") | .details.family // empty' 2>/dev/null | head -n 1 || true)
          if [ -n "$_cavg_fam" ] && [ "$_cavg_fam" != "gemma" ]; then
            _cavg_repull=1
          fi
        fi
      fi
      if [ "$_cavg_repull" -eq 1 ]; then
        log_warn "[OLLAMA] Restoring authentic 'gemma:2b' weights after detecting alias..."
        ollama rm "gemma:2b" 2>/dev/null || true
        ollama pull "gemma:2b" || true
      fi
    fi
  fi
}

case "$ACTION" in
  ls)
    libscript_handle_generic_action "ollama" "$ACTION" "$VERSION" "${OLLAMA_INSTALL_METHOD}"
    ;;
  ls-remote)
    if [ -n "${OLLAMA_RELEASES_URL:-}" ]; then
      libscript_fetch_stdout "${OLLAMA_RELEASES_URL}" | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+' | libscript_sort_versions | uniq || printf '%s\n' "No versions found"
    else
      _ol_latest=$(libscript_resolve_github_latest "ollama/ollama" "v0.21.0" 2>/dev/null || printf 'v0.21.0')
      printf '%s\n' "$_ol_latest"
    fi
    exit 0
    ;;
  use)
    libscript_handle_generic_action "ollama" "$ACTION" "$VERSION" "${OLLAMA_INSTALL_METHOD}"
    ;;
  download)
    if [ "$OLLAMA_INSTALL_METHOD" = "libscript_native" ]; then
      if [ "${FORCE_REINSTALL:-0}" != "1" ] && find_existing_ollama >/dev/null 2>&1; then
        log_info '[REUSE] ollama is already installed; skipping download.'
        exit 0
      fi
      log_info "Downloading ollama ${VERSION} to ${DOWNLOAD_DIR:-/tmp/libscript_downloads}/ollama..."
      mkdir -p "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/ollama"
      if [ -n "${OLLAMA_DOWNLOAD_URL:-}" ]; then
        libscript_download "${OLLAMA_DOWNLOAD_URL:-}" "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/ollama/ollama-${VERSION}.tar.gz"
      else
        log_warn "OLLAMA_DOWNLOAD_URL is not defined for ollama ${VERSION}."
      fi
    fi
    exit 0
    ;;
  install)
    if [ "${FORCE_REINSTALL:-0}" != "1" ] && _existing_ol=$(find_existing_ollama 2>/dev/null); then
      resolve_exact_version
      TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/ollama/${EXACT_VERSION}"
      mkdir -p "${TARGET_DIR}/bin"
      if [ "$_existing_ol" != "${TARGET_DIR}/bin/ollama" ]; then
        ln -sf "$_existing_ol" "${TARGET_DIR}/bin/ollama" 2>/dev/null || true
      fi
      libscript_symlink_alias "ollama" "$VERSION" "${EXACT_VERSION}"
      libscript_symlink_alias "ollama" "default" "${EXACT_VERSION}"
      configure_cpu_amx_and_verify_gemma
      log_info "[REUSE] ollama (${VERSION}) already installed at ${_existing_ol}."
      exit 0
    fi
    if [ "$OLLAMA_INSTALL_METHOD" = "system" ] || [ -f /etc/alpine-release ]; then
      if libscript_depends "ollama" 2>/dev/null; then
        if command -v ollama >/dev/null 2>&1; then
          resolve_exact_version
          TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/ollama/${EXACT_VERSION}"
          mkdir -p "${TARGET_DIR}/bin"
          ln -sf "$(command -v ollama)" "${TARGET_DIR}/bin/ollama"
          libscript_symlink_alias "ollama" "$VERSION" "${EXACT_VERSION}"
          libscript_symlink_alias "ollama" "default" "${EXACT_VERSION}"
          configure_cpu_amx_and_verify_gemma
          exit 0
        fi
      fi
      log_info 'System package manager does not have ollama. Falling back to native...'
      OLLAMA_INSTALL_METHOD='libscript_native'
    fi
    # libscript_native implementation
    resolve_exact_version
    TARGET_DIR="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}/ollama/${EXACT_VERSION}"
    if [ ! -x "${TARGET_DIR}/bin/ollama" ]; then
      log_info "Installing ollama ${VERSION} natively to ${TARGET_DIR}..."
      mkdir -p "${TARGET_DIR}/bin"
      if (set +f; set -- "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/ollama/"*"${VERSION}"*; [ -f "${1:-}" ]); then
        log_info 'Extracting from cache...'
        cache_file=$(find "${DOWNLOAD_DIR:-/tmp/libscript_downloads}/ollama/" -maxdepth 1 -type f -name "*${VERSION}*" 2>/dev/null | head -n 1 || true)
        if [ -n "$cache_file" ]; then
          if case "$cache_file" in *.tar.gz|*.tgz) true;; *) false;; esac; then
            tar -xzf "$cache_file" -C "${TARGET_DIR}" --strip-components=1 || true
          elif case "$cache_file" in *.zip) true;; *) false;; esac; then
            unzip -q -o "$cache_file" -d "${TARGET_DIR}" || true
          else
            cp "$cache_file" "${TARGET_DIR}/bin/ollama" || true
            chmod +x "${TARGET_DIR}/bin/ollama" || true
          fi
        fi
      else
        if [ -n "${OLLAMA_DOWNLOAD_URL:-}" ]; then
          TEMP_FILE=$(mktemp)
          libscript_download "${OLLAMA_DOWNLOAD_URL:-}" "${TEMP_FILE}"
          if case "${OLLAMA_DOWNLOAD_URL:-}" in *.tar.gz|*.tgz) true;; *) false;; esac; then
            tar -xzf "${TEMP_FILE}" -C "${TARGET_DIR}" --strip-components=1 || true
          elif case "${OLLAMA_DOWNLOAD_URL:-}" in *.zip) true;; *) false;; esac; then
            unzip -q -o "${TEMP_FILE}" -d "${TARGET_DIR}" || true
          else
            cp "${TEMP_FILE}" "${TARGET_DIR}/bin/ollama" || true
            chmod +x "${TARGET_DIR}/bin/ollama" || true
          fi
          rm -f "${TEMP_FILE}"
        else
          log_info "No download URL provided for ollama ${VERSION}. Attempting fallback to Github..."
          libscript_depends 'curl' 'tar'
          TEMP_FILE=$(mktemp)
          OS_ARCH="${ARCH:-}"
          _actual_version="${EXACT_VERSION}"
          if [ "${_actual_version}" = "latest" ] || [ "${_actual_version}" = "" ]; then
            _actual_version=$(libscript_resolve_github_latest "ollama/ollama" "v0.21.0")
          fi
          case "$_actual_version" in
            v*) ;;
            *) _actual_version="v${_actual_version}" ;;
          esac
          if [ "$OS_ARCH" = "aarch64" ]; then
            DL_URL="https://github.com/ollama/ollama/releases/download/${_actual_version}/ollama-linux-arm64.tgz"
            DL_URL_ZST="https://github.com/ollama/ollama/releases/download/${_actual_version}/ollama-linux-arm64.tar.zst"
          else
            DL_URL="https://github.com/ollama/ollama/releases/download/${_actual_version}/ollama-linux-amd64.tgz"
            DL_URL_ZST="https://github.com/ollama/ollama/releases/download/${_actual_version}/ollama-linux-amd64.tar.zst"
          fi
          _ol_dl_ok=0
          _ol_is_zst=0
          if libscript_download "$DL_URL" "$TEMP_FILE" 2>/dev/null; then
            _ol_dl_ok=1
          elif libscript_download "$DL_URL_ZST" "$TEMP_FILE" 2>/dev/null; then
            _ol_dl_ok=1
            _ol_is_zst=1
          fi
          if [ "$_ol_dl_ok" -eq 1 ]; then
            if [ "$_ol_is_zst" -eq 1 ]; then
              if ! command -v zstd >/dev/null 2>&1; then
                libscript_depends "zstd" 2>/dev/null || true
              fi
              tar --zstd -xf "$TEMP_FILE" -C "${TARGET_DIR}" bin/ollama 2>/dev/null || tar --zstd -xf "$TEMP_FILE" -C "${TARGET_DIR}" 2>/dev/null || (zstd -dc "$TEMP_FILE" | tar -xf - -C "${TARGET_DIR}") || true
            else
              tar -xzf "$TEMP_FILE" -C "${TARGET_DIR}" bin/ollama 2>/dev/null || tar -xzf "$TEMP_FILE" -C "${TARGET_DIR}" || true
            fi
            chmod +x "${TARGET_DIR}/bin/ollama" 2>/dev/null || true
            if [ -f "/etc/alpine-release" ] && [ -x "${TARGET_DIR}/bin/ollama" ] && ! "${TARGET_DIR}/bin/ollama" --version >/dev/null 2>&1; then
              libscript_depends gcompat gcc musl-dev libstdc++ >/dev/null 2>&1 || true
              priv mkdir -p /usr/local/lib
              _shim_src=$(mktemp)
              cat << 'CSRC' > "$_shim_src"
int __res_init(void) { return 0; }
int res_init(void) { return 0; }
int __res_search(const char *dname, int class, int type, unsigned char *answer, int anslen) { return -1; }
int backtrace(void **buffer, int size) { return 0; }
char **backtrace_symbols(void *const *buffer, int size) { return (char **)0; }
void backtrace_symbols_fd(void *const *buffer, int size, int fd) {}
int __register_atfork(void (*prepare)(void), void (*parent)(void), void (*child)(void), void *dso_handle) { return 0; }
const char *gnu_get_libc_version(void) { return "2.38"; }
CSRC
              priv gcc -shared -fPIC -x c "$_shim_src" -o /usr/local/lib/libollama_shim.so 2>/dev/null || true
              rm -f "$_shim_src"
              if [ -f "/usr/local/lib/libollama_shim.so" ]; then
                mv "${TARGET_DIR}/bin/ollama" "${TARGET_DIR}/bin/ollama.bin"
                cat << 'SHIM' > "${TARGET_DIR}/bin/ollama"
#!/bin/sh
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
_shim_dir=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
export LD_PRELOAD="/usr/local/lib/libollama_shim.so:/lib/libgcompat.so.0:${LD_PRELOAD:-}"
exec "${_shim_dir}/ollama.bin" "$@"
SHIM
                chmod +x "${TARGET_DIR}/bin/ollama"
              fi
            fi
          fi
          rm -f "${TEMP_FILE}"
        fi
      fi
    else
      log_info "ollama ${VERSION} is already installed."
    fi
    libscript_symlink_alias "ollama" "$VERSION" "${EXACT_VERSION}"
    libscript_symlink_alias "ollama" "default" "${EXACT_VERSION}"
    configure_cpu_amx_and_verify_gemma
    ;;
  start|stop|restart|status|health|logs|up|down|configure|override-env|ensure-models|prune-models)
    export GGML_BACKEND_AMX="${GGML_BACKEND_AMX:-0}"
    if ! command -v nvidia-smi >/dev/null 2>&1; then
      export OLLAMA_LLM_LIBRARY="${OLLAMA_LLM_LIBRARY:-cpu_avx2}"
      export OLLAMA_NUM_GPU="${OLLAMA_NUM_GPU:-0}"
    fi
    if [ -x "${SCRIPT_DIR}/service.sh" ]; then
      "${SCRIPT_DIR}/service.sh" "$ACTION" "$@"
      exit $?
    fi
    libscript_handle_generic_action "ollama" "$ACTION" "$VERSION" "${OLLAMA_INSTALL_METHOD}" "" "" "" "$@"
    ;;
  install-service|uninstall-service|uninstall)
    libscript_handle_generic_action "ollama" "$ACTION" "$VERSION" "${OLLAMA_INSTALL_METHOD}" "" "" "" "$@"
    ;;
esac
