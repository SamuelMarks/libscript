#!/bin/sh
# ## Overview
# Structural, XML, Bom, UDIF, mount, and ShellCheck validator for generated macOS `.pkg` and `.dmg`
# installers — the macOS counterpart to `devtools/audit/ice_validation.sh`.
#
# ## Usage
# ./devtools/audit/pkg_dmg_validation.sh <artifact.pkg|artifact.dmg> [--mode online|remote|offline] [--dmg-layout auto|pkg-suite|app-dragdrop] [--strict-offline-size]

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

# ## show_help
# Prints CLI options for .pkg and .dmg structural validation.
show_help() {
  printf '%s\n' "Usage: $(basename "$THIS_FILE") <artifact.pkg|artifact.dmg> [--mode online|remote|offline] [--dmg-layout auto|pkg-suite|app-dragdrop] [--strict-offline-size]"
  exit 0
}

TARGET_FILE=''
EXPECTED_MODE=''
EXPECTED_LAYOUT='auto'
STRICT_OFFLINE_SIZE=0
EXPECT_BREW_DEPS=''
FORBID_LIBSCRIPT_COMPS=''

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --mode|--variant) EXPECTED_MODE="$2"; shift 2 ;;
    --mode=*|--variant=*) EXPECTED_MODE="${1#*=}"; shift ;;
    --expect-brew-deps|--expect-distro-deps) EXPECT_BREW_DEPS="$2"; shift 2 ;;
    --expect-brew-deps=*|--expect-distro-deps=*) EXPECT_BREW_DEPS="${1#*=}"; shift ;;
    --forbid-libscript-comps) FORBID_LIBSCRIPT_COMPS="$2"; shift 2 ;;
    --forbid-libscript-comps=*) FORBID_LIBSCRIPT_COMPS="${1#*=}"; shift ;;
    --dmg-layout) EXPECTED_LAYOUT="$2"; shift 2 ;;
    --dmg-layout=*) EXPECTED_LAYOUT="${1#*=}"; shift ;;
    --strict-offline-size) STRICT_OFFLINE_SIZE=1; shift ;;
    *)
      if [ -z "$TARGET_FILE" ]; then
        TARGET_FILE="$1"
      fi
      shift
      ;;
  esac
done

if [ -z "$TARGET_FILE" ] || [ ! -f "$TARGET_FILE" ]; then
  printf '[FAIL] Artifact file not found: %s\n' "${TARGET_FILE:-<none>}" >&2
  exit 1
fi

# Source cross-OS archive env paths if installed in ~/.libscript
for _tc in bomutils xar libdmg-hfsplus; do
  if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/${_tc}/env.sh" ]; then
    _sv_this="$THIS_FILE"; _sv_dir="$SCRIPT_DIR"
    SCRIPT_NAME="${LIBSCRIPT_ROOT_DIR}/_lib/toolchains/${_tc}/env.sh"
    export SCRIPT_NAME
    # shellcheck disable=SC1090,SC1091
    . "$SCRIPT_NAME" >/dev/null 2>&1 || true
    unset SCRIPT_NAME || true
    THIS_FILE="$_sv_this"; SCRIPT_DIR="$_sv_dir"
  fi
done

# ## check_shell_script
# Validates that an extracted lifecycle or uninstaller script uses #!/bin/sh and passes ShellCheck.
check_shell_script() {
  _cs_path="$1"
  _cs_label="$2"
  _cs_head=$(head -n 1 "$_cs_path" 2>/dev/null || true)
  case "$_cs_head" in
    '#!/bin/sh'*) ;;
    *)
      printf '[FAIL] %s does not start with #!/bin/sh (got: %s)\n' "$_cs_label" "$_cs_head" >&2
      return 1
      ;;
  esac
  if command -v shellcheck >/dev/null 2>&1; then
    if ! shellcheck -s sh -S warning "$_cs_path"; then
      printf '[FAIL] ShellCheck reported warnings/errors in %s\n' "$_cs_label" >&2
      return 1
    fi
  fi
  return 0
}

