#!/bin/sh
# ## Overview
# Structural, binary header, DEP-5/`%license`, multi-stream `datahash`, and ShellCheck validator
# for generated Linux `.deb`, `.rpm`, and `.apk` packages — the Linux counterpart to
# `devtools/audit/ice_validation.sh` (Windows `.msi`) and `devtools/audit/pkg_dmg_validation.sh` (macOS `.pkg`/`.dmg`).
#
# ## Usage
# ./devtools/audit/linux_pkg_validation.sh <artifact.deb|artifact.rpm|artifact.apk> [--mode online|remote|offline] [--require-guards] [--strict-offline-size]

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

# ## show_help
# Prints CLI options for Linux .deb, .rpm, and .apk structural validation.
show_help() {
  printf '%s\n' "Usage: $(basename "$THIS_FILE") <artifact.deb|artifact.rpm|artifact.apk> [--mode online|remote|offline] [--require-guards] [--strict-offline-size]"
  exit 0
}

TARGET_FILE=''
EXPECTED_MODE=''
REQUIRE_GUARDS=0
STRICT_OFFLINE_SIZE=0
EXPECT_DISTRO_DEPS=''
FORBID_LIBSCRIPT_COMPS=''

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --mode|--variant) EXPECTED_MODE="$2"; shift 2 ;;
    --mode=*|--variant=*) EXPECTED_MODE="${1#*=}"; shift ;;
    --expect-distro-deps) EXPECT_DISTRO_DEPS="$2"; shift 2 ;;
    --expect-distro-deps=*) EXPECT_DISTRO_DEPS="${1#*=}"; shift ;;
    --forbid-libscript-comps) FORBID_LIBSCRIPT_COMPS="$2"; shift 2 ;;
    --forbid-libscript-comps=*) FORBID_LIBSCRIPT_COMPS="${1#*=}"; shift ;;
    --require-guards) REQUIRE_GUARDS=1; shift ;;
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
  printf '[FAIL] Linux package artifact not found: %s\n' "${TARGET_FILE:-<none>}" >&2
  exit 1
fi

PACKER_BIN_DIR=$("${LIBSCRIPT_ROOT_DIR}/synthesis/linux/ensure_packers.sh")
DEB_PACK="${PACKER_BIN_DIR}/ls-deb-pack"
RPM_PACK="${PACKER_BIN_DIR}/ls-rpm-pack"
APK_PACK="${PACKER_BIN_DIR}/ls-apk-pack"

