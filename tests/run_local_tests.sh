#!/bin/sh
# ## Overview
# Runs local tests using Vagrant across all toolchains, languages, and databases
# to verify libscript installation and testing on isolated Vagrant VMs.
#
# ## Usage
# Results are written to the tests_tmp directory.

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
THIS_DIR="${SCRIPT_DIR}"
REPO_ROOT="${LIBSCRIPT_ROOT_DIR}"
set +f

OS_TARGET='alpine-3.24'
TARGETS=""
REUSE_VM=""
COMPONENT_VERSION="${COMPONENT_VERSION:-latest}"
PKG_MGR="${PKG_MGR:-${LIBSCRIPT_PKG_MGR:-}}"
INSTALL_METHOD="${INSTALL_METHOD:-${LIBSCRIPT_GLOBAL_INSTALL_METHOD:-}}"
TOOLCHAIN="${TOOLCHAIN:-${LIBSCRIPT_BUILD_TOOLCHAIN:-}}"
SNAPSHOT_NAME="${SNAPSHOT_NAME:-vanilla}"
IDEMPOTENCY_RUNS="${IDEMPOTENCY_RUNS:-2}"
BOOT_ONLY=0

# First pass to capture OS_TARGET and handle help
while [ $# -gt 0 ]; do
    case "$1" in
        --help|-h|/?)
            echo "Usage: $(basename "$THIS_FILE") [TARGETS...|all] [--os OS_NAME] [--version VER] [--pkg-mgr PM] [--install-method METHOD] [--toolchain TC] [--snapshot NAME] [--idempotency-runs N] [--reuse-vm]"
            echo ""
            echo 'Runs local tests using Vagrant across specified categories or individual targets'
            echo 'to verify libscript installation, testing, and 2x idempotency.'
            echo ""
            echo 'Arguments:'
            echo '  TARGETS...             Categories, components, or component@version (e.g., postgres@16.2).'
            echo '  all                    Run tests across all categories in the _lib directory.'
            echo '  --os, --target-os OS   The OS environment from vagrant/ (default: alpine-3.24).'
            echo '  --component, --components COMP  Target component(s) to test.'
            echo '  --version VER          Component version to install/test (default: latest).'
            echo '  --pkg-mgr PM           Package manager override (apt-get, apk, dnf, brew, winget, choco, nix, etc.).'
            echo '  --install-method METH  Install method override (libscript_native, system, from-source, nix, etc.).'
            echo '  --from-source          Build component from source.'
            echo '  --toolchain TC         Compiler toolchain for source builds (default, gcc, clang, tcc, edgcpp).'
            echo '  --snapshot NAME        Vagrant snapshot name to restore before each target (default: vanilla).'
            echo '  --idempotency-runs N   Number of consecutive install+test passes per component (default: 2).'
            echo '  --reuse-vm, --fast     Reuse a running VM and restore snapshot per target.'
            echo '  --help, -h, /?         Show this help message.'
            echo ""
            echo 'Results are written to the tests_tmp directory.'
            exit 0
            ;;
        --os|--target-os)
            OS_TARGET="$2"
            shift 2
            ;;
        --os=*|--target-os=*)
            OS_TARGET="${1#*=}"
            shift
            ;;
        --component|--components)
            TARGETS="$TARGETS $(printf '%s' "$2" | tr ',' ' ')"
            shift 2
            ;;
        --component=*|--components=*)
            TARGETS="$TARGETS $(printf '%s' "${1#*=}" | tr ',' ' ')"
            shift
            ;;
        --version|--component-version)
            COMPONENT_VERSION="$2"
            shift 2
            ;;
        --version=*|--component-version=*)
            COMPONENT_VERSION="${1#*=}"
            shift
            ;;
        --pkg-mgr|--package-manager)
            PKG_MGR="$2"
            shift 2
            ;;
        --pkg-mgr=*|--package-manager=*)
            PKG_MGR="${1#*=}"
            shift
            ;;
        --install-method)
            INSTALL_METHOD="$2"
            shift 2
            ;;
        --install-method=*)
            INSTALL_METHOD="${1#*=}"
            shift
            ;;
        --from-source)
            INSTALL_METHOD='from-source'
            shift
            ;;
        --toolchain)
            TOOLCHAIN="$2"
            shift 2
            ;;
        --toolchain=*)
            TOOLCHAIN="${1#*=}"
            shift
            ;;
        --snapshot|--snapshot-name)
            SNAPSHOT_NAME="$2"
            shift 2
            ;;
        --snapshot=*|--snapshot-name=*)
            SNAPSHOT_NAME="${1#*=}"
            shift
            ;;
        --idempotency-runs)
            IDEMPOTENCY_RUNS="$2"
            shift 2
            ;;
        --idempotency-runs=*)
            IDEMPOTENCY_RUNS="${1#*=}"
            shift
            ;;
        --reuse-vm|--fast)
            REUSE_VM=1
            shift
            ;;
        --boot-only)
            BOOT_ONLY=1
            REUSE_VM=1
            shift
            ;;
        *)
            TARGETS="$TARGETS $1"
            shift
            ;;
    esac