# ## validate_subpkg_dir
# Validates PackageInfo XML, Bom table, and cpio-packed Scripts inside an expanded sub-package directory.
validate_subpkg_dir() {
  _sp_dir="$1"
  _sp_name="$2"
  _require_guards="$3"

  if [ ! -f "${_sp_dir}/PackageInfo" ]; then
    printf '[FAIL] Missing PackageInfo in %s\n' "$_sp_name" >&2
    return 1
  fi
  if command -v xmllint >/dev/null 2>&1; then
    xmllint --noout "${_sp_dir}/PackageInfo"
  fi

  if [ -f "${_sp_dir}/Bom" ]; then
    if command -v lsbom >/dev/null 2>&1; then
      _bom_count=$(lsbom -s "${_sp_dir}/Bom" | wc -l | tr -d ' ')
      if [ "${_bom_count:-0}" -lt 1 ]; then
        printf '[FAIL] Empty Bom table in %s\n' "$_sp_name" >&2
        return 1
      fi
    fi
  else
    printf '[FAIL] Missing Bom bill-of-materials in %s\n' "$_sp_name" >&2
    return 1
  fi

  if [ -d "${_sp_dir}/Scripts" ] || [ -f "${_sp_dir}/Scripts" ]; then
    if [ -d "${_sp_dir}/Scripts" ]; then
      _scr_ext="${_sp_dir}/Scripts"
    else
      _scr_ext="${_sp_dir}/_extracted_scripts"
      mkdir -p "$_scr_ext"
      if gzip -t "${_sp_dir}/Scripts" >/dev/null 2>&1; then
        (cd "$_scr_ext" && gzip -dc "${_sp_dir}/Scripts" | cpio -idm >/dev/null 2>&1) || true
      else
        (cd "$_scr_ext" && cpio -idm < "${_sp_dir}/Scripts" >/dev/null 2>&1) || true
      fi
    fi
    for _hook in preinstall postinstall; do
      if [ -f "${_scr_ext}/${_hook}" ]; then
        check_shell_script "${_scr_ext}/${_hook}" "${_sp_name}/${_hook}" || return 1
      fi
    done
    if [ "$_require_guards" -eq 1 ]; then
      if [ -f "${_scr_ext}/preinstall" ]; then
        if ! grep -q 'AGREE_ALL_LICENSES' "${_scr_ext}/preinstall"; then
          printf '[FAIL] %s/preinstall is missing unattended AGREE_ALL_LICENSES guard.\n' "$_sp_name" >&2
          return 1
        fi
      fi
      if [ -f "${_scr_ext}/postinstall" ]; then
        if ! grep -q '0600' "${_scr_ext}/postinstall" && ! grep -q 'REDACTED' "${_scr_ext}/postinstall"; then
          printf '[FAIL] %s/postinstall is missing 0600 log permission / credential scrubbing guard.\n' "$_sp_name" >&2
          return 1
        fi
      fi
    fi
  fi
  return 0
}