# ## check_shell_script
# Validates that an extracted maintainer/lifecycle script uses #!/bin/sh and passes ShellCheck.
check_shell_script() {
  _cs_path="$1"
  _cs_label="$2"
  [ -f "$_cs_path" ] || return 0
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

# ## check_offline_split_siblings
# Verifies that 4-way air-gapped subpackages (engine, runtimes, databases, codebase) exist alongside $1.
check_offline_split_siblings() {
  _cos_file="$1"
  _cos_ext="$2"
  _cos_dir=$(dirname -- "$_cos_file")
  for _part in engine runtimes databases codebase; do
    _found_part=0
    set +f
    for _cand in "${_cos_dir}"/*-"${_part}"_*."${_cos_ext}" "${_cos_dir}"/*-"${_part}"-[0-9]*."${_cos_ext}" "${_cos_dir}"/pool/*/*-"${_part}"_*."${_cos_ext}" "${_cos_dir}"/Packages/*-"${_part}"-[0-9]*."${_cos_ext}" "${_cos_dir}"/main/*/*-"${_part}"-[0-9]*."${_cos_ext}"; do
      if [ -f "$_cand" ]; then
        _found_part=1
        break
      fi
    done
    set -f
    if [ "$_found_part" -eq 0 ]; then
      printf '[FAIL] Offline %s suite missing required 4-way split subpackage *-%s in %s\n' "$_cos_ext" "$_part" "$_cos_dir" >&2
      return 1
    fi
  done
  return 0
}

# ## validate_deb_file
# Performs ar header, control stanza, DEP-5 copyright, ShellCheck, and mode validation on a .deb package.
validate_deb_file() {
  _deb="$1"
  printf '[INFO] Validating Debian .deb binary package: %s\n' "$_deb"

  _sz=$(wc -c < "$_deb" | tr -d ' ')
  if [ "${_sz:-0}" -lt 120 ]; then
    printf '[FAIL] .deb file is abnormally small (%s bytes): %s\n' "$_sz" "$_deb" >&2
    return 1
  fi
  if [ "$EXPECTED_MODE" = 'remote' ] && [ "$_sz" -gt 2097152 ]; then
    printf '[FAIL] Online remote-repo .deb exceeds 2 MB thin-shell bound (%s bytes): %s\n' "$_sz" "$_deb" >&2
    return 1
  fi
  if [ "$EXPECTED_MODE" = 'offline' ]; then
    check_offline_split_siblings "$_deb" 'deb' || return 1
    if [ "$STRICT_OFFLINE_SIZE" -eq 1 ] && [ "$_sz" -lt 1048576 ]; then
      printf '[FAIL] Strict offline size check failed (%s bytes < 1 MB): %s\n' "$_sz" "$_deb" >&2
      return 1
    fi
  fi

  _magic=$(dd if="$_deb" bs=1 count=8 2>/dev/null | od -An -tx1 | tr -d ' \n')
  if [ "$_magic" != '213c617263683e0a' ]; then
    printf '[FAIL] Invalid .deb magic header (expected !<arch>\\n 213c617263683e0a, got %s): %s\n' "$_magic" "$_deb" >&2
    return 1
  fi

  _insp=$("$DEB_PACK" --inspect "$_deb")
  case "$_insp" in
    *'DEBIAN_BINARY=2.0'*) ;;
    *)
      printf '[FAIL] ls-deb-pack --inspect missing DEBIAN_BINARY=2.0 on %s\n' "$_deb" >&2
      return 1
      ;;
  esac

  _work=$(mktemp -d "${TMPDIR:-/tmp}/ls_val_deb.XXXXXX")
  mkdir -p "${_work}/ar" "${_work}/ctrl" "${_work}/data"
  if ! "$DEB_PACK" --extract "$_deb" "${_work}/ar"; then
    rm -rf "$_work"
    return 1
  fi

  set +f
  for _ct in "${_work}/ar"/control.tar*; do
    [ -f "$_ct" ] && tar -xf "$_ct" -C "${_work}/ctrl"
  done
  for _dt in "${_work}/ar"/data.tar*; do
    [ -f "$_dt" ] && tar -xf "$_dt" -C "${_work}/data"
  done
  set -f

  if [ ! -f "${_work}/ctrl/control" ]; then
    printf '[FAIL] Extracted .deb missing DEBIAN/control: %s\n' "$_deb" >&2
    rm -rf "$_work"
    return 1
  fi
  for _req_f in 'Package:' 'Version:' 'Architecture:' 'Maintainer:' 'Description:'; do
    if ! grep -q "^${_req_f}" "${_work}/ctrl/control"; then
      printf '[FAIL] .deb control missing required field %s in %s\n' "$_req_f" "$_deb" >&2
      rm -rf "$_work"
      return 1
    fi
  done

  for _hk in preinst postinst prerm postrm config; do
    if [ -f "${_work}/ctrl/${_hk}" ]; then
      if ! check_shell_script "${_work}/ctrl/${_hk}" "$(basename -- "$_deb")/DEBIAN/${_hk}"; then
        rm -rf "$_work"
        return 1
      fi
    fi
  done

  set +f
  for _cp in "${_work}/data"/usr/share/doc/*/copyright; do
    if [ -f "$_cp" ]; then
      if ! grep -q 'copyright-format/1.0' "$_cp"; then
        printf '[FAIL] Debian copyright file is not DEP-5 machine-readable in %s\n' "$_deb" >&2
        set -f
        rm -rf "$_work"
        return 1
      fi
    fi
  done
  set -f

  if [ "$REQUIRE_GUARDS" -eq 1 ]; then
    if [ ! -f "${_work}/ctrl/preinst" ] || ! grep -q 'AGREE_ALL_LICENSES' "${_work}/ctrl/preinst"; then
      printf '[FAIL] .deb preinst missing AGREE_ALL_LICENSES guard: %s\n' "$_deb" >&2
      rm -rf "$_work"
      return 1
    fi
    if [ ! -f "${_work}/ctrl/postinst" ] || { ! grep -q '0600' "${_work}/ctrl/postinst" && ! grep -q 'REDACTED' "${_work}/ctrl/postinst"; }; then
      printf '[FAIL] .deb postinst missing 0600 log / credential scrubbing guard: %s\n' "$_deb" >&2
      rm -rf "$_work"
      return 1
    fi
  fi

  if [ "$EXPECTED_MODE" = 'remote' ]; then
    set +f
    _has_list=0
    for _lst in "${_work}/data"/etc/apt/sources.list.d/*.list; do
      [ -f "$_lst" ] && _has_list=1
    done
    set -f
    if [ "$_has_list" -eq 0 ]; then
      printf '[FAIL] Remote-repo .deb missing /etc/apt/sources.list.d/*.list: %s\n' "$_deb" >&2
      rm -rf "$_work"
      return 1
    fi
  fi

  if [ "$EXPECTED_MODE" = 'distro' ] || [ -n "$EXPECT_DISTRO_DEPS" ]; then
    if ! grep -q '^Depends:' "${_work}/ctrl/control"; then
      printf '[FAIL] Distro-variant .deb missing Depends: field in DEBIAN/control: %s\n' "$_deb" >&2
      rm -rf "$_work"
      return 1
    fi
    _deb_deps_line=$(grep '^Depends:' "${_work}/ctrl/control" || true)
    for _ed in $(printf '%s' "$EXPECT_DISTRO_DEPS" | tr ',' ' '); do
      [ -z "$_ed" ] && continue
      case "$_deb_deps_line" in
        *"$_ed"*) ;;
        *)
          printf '[FAIL] Distro-variant .deb Depends (%s) missing expected package %s: %s\n' "$_deb_deps_line" "$_ed" "$_deb" >&2
          rm -rf "$_work"
          return 1
          ;;
      esac
    done
    for _fc in $(printf '%s' "$FORBID_LIBSCRIPT_COMPS" | tr ',' ' '); do
      [ -z "$_fc" ] && continue
      if [ -d "${_work}/data/opt/libscript/${_fc}" ]; then
        printf '[FAIL] Distro-variant .deb contains unintended /opt/libscript/%s payload: %s\n' "$_fc" "$_deb" >&2
        rm -rf "$_work"
        return 1
      fi
    done
  fi

  rm -rf "$_work"
  printf '[PASS] .deb validation passed: %s\n' "$_deb"
  return 0
}

# ## validate_rpm_file
# Performs RPM v4 Lead/Signature/Metadata header, CPIO payload, %license, and ShellCheck validation on an .rpm.
validate_rpm_file() {
  _rpm="$1"
  printf '[INFO] Validating RPM v4 .rpm binary package: %s\n' "$_rpm"

  _sz=$(wc -c < "$_rpm" | tr -d ' ')
  if [ "${_sz:-0}" -lt 256 ]; then
    printf '[FAIL] .rpm file is abnormally small (%s bytes): %s\n' "$_sz" "$_rpm" >&2
    return 1
  fi
  if [ "$EXPECTED_MODE" = 'remote' ] && [ "$_sz" -gt 2097152 ]; then
    printf '[FAIL] Online remote-repo .rpm exceeds 2 MB thin-shell bound (%s bytes): %s\n' "$_sz" "$_rpm" >&2
    return 1
  fi
  if [ "$EXPECTED_MODE" = 'offline' ]; then
    check_offline_split_siblings "$_rpm" 'rpm' || return 1
  fi

  _magic=$(dd if="$_rpm" bs=1 count=4 2>/dev/null | od -An -tx1 | tr -d ' \n')
  if [ "$_magic" != 'edabeedb' ]; then
    printf '[FAIL] Invalid .rpm Lead magic header (expected edabeedb, got %s): %s\n' "$_magic" "$_rpm" >&2
    return 1
  fi

  _insp=$("$RPM_PACK" --inspect "$_rpm")
  for _rk in 'NAME=' 'VERSION=' 'RELEASE=' 'ARCH=' 'LICENSE=' 'SHA256='; do
    if ! printf '%s\n' "$_insp" | grep -q "^${_rk}..*"; then
      printf '[FAIL] RPM metadata header missing non-empty %s in %s\n' "$_rk" "$_rpm" >&2
      return 1
    fi
  done

  _work=$(mktemp -d "${TMPDIR:-/tmp}/ls_val_rpm.XXXXXX")
  mkdir -p "${_work}/scripts" "${_work}/data"
  if ! "$RPM_PACK" --extract-scripts "$_rpm" "${_work}/scripts"; then
    rm -rf "$_work"
    return 1
  fi

  for _rs in prein postin preun postun; do
    if [ -f "${_work}/scripts/${_rs}" ]; then
      if ! check_shell_script "${_work}/scripts/${_rs}" "$(basename -- "$_rpm")/%${_rs}"; then
        rm -rf "$_work"
        return 1
      fi
    fi
  done

  if ! "$RPM_PACK" --extract-payload "$_rpm" "${_work}/payload.cpio.gz"; then
    rm -rf "$_work"
    return 1
  fi
  if gzip -t "${_work}/payload.cpio.gz" >/dev/null 2>&1; then
    gzip -dc "${_work}/payload.cpio.gz" > "${_work}/payload.cpio"
    if ! "$RPM_PACK" --unpack-cpio "${_work}/payload.cpio" "${_work}/data"; then
      rm -rf "$_work"
      return 1
    fi
  elif command -v bsdtar >/dev/null 2>&1; then
    bsdtar -xf "${_work}/payload.cpio.gz" -C "${_work}/data"
  fi

  if [ "$REQUIRE_GUARDS" -eq 1 ]; then
    if [ ! -f "${_work}/scripts/prein" ] || ! grep -q 'AGREE_ALL_LICENSES' "${_work}/scripts/prein"; then
      printf '[FAIL] .rpm %%pre missing AGREE_ALL_LICENSES guard: %s\n' "$_rpm" >&2
      rm -rf "$_work"
      return 1
    fi
    if [ ! -f "${_work}/scripts/postin" ] || { ! grep -q '0600' "${_work}/scripts/postin" && ! grep -q 'REDACTED' "${_work}/scripts/postin"; }; then
      printf '[FAIL] .rpm %%post missing 0600 log / credential scrubbing guard: %s\n' "$_rpm" >&2
      rm -rf "$_work"
      return 1
    fi
    set +f
    _has_lic=0
    for _lf in "${_work}/data"/usr/share/licenses/*/LICENSE; do
      [ -f "$_lf" ] && _has_lic=1
    done
    set -f
    if [ "$_has_lic" -eq 0 ]; then
      printf '[FAIL] .rpm payload missing /usr/share/licenses/*/LICENSE: %s\n' "$_rpm" >&2
      rm -rf "$_work"
      return 1
    fi
  fi

  if [ "$EXPECTED_MODE" = 'remote' ]; then
    set +f
    _has_repo=0
    for _rp in "${_work}/data"/etc/yum.repos.d/*.repo; do
      [ -f "$_rp" ] && _has_repo=1
    done
    set -f
    if [ "$_has_repo" -eq 0 ]; then
      printf '[FAIL] Remote-repo .rpm missing /etc/yum.repos.d/*.repo: %s\n' "$_rpm" >&2
      rm -rf "$_work"
      return 1
    fi
  fi

  if [ "$EXPECTED_MODE" = 'distro' ] || [ -n "$EXPECT_DISTRO_DEPS" ]; then
    for _ed in $(printf '%s' "$EXPECT_DISTRO_DEPS" | tr ',' ' '); do
      [ -z "$_ed" ] && continue
      if ! printf '%s\n' "$_insp" | grep -q "REQUIRES=.*${_ed}"; then
        printf '[FAIL] Distro-variant .rpm REQUIRES header missing expected package %s: %s\n' "$_ed" "$_rpm" >&2
        rm -rf "$_work"
        return 1
      fi
    done
    for _fc in $(printf '%s' "$FORBID_LIBSCRIPT_COMPS" | tr ',' ' '); do
      [ -z "$_fc" ] && continue
      if [ -d "${_work}/data/opt/libscript/${_fc}" ]; then
        printf '[FAIL] Distro-variant .rpm contains unintended /opt/libscript/%s payload: %s\n' "$_fc" "$_rpm" >&2
        rm -rf "$_work"
        return 1
      fi
    done
  fi

  rm -rf "$_work"
  printf '[PASS] .rpm validation passed: %s\n' "$_rpm"
  return 0
}

# ## validate_apk_file
# Performs multi-stream APKv2 gzip boundary, SHA-256 datahash, .PKGINFO, and ShellCheck validation on an .apk.
validate_apk_file() {
  _apk="$1"
  printf '[INFO] Validating Alpine APKv2 .apk binary package: %s\n' "$_apk"

  _sz=$(wc -c < "$_apk" | tr -d ' ')
  if [ "${_sz:-0}" -lt 128 ]; then
    printf '[FAIL] .apk file is abnormally small (%s bytes): %s\n' "$_sz" "$_apk" >&2
    return 1
  fi
  if [ "$EXPECTED_MODE" = 'remote' ] && [ "$_sz" -gt 2097152 ]; then
    printf '[FAIL] Online remote-repo .apk exceeds 2 MB thin-shell bound (%s bytes): %s\n' "$_sz" "$_apk" >&2
    return 1
  fi
  if [ "$EXPECTED_MODE" = 'offline' ]; then
    check_offline_split_siblings "$_apk" 'apk' || return 1
  fi

  _magic=$(dd if="$_apk" bs=1 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n')
  if [ "$_magic" != '1f8b' ]; then
    printf '[FAIL] Invalid .apk gzip magic header (expected 1f8b, got %s): %s\n' "$_magic" "$_apk" >&2
    return 1
  fi

  _insp=$("$APK_PACK" --inspect "$_apk")
  _streams=$(printf '%s\n' "$_insp" | awk -F= '/^STREAMS=/{print $2; exit}')
  if [ "${_streams:-0}" -lt 2 ]; then
    printf '[FAIL] .apk is not a multi-stream APKv2 archive (STREAMS=%s): %s\n' "${_streams:-0}" "$_apk" >&2
    return 1
  fi
  for _ak in 'pkgname = ' 'pkgver = ' 'arch = ' 'license = ' 'datahash = '; do
    if ! printf '%s\n' "$_insp" | grep -q "^${_ak}..*"; then
      printf '[FAIL] .PKGINFO missing non-empty "%s" in %s\n' "$_ak" "$_apk" >&2
      return 1
    fi
  done

  _work=$(mktemp -d "${TMPDIR:-/tmp}/ls_val_apk.XXXXXX")
  if ! "$APK_PACK" --extract "$_apk" "$_work" --keep-meta; then
    rm -rf "$_work"
    return 1
  fi

  for _ahk in .pre-install .post-install .pre-deinstall .post-deinstall; do
    if [ -f "${_work}/.apk_meta/${_ahk}" ]; then
      if ! check_shell_script "${_work}/.apk_meta/${_ahk}" "$(basename -- "$_apk")/${_ahk}"; then
        rm -rf "$_work"
        return 1
      fi
    fi
  done

  if [ "$REQUIRE_GUARDS" -eq 1 ]; then
    if [ ! -f "${_work}/.apk_meta/.pre-install" ] || ! grep -q 'AGREE_ALL_LICENSES' "${_work}/.apk_meta/.pre-install"; then
      printf '[FAIL] .apk .pre-install missing AGREE_ALL_LICENSES guard: %s\n' "$_apk" >&2
      rm -rf "$_work"
      return 1
    fi
    if [ ! -f "${_work}/.apk_meta/.post-install" ] || { ! grep -q '0600' "${_work}/.apk_meta/.post-install" && ! grep -q 'REDACTED' "${_work}/.apk_meta/.post-install"; }; then
      printf '[FAIL] .apk .post-install missing 0600 log / credential scrubbing guard: %s\n' "$_apk" >&2
      rm -rf "$_work"
      return 1
    fi
  fi

  if [ "$EXPECTED_MODE" = 'remote' ]; then
    set +f
    _has_arepo=0
    for _al in "${_work}"/etc/libscript/apk-repos.d/*.list; do
      [ -f "$_al" ] && _has_arepo=1
    done
    set -f
    if [ "$_has_arepo" -eq 0 ]; then
      printf '[FAIL] Remote-repo .apk missing /etc/libscript/apk-repos.d/*.list: %s\n' "$_apk" >&2
      rm -rf "$_work"
      return 1
    fi
  fi

  if [ "$EXPECTED_MODE" = 'distro' ] || [ -n "$EXPECT_DISTRO_DEPS" ]; then
    if ! printf '%s\n' "$_insp" | grep -q '^depend = '; then
      printf '[FAIL] Distro-variant .apk .PKGINFO missing "depend = " entries: %s\n' "$_apk" >&2
      rm -rf "$_work"
      return 1
    fi
    for _ed in $(printf '%s' "$EXPECT_DISTRO_DEPS" | tr ',' ' '); do
      [ -z "$_ed" ] && continue
      if ! printf '%s\n' "$_insp" | grep -q "^depend = ${_ed}"; then
        printf '[FAIL] Distro-variant .apk .PKGINFO missing "depend = %s": %s\n' "$_ed" "$_apk" >&2
        rm -rf "$_work"
        return 1
      fi
    done
    for _fc in $(printf '%s' "$FORBID_LIBSCRIPT_COMPS" | tr ',' ' '); do
      [ -z "$_fc" ] && continue
      if [ -d "${_work}/opt/libscript/${_fc}" ]; then
        printf '[FAIL] Distro-variant .apk contains unintended /opt/libscript/%s payload: %s\n' "$_fc" "$_apk" >&2
        rm -rf "$_work"
        return 1
      fi
    done
  fi

  rm -rf "$_work"
  printf '[PASS] .apk validation passed: %s\n' "$_apk"
  return 0
}

case "$TARGET_FILE" in
  *.deb|*.udeb) validate_deb_file "$TARGET_FILE" ;;
  *.rpm) validate_rpm_file "$TARGET_FILE" ;;
  *.apk) validate_apk_file "$TARGET_FILE" ;;
  *)
    _hdr4=$(dd if="$TARGET_FILE" bs=1 count=4 2>/dev/null | od -An -tx1 | tr -d ' \n')
    case "$_hdr4" in
      213c6172) validate_deb_file "$TARGET_FILE" ;;
      edabeedb) validate_rpm_file "$TARGET_FILE" ;;
      *) validate_apk_file "$TARGET_FILE" ;;
    esac
    ;;
esac