done

if [ -n "$PKG_MGR" ] && [ -z "$INSTALL_METHOD" ]; then
    case "$PKG_MGR" in
        nix|guix|spack|vcpkg|conan|brew|winget|choco|scoop) INSTALL_METHOD="$PKG_MGR" ;;
        *) INSTALL_METHOD='system' ;;
    esac
fi

if [ -z "$(echo "$TARGETS" | tr -d ' ')" ]; then
    TARGETS="databases caches languages toolchains"
fi

if [ ! -d "$REPO_ROOT/vagrant/$OS_TARGET" ]; then
    echo "Error: Vagrant environment '$OS_TARGET' not found in $REPO_ROOT/vagrant/"
    exit 1
fi

TESTS_TMP_DIR="$REPO_ROOT/tests_tmp"
mkdir -p "$TESTS_TMP_DIR"

EXPANDED_TARGETS=""
for raw_arg in $TARGETS; do
    arg="$raw_arg"
    case "$arg" in
        *@*)
            [ "$COMPONENT_VERSION" = "latest" ] && COMPONENT_VERSION="${arg##*@}"
            arg="${arg%@*}"
            ;;
        *:*)
            [ "$COMPONENT_VERSION" = "latest" ] && COMPONENT_VERSION="${arg##*:}"
            arg="${arg%:*}"
            ;;
    esac
    case "$arg" in
        */*)
            arg="${arg##*/}"
            ;;
    esac
    if [ "$arg" = "all" ]; then
        for cat_dir in "$REPO_ROOT"/_lib/*; do
            if [ -d "$cat_dir" ] && [ "$(basename "$cat_dir")" != "_common" ]; then
                for dir in "$cat_dir"/*; do
                    [ -d "$dir" ] && EXPANDED_TARGETS="$EXPANDED_TARGETS $(basename "$dir")"
                done
            fi
        done
    elif [ -d "$REPO_ROOT/_lib/$arg" ]; then
        for dir in "$REPO_ROOT/_lib/$arg"/*; do
            [ -d "$dir" ] && EXPANDED_TARGETS="$EXPANDED_TARGETS $(basename "$dir")"
        done
    elif [ -d "$REPO_ROOT/workloads/constellations/$arg" ] || [ -d "$REPO_ROOT/infrastructure/clusters/$arg" ]; then
        EXPANDED_TARGETS="$EXPANDED_TARGETS $arg"
    elif [ -d "$REPO_ROOT/workloads/payloads/$arg" ]; then
        for dir in "$REPO_ROOT/workloads/payloads/$arg"/*; do
            [ -d "$dir" ] && EXPANDED_TARGETS="$EXPANDED_TARGETS $(basename "$dir")"
        done
    else
        found=0
        for cat_dir in "$REPO_ROOT"/_lib/* "$REPO_ROOT"/workloads/constellations "$REPO_ROOT"/infrastructure/clusters "$REPO_ROOT"/workloads/payloads/*; do
            if [ -d "$cat_dir/$arg" ]; then
                EXPANDED_TARGETS="$EXPANDED_TARGETS $arg"
                found=1
                break
            fi
        done
        if [ $found -eq 0 ]; then
            echo "Warning: Target '$arg' not found."
        fi
    fi
done

UNIQUE_TARGETS=$(echo "$EXPANDED_TARGETS" | tr ' ' '\n' | grep -v '^$' | sort -u | tr '\n' ' ')
OS_ID=$(echo "$OS_TARGET" | cut -d'-' -f1)
OS_FAMILY=""
case "$OS_ID" in
    alpine) OS_TAG="linux.alpine"; OS_FAMILY="linux" ;;
    debian) OS_TAG="linux.debian"; OS_FAMILY="linux" ;;
    rhel|almalinux|centos|fedora|rocky|rockylinux) OS_TAG="linux.rhel"; OS_FAMILY="linux" ;;
    freebsd|bsd) OS_TAG="freebsd"; OS_FAMILY="bsd" ;;
    windows) OS_TAG="windows"; OS_FAMILY="windows" ;;
    msdos*|freedos*) OS_TAG='msdos'; OS_FAMILY='dos' ;;
    omnios|sunos|solaris|illumos) OS_TAG="sunos"; OS_FAMILY="sunos" ;;
    macos*|darwin*) OS_TAG="darwin"; OS_FAMILY="darwin" ;;
    *) OS_TAG="$OS_ID"; OS_FAMILY="" ;;
esac

if [ "$OS_FAMILY" = "dos" ]; then
    BENTO_DIR="${BENTO_DIR:-$REPO_ROOT/../bento}"
    if [ -d "$BENTO_DIR/lib" ]; then
        BENTO_DIR=$(cd -- "$BENTO_DIR" && pwd)
        export BENTO_DIR
        case ":${RUBYLIB:-}:" in
            *":${BENTO_DIR}/lib:"*) ;;
            *) RUBYLIB="${BENTO_DIR}/lib${RUBYLIB:+:${RUBYLIB}}"; export RUBYLIB ;;
        esac
    fi
fi

if [ "$REUSE_VM" = "1" ]; then
    echo "=== Ensuring $OS_TARGET Vagrant VM is running ==="
    cd "$REPO_ROOT/vagrant/$OS_TARGET"
    if ! vagrant status 2>&1 | grep -q "running"; then
        echo "Starting $OS_TARGET Vagrant VM..."
        vagrant up --no-provision
        if [ "$OS_ID" = "debian" ] || [ "$OS_ID" = "ubuntu" ]; then
            vagrant ssh --no-tty -c "sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq && sudo DEBIAN_FRONTEND=noninteractive apt-get install -qq -y apt-utils curl jq rsync" >/dev/null 2>&1 || true
        elif [ "$OS_ID" = "rhel" ] || [ "$OS_ID" = "almalinux" ] || [ "$OS_ID" = "centos" ] || [ "$OS_ID" = "fedora" ] || [ "$OS_ID" = "rocky" ] || [ "$OS_ID" = "rockylinux" ]; then
            vagrant ssh --no-tty -c "sudo dnf install -y -q curl jq rsync findutils which" >/dev/null 2>&1 || true
        elif [ "$OS_ID" = "omnios" ] || [ "$OS_ID" = "sunos" ] || [ "$OS_ID" = "solaris" ] || [ "$OS_ID" = "illumos" ]; then
            vagrant ssh --no-tty -c "sudo pkg install --accept network/rsync developer/versioning/git" >/dev/null 2>&1 || true
        fi
    fi
    if [ "$OS_FAMILY" != "dos" ]; then
        echo "=== Syncing LibScript repository to $OS_TARGET ==="
        vagrant rsync
    fi
    if [ "$BOOT_ONLY" = "1" ]; then
        echo "Boot-only check succeeded for $OS_TARGET."
        exit 0
    fi
fi

TARGET_ARCH=""
if [ "$OS_FAMILY" = "dos" ]; then
    TARGET_ARCH='dos32'
elif [ "$OS_ID" = "windows" ]; then
    TARGET_ARCH=$(cd "$REPO_ROOT/vagrant/$OS_TARGET" && vagrant ssh --no-tty -c "powershell -Command \"\$env:PROCESSOR_ARCHITECTURE\"" 2>/dev/null | tr -d '\r\n' | tr '[:upper:]' '[:lower:]' || echo "amd64")
else
    TARGET_ARCH=$(cd "$REPO_ROOT/vagrant/$OS_TARGET" && vagrant ssh --no-tty -c "uname -m" 2>/dev/null | tr -d '\r\n' || echo "x86_64")
fi

for target in $UNIQUE_TARGETS; do
    MANIFEST_PATH=""
    if [ -d "$REPO_ROOT/_lib" ]; then
        MANIFEST_PATH=$(find "$REPO_ROOT/_lib" -maxdepth 3 -type d -name "$target" -exec echo "{}/manifest.json" \; 2>/dev/null | head -n 1)
    fi
    if [ -z "$MANIFEST_PATH" ] && [ -d "$REPO_ROOT/workloads/constellations/$target" ]; then
        MANIFEST_PATH="$REPO_ROOT/workloads/constellations/$target/topology.json"
    fi
    if [ -z "$MANIFEST_PATH" ] && [ -d "$REPO_ROOT/infrastructure/clusters/$target" ]; then
        MANIFEST_PATH="$REPO_ROOT/infrastructure/clusters/$target/topology.json"
    fi
    if [ -z "$MANIFEST_PATH" ] && [ -d "$REPO_ROOT/workloads/payloads" ]; then
        MANIFEST_PATH=$(find "$REPO_ROOT/workloads/payloads" -maxdepth 3 -type d -name "$target" -exec echo "{}/payload.json" \; 2>/dev/null | head -n 1)
    fi
    if [ -f "$MANIFEST_PATH" ]; then
        SUPPORTED=$(awk -v os="$OS_ID" -v family="$OS_FAMILY" -v arch="$TARGET_ARCH" '
        BEGIN { in_bl=0; in_wl=0; has_wl=0; wl_match=0; in_abl=0; in_awl=0; has_awl=0; awl_match=0; result="yes" }
        /"os_blacklist"\s*:/ {
            in_bl=1; in_wl=0; in_abl=0; in_awl=0
            if ($0 ~ "\"" os "\"" || (family != "" && $0 ~ "\"" family "\"")) { result="no"; exit }
            if ($0 ~ /\]/) { in_bl=0 }
            next
        }
        /"os_whitelist"\s*:/ {
            in_wl=1; in_bl=0; in_abl=0; in_awl=0; has_wl=1
            if ($0 ~ "\"" os "\"" || $0 ~ "\"all\"" || (family != "" && $0 ~ "\"" family "\"")) { wl_match=1 }
            if ($0 ~ /\]/) { in_wl=0 }
            next
        }
        /"arch_blacklist"\s*:/ {
            in_abl=1; in_bl=0; in_wl=0; in_awl=0
            if (arch != "" && ($0 ~ "\"" arch "\"" || (arch == "aarch64" && $0 ~ "\"arm64\"") || (arch == "arm64" && $0 ~ "\"aarch64\"") || (arch == "x86_64" && $0 ~ "\"amd64\"") || (arch == "amd64" && $0 ~ "\"x86_64\""))) { result="no"; exit }
            if ($0 ~ /\]/) { in_abl=0 }
            next
        }
        /"arch_whitelist"\s*:/ {
            in_awl=1; in_bl=0; in_wl=0; in_abl=0; has_awl=1
            if ($0 ~ "\"all\"" || (arch != "" && ($0 ~ "\"" arch "\"" || (arch == "aarch64" && $0 ~ "\"arm64\"") || (arch == "arm64" && $0 ~ "\"aarch64\"") || (arch == "x86_64" && $0 ~ "\"amd64\"") || (arch == "amd64" && $0 ~ "\"x86_64\"")))) { awl_match=1 }
            if ($0 ~ /\]/) { in_awl=0 }
            next
        }
        in_bl {
            if ($0 ~ "\"" os "\"" || (family != "" && $0 ~ "\"" family "\"")) { result="no"; exit }
            if ($0 ~ /\]/) { in_bl=0 }
        }
        in_wl {
            if ($0 ~ "\"" os "\"" || $0 ~ "\"all\"" || (family != "" && $0 ~ "\"" family "\"")) { wl_match=1 }
            if ($0 ~ /\]/) { in_wl=0 }
        }
        in_abl {
            if (arch != "" && ($0 ~ "\"" arch "\"" || (arch == "aarch64" && $0 ~ "\"arm64\"") || (arch == "arm64" && $0 ~ "\"aarch64\"") || (arch == "x86_64" && $0 ~ "\"amd64\"") || (arch == "amd64" && $0 ~ "\"x86_64\""))) { result="no"; exit }
            if ($0 ~ /\]/) { in_abl=0 }
        }
        in_awl {
            if ($0 ~ "\"all\"" || (arch != "" && ($0 ~ "\"" arch "\"" || (arch == "aarch64" && $0 ~ "\"arm64\"") || (arch == "arm64" && $0 ~ "\"aarch64\"") || (arch == "x86_64" && $0 ~ "\"amd64\"") || (arch == "amd64" && $0 ~ "\"x86_64\"")))) { awl_match=1 }
            if ($0 ~ /\]/) { in_awl=0 }
        }
        END {
            if (result == "yes" && has_wl && !wl_match) { result="no" }
            if (result == "yes" && has_awl && !awl_match) { result="no" }
            print result
        }
        ' "$MANIFEST_PATH")
        if [ "$SUPPORTED" = "no" ]; then
            echo "Skipping $target (not supported on $OS_ID / $TARGET_ARCH)"
            continue
        fi
    fi
    echo '============================================================'
    echo "Running test for $target (version=$COMPONENT_VERSION, pkg_mgr=${PKG_MGR:-auto}, method=${INSTALL_METHOD:-auto}, runs=$IDEMPOTENCY_RUNS) on $OS_TARGET..."
    echo '============================================================'
    
    stdout_file="$TESTS_TMP_DIR/$target.$OS_TAG.stdout"
    stderr_file="$TESTS_TMP_DIR/$target.$OS_TAG.stderr"
    success_file="$TESTS_TMP_DIR/$target.$OS_TAG.success"
    failure_file="$TESTS_TMP_DIR/$target.$OS_TAG.failure"
    idemp_file="$TESTS_TMP_DIR/$target.idempotent.success"
    
    rm -f "$success_file" "$failure_file"

    if [ "$REUSE_VM" = "1" ]; then
        cd "$REPO_ROOT/vagrant/$OS_TARGET"
        if [ -n "$SNAPSHOT_NAME" ]; then
            vagrant snapshot restore "$SNAPSHOT_NAME" >/dev/null 2>&1 || true
        fi
        _env_overrides="LIBSCRIPT_ROOT_DIR=/opt/repos/libscript"
        [ -n "$PKG_MGR" ] && _env_overrides="$_env_overrides LIBSCRIPT_PKG_MGR='$PKG_MGR'"
        [ -n "$INSTALL_METHOD" ] && _env_overrides="$_env_overrides LIBSCRIPT_GLOBAL_INSTALL_METHOD='$INSTALL_METHOD'"
        [ -n "$TOOLCHAIN" ] && _env_overrides="$_env_overrides LIBSCRIPT_BUILD_TOOLCHAIN='$TOOLCHAIN'"
        _cli_overrides=""
        [ -n "$PKG_MGR" ] && _cli_overrides="$_cli_overrides --pkg-mgr='$PKG_MGR'"
        [ "$INSTALL_METHOD" = "from-source" ] && _cli_overrides="$_cli_overrides --from-source"
        [ -n "$TOOLCHAIN" ] && _cli_overrides="$_cli_overrides --toolchain='$TOOLCHAIN'"

        if [ "$OS_FAMILY" = "dos" ]; then
            _dos_stage_dir="$REPO_ROOT/vagrant/$OS_TARGET/LIBSCRIP"
            _dos_verify_bat="$REPO_ROOT/vagrant/$OS_TARGET/DOSVERF.BAT"
            rm -rf "$_dos_stage_dir" "$_dos_verify_bat"
            _dos_ok=1
            _pass_idx=0
            while [ "$_pass_idx" -lt "${IDEMPOTENCY_RUNS:-2}" ]; do
                _pass_idx=$((_pass_idx + 1))
                if ! env LIBSCRIPT_TARGET_OS='msdos' LIBSCRIPT_DOS_83='1' LIBSCRIPT_HOME="$_dos_stage_dir" \
                    "$REPO_ROOT/libscript.sh" install "$target" "$COMPONENT_VERSION" >> "$stdout_file" 2>> "$stderr_file"; then
                    _dos_ok=0
                    break
                fi
            done
            if [ "$_dos_ok" -eq 1 ]; then
                printf '@ECHO OFF\r\nVER\r\nDIR D:\\LIBSCRIP\r\nECHO [PASS] DOS_COMPONENT_VERIFIED %s\r\n' "$target" > "$_dos_verify_bat"
                if ! vagrant ssh -c 'D:\DOSVERF.BAT' >> "$stdout_file" 2>> "$stderr_file"; then
                    _dos_ok=0
                fi
            fi
            rm -rf "$_dos_stage_dir" "$_dos_verify_bat"
            if [ "$_dos_ok" -eq 1 ]; then
                echo 'Success' > "$success_file"
                [ "${IDEMPOTENCY_RUNS:-1}" -ge 2 ] 2>/dev/null && echo 'Success' > "$idemp_file"
                echo "[OK] $target ($COMPONENT_VERSION)"
            else
                echo 'Failure' > "$failure_file"
                echo "[FAILED] $target ($COMPONENT_VERSION)"
            fi
        elif [ "$OS_ID" = "windows" ]; then
            # shellcheck disable=SC2016
            test_cmd='Set-Location C:\libscript; cmd.exe /c "C:\libscript\libscript.cmd install '$target' '$COMPONENT_VERSION'" ; $iExit = $LASTEXITCODE; cmd.exe /c "C:\libscript\libscript.cmd test '$target'" ; $tExit = $LASTEXITCODE; if ($tExit -ne 0) { exit $tExit } elseif ($iExit -ne 0) { exit $iExit }'
            if [ "${IDEMPOTENCY_RUNS:-1}" -ge 2 ] 2>/dev/null; then
                test_cmd="$test_cmd ; $test_cmd"
            fi
            if vagrant ssh --no-tty -c "$test_cmd" > "$stdout_file" 2> "$stderr_file"; then
                echo "Success" > "$success_file"
                [ "${IDEMPOTENCY_RUNS:-1}" -ge 2 ] 2>/dev/null && echo "Success" > "$idemp_file"
                echo "[OK] $target ($COMPONENT_VERSION)"
            else
                echo "Failure" > "$failure_file"
                echo "[FAILED] $target ($COMPONENT_VERSION)"
            fi
            cleanup_cmd="cd C:\libscript; & C:\libscript\libscript.cmd uninstall $target *>&1 | Out-Null; Remove-Item -Recurse -Force \"\$env:USERPROFILE\.libscript\\$target\" -ErrorAction SilentlyContinue"
            vagrant ssh --no-tty -c "powershell -Command \"$cleanup_cmd\"" >/dev/null 2>&1 || true
        else
            single_pass="_t300=''; _t120=''; if command -v timeout >/dev/null 2>&1; then _t300='timeout 300'; _t120='timeout 120'; fi; \$_t300 /opt/repos/libscript/libscript.sh install $target $COMPONENT_VERSION $_cli_overrides && \$_t120 /opt/repos/libscript/libscript.sh test $target"
            test_cmd="export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a $_env_overrides; $single_pass"
            if [ "${IDEMPOTENCY_RUNS:-1}" -ge 2 ] 2>/dev/null; then
                test_cmd="export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a $_env_overrides; $single_pass && $single_pass"
            fi
            if vagrant ssh --no-tty -c "$test_cmd" > "$stdout_file" 2> "$stderr_file"; then
                echo "Success" > "$success_file"
                [ "${IDEMPOTENCY_RUNS:-1}" -ge 2 ] 2>/dev/null && echo "Success" > "$idemp_file"
                echo "[OK] $target ($COMPONENT_VERSION)"
            else
                echo "Failure" > "$failure_file"
                echo "[FAILED] $target ($COMPONENT_VERSION)"
            fi
            cleanup_cmd="export LIBSCRIPT_ROOT_DIR=/opt/repos/libscript; /opt/repos/libscript/libscript.sh uninstall $target >/dev/null 2>&1 || true; rm -rf \"\$HOME/.libscript/$target\" \"\${TMPDIR:-/tmp}/libscript_pkg_mgr_lock\" 2>/dev/null || true"
            vagrant ssh --no-tty -c "$cleanup_cmd" >/dev/null 2>&1 || true
        fi
    else
        export LIBSCRIPT_TEST_TARGET="$target"
        export LIBSCRIPT_REPO_ROOT="$REPO_ROOT"
        
        # Create an isolated environment for this run
        RUN_DIR="$TESTS_TMP_DIR/runs/$target-$OS_TARGET"
        mkdir -p "$RUN_DIR"
        cp "$REPO_ROOT/vagrant/$OS_TARGET/Vagrantfile" "$RUN_DIR/Vagrantfile"
        cd "$RUN_DIR"
        
        # Ensure clean state (in case of previous aborted runs in this dir)
        vagrant destroy -f >/dev/null 2>&1 || true
        sleep 2
        
        if vagrant up > "$stdout_file" 2> "$stderr_file"; then
            echo "Success" > "$success_file"
            echo "[OK] $target"
        else
            echo "Failure" > "$failure_file"
            echo "[FAILED] $target"
        fi

        vagrant destroy -f >/dev/null 2>&1 || true
        sleep 2
    fi
    
    if [ -x "$THIS_DIR/update_results.sh" ]; then
        "$THIS_DIR/update_results.sh" || true
    fi
done

echo "All tests complete. Results are in $TESTS_TMP_DIR."