# ## validate_pkg_file
# Performs full XAR, XML, Bom, ShellCheck, Apple installer ChoiceChangesXML, and mode validation on a .pkg.
validate_pkg_file() {
  _pkg="$1"
  printf '[INFO] Validating macOS .pkg archive: %s\n' "$_pkg"

  _sz=$(wc -c < "$_pkg" | tr -d ' ')
  if [ "${_sz:-0}" -lt 512 ]; then
    printf '[FAIL] .pkg file is abnormally small (%s bytes): %s\n' "$_sz" "$_pkg" >&2
    return 1
  fi

  case "$EXPECTED_MODE" in
    remote)
      if [ "$_sz" -gt 2097152 ]; then
        printf '[FAIL] Online remote-streaming .pkg exceeds 2 MB thin-shell bound (%s bytes): %s\n' "$_sz" "$_pkg" >&2
        return 1
      fi
      ;;
    offline)
      if [ "$STRICT_OFFLINE_SIZE" -eq 1 ] && [ "$_sz" -lt 1048576 ]; then
        printf '[FAIL] Offline .pkg is smaller than 1 MB (%s bytes): %s\n' "$_sz" "$_pkg" >&2
        return 1
      fi
      ;;
  esac

  _magic=$(od -An -tx1 -N4 "$_pkg" 2>/dev/null | tr -d ' \n')
  if [ "$_magic" != '78617221' ]; then
    printf '[FAIL] Invalid .pkg magic header (expected xar! 78617221, got %s): %s\n' "$_magic" "$_pkg" >&2
    return 1
  fi

  _work=$(mktemp -d "${TMPDIR:-/tmp}/ls_val_pkg.XXXXXX")
  _exp="${_work}/expanded"
  if command -v xar >/dev/null 2>&1; then
    xar --dump-toc="${_work}/toc.xml" -f "$_pkg"
    if command -v xmllint >/dev/null 2>&1; then
      xmllint --noout "${_work}/toc.xml"
    fi
  fi

  if command -v pkgutil >/dev/null 2>&1; then
    pkgutil --expand-full "$_pkg" "$_exp"
  elif command -v xar >/dev/null 2>&1; then
    mkdir -p "$_exp"
    (cd "$_exp" && xar -xf "$_pkg")
  elif command -v 7z >/dev/null 2>&1; then
    mkdir -p "$_exp"
    7z x -y -o"$_exp" "$_pkg" >/dev/null
  else
    rm -rf "$_work"
    printf '[FAIL] Neither pkgutil, xar, nor 7z available to expand .pkg.\n' >&2
    return 1
  fi

  if [ -f "${_exp}/Distribution" ]; then
    if command -v xmllint >/dev/null 2>&1; then
      xmllint --noout "${_exp}/Distribution"
    fi
    if [ "$EXPECTED_MODE" = 'offline' ]; then
      for _req_sp in engine.pkg runtimes.pkg databases.pkg codebase.pkg; do
        if [ ! -d "${_exp}/${_req_sp}" ] && [ ! -f "${_exp}/${_req_sp}/PackageInfo" ]; then
          printf '[FAIL] Offline Product .pkg missing required subpackage %s\n' "$_req_sp" >&2
          rm -rf "$_work"
          return 1
        fi
      done
    elif [ "$EXPECTED_MODE" = 'remote' ]; then
      if ! grep -q 'https://' "${_exp}/Distribution"; then
        printf '[FAIL] Remote-streaming .pkg Distribution XML lacks https:// <pkg-ref> URLs.\n' >&2
        rm -rf "$_work"
        return 1
      fi
    fi

    set +f
    for _sub in "${_exp}"/*.pkg; do
      set -f
      [ -d "$_sub" ] || continue
      _sub_base=$(basename "$_sub")
      _req_g=0
      [ "$_sub_base" = 'engine.pkg' ] && _req_g=1
      if ! validate_subpkg_dir "$_sub" "$_sub_base" "$_req_g"; then
        rm -rf "$_work"
        return 1
      fi
    done
    set -f

    if command -v installer >/dev/null 2>&1 && [ "$(uname -s)" = 'Darwin' ] && [ "$EXPECTED_MODE" != 'remote' ]; then
      _choices_out="${_work}/show_choices.xml"
      installer -pkg "$_pkg" -target / -showChoicesXML > "$_choices_out"
      if command -v xmllint >/dev/null 2>&1; then
        xmllint --noout "$_choices_out" || { rm -rf "$_work"; return 1; }
      fi
    fi
  elif [ -f "${_exp}/PackageInfo" ]; then
    if ! validate_subpkg_dir "$_exp" "$(basename "$_pkg")" 0; then
      rm -rf "$_work"
      return 1
    fi
  else
    rm -rf "$_work"
    printf '[FAIL] Expanded .pkg contains neither Distribution nor PackageInfo: %s\n' "$_pkg" >&2
    return 1
  fi

  if [ "$EXPECTED_MODE" = 'distro' ] || [ -n "$EXPECT_BREW_DEPS" ]; then
    _pkg_parent=$(dirname -- "$_pkg")
    _bf_cand="${_pkg_parent}/Brewfile"
    if [ ! -f "$_bf_cand" ] && [ -f "${_pkg%.pkg}.Brewfile" ]; then
      _bf_cand="${_pkg%.pkg}.Brewfile"
    fi
    if [ ! -f "$_bf_cand" ] && [ -f "${_exp}/Resources/Brewfile" ]; then
      _bf_cand="${_exp}/Resources/Brewfile"
    fi
    if [ -n "$EXPECT_BREW_DEPS" ] && [ ! -f "$_bf_cand" ]; then
      printf '[FAIL] Distro-variant .pkg missing companion Brewfile alongside %s\n' "$_pkg" >&2
      rm -rf "$_work"
      return 1
    fi
    if [ -f "$_bf_cand" ]; then
      for _bd in $(printf '%s' "$EXPECT_BREW_DEPS" | tr ',' ' '); do
        [ -z "$_bd" ] && continue
        if ! grep -q "\"${_bd}\"" "$_bf_cand"; then
          printf '[FAIL] Brewfile (%s) missing expected formula "%s"\n' "$_bf_cand" "$_bd" >&2
          rm -rf "$_work"
          return 1
        fi
      done
    fi
    for _fc in $(printf '%s' "$FORBID_LIBSCRIPT_COMPS" | tr ',' ' '); do
      [ -z "$_fc" ] && continue
      if [ -d "${_exp}/${_fc}.pkg" ]; then
        printf '[FAIL] Distro-variant .pkg contains unintended standalone subpackage %s.pkg\n' "$_fc" >&2
        rm -rf "$_work"
        return 1
      fi
    done
  fi

  rm -rf "$_work"
  printf '[PASS] .pkg validation passed: %s\n' "$_pkg"
  return 0
}

# ## validate_dmg_file
# Validates UDIF koly trailer / ISO header, hdiutil verify/imageinfo, and mounted Finder contents.
validate_dmg_file() {
  _dmg="$1"
  printf '[INFO] Validating macOS .dmg disk image: %s\n' "$_dmg"

  _sz=$(wc -c < "$_dmg" | tr -d ' ')
  if [ "${_sz:-0}" -lt 1024 ]; then
    printf '[FAIL] .dmg file is abnormally small (%s bytes): %s\n' "$_sz" "$_dmg" >&2
    return 1
  fi
  if [ "$EXPECTED_MODE" = 'offline' ] && [ "$STRICT_OFFLINE_SIZE" -eq 1 ] && [ "$_sz" -lt 1048576 ]; then
    printf '[FAIL] Offline .dmg is smaller than 1 MB (%s bytes): %s\n' "$_sz" "$_dmg" >&2
    return 1
  fi

  # Check 512-byte UDIF EOF 'koly' trailer (6b6f6c79) or hybrid ISO9660 'CD001' marker
  _tail_off=$((_sz - 512))
  _koly=''
  if [ "$_tail_off" -ge 0 ]; then
    _koly=$(dd if="$_dmg" bs=1 skip="$_tail_off" count=4 2>/dev/null | od -An -tx1 | tr -d ' \n')
  fi
  if [ "$_koly" != '6b6f6c79' ]; then
    _iso_sig=$(dd if="$_dmg" bs=1 skip=32769 count=5 2>/dev/null || true)
    if [ "$_iso_sig" != 'CD001' ]; then
      printf '[FAIL] .dmg lacks both UDIF 512-byte EOF koly trailer (got %s) and ISO9660 header: %s\n' "$_koly" "$_dmg" >&2
      return 1
    fi
  fi

  if command -v hdiutil >/dev/null 2>&1 && [ "$(uname -s)" = 'Darwin' ]; then
    if [ "$_koly" = '6b6f6c79' ]; then
      hdiutil verify "$_dmg" >/dev/null
      hdiutil imageinfo "$_dmg" >/dev/null
    fi
    _mnt=$(mktemp -d "${TMPDIR:-/tmp}/ls_val_dmg_mnt.XXXXXX")
    # Mount read-only; pass 'Y' to stdin in case UDIF SLA license prompt is triggered
    printf 'Y\n' | hdiutil attach -readonly -nobrowse -noverify -mountpoint "$_mnt" "$_dmg" >/dev/null
    _rc=0

    if [ ! -f "${_mnt}/.VolumeIcon.icns" ]; then
      printf '[FAIL] Mounted .dmg missing .VolumeIcon.icns\n' >&2
      _rc=1
    fi
    if [ ! -f "${_mnt}/.background/dmg_background.png" ]; then
      printf '[FAIL] Mounted .dmg missing .background/dmg_background.png\n' >&2
      _rc=1
    fi
    if [ ! -L "${_mnt}/Applications" ] && [ ! -e "${_mnt}/Applications" ]; then
      printf '[FAIL] Mounted .dmg missing /Applications drop-link\n' >&2
      _rc=1
    fi

    _found_app=0
    set +f
    for _app in "${_mnt}"/*.app; do
      set -f
      if [ -d "$_app" ] && [ -f "${_app}/Contents/Info.plist" ]; then
        _found_app=1
        if command -v plutil >/dev/null 2>&1; then
          plutil -lint "${_app}/Contents/Info.plist" >/dev/null
        elif command -v xmllint >/dev/null 2>&1; then
          xmllint --noout "${_app}/Contents/Info.plist"
        fi
        if [ -f "${_app}/Contents/MacOS/launcher" ]; then
          check_shell_script "${_app}/Contents/MacOS/launcher" "$(basename "$_app")/Contents/MacOS/launcher" || _rc=1
        fi
      fi
    done
    set +f
    for _uninst in "${_mnt}"/Uninstall*.command; do
      set -f
      if [ -f "$_uninst" ]; then
        check_shell_script "$_uninst" "$(basename "$_uninst")" || _rc=1
      fi
    done
    _found_pkg=0
    set +f
    for _ipkg in "${_mnt}"/*.pkg; do
      set -f
      if [ -f "$_ipkg" ]; then
        _found_pkg=1
        validate_pkg_file "$_ipkg" || _rc=1
      fi
    done
    set -f

    if [ "$_found_app" -eq 0 ]; then
      printf '[FAIL] Mounted .dmg contains no valid .app bundle.\n' >&2
      _rc=1
    fi
    if [ "$EXPECTED_LAYOUT" = 'pkg-suite' ] && [ "$_found_pkg" -eq 0 ]; then
      printf '[FAIL] pkg-suite .dmg contains no Install*.pkg.\n' >&2
      _rc=1
    fi

    hdiutil detach "$_mnt" -force >/dev/null 2>&1 || true
    rmdir "$_mnt" 2>/dev/null || true
    if [ "$_rc" -ne 0 ]; then
      return 1
    fi
  elif command -v 7z >/dev/null 2>&1; then
    7z t "$_dmg" >/dev/null
  fi

  printf '[PASS] .dmg validation passed: %s\n' "$_dmg"
  return 0
}

case "$TARGET_FILE" in
  *.pkg) validate_pkg_file "$TARGET_FILE" ;;
  *.dmg) validate_dmg_file "$TARGET_FILE" ;;
  *)
    # Auto-detect by magic header
    _hdr=$(od -An -tx1 -N4 "$TARGET_FILE" 2>/dev/null | tr -d ' \n')
    if [ "$_hdr" = '78617221' ]; then
      validate_pkg_file "$TARGET_FILE"
    else
      validate_dmg_file "$TARGET_FILE"
    fi
    ;;
esac
