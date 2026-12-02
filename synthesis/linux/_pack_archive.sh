#!/bin/sh
# ## Overview
# Unified low-level Linux binary archive assembler compiling a staged FHS root directory,
# lifecycle hooks, Debconf metadata, and dependency relationships into spec-compliant
# `.deb`, `.rpm`, or `.apk` packages using native host tools (`dpkg-deb`, `rpmbuild`) or
# LibScript's zero-dependency ISO C11 cross-OS packers (`ls-deb-pack`, `ls-rpm-pack`, `ls-apk-pack`).
#
# ## Usage
# ./synthesis/linux/_pack_archive.sh --format <deb|rpm|apk> --out <file> --name <pkg> --version <ver> --root-dir <dir> [OPTIONS]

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

FMT=''
OUT_PATH=''
PKG_NAME='libscript-pkg'
RAW_VER='1.0.0'
PKG_REL='1'
ARCH_IN='x86_64'
SUMMARY='LibScript Synthesized Package'
DESC_BODY=''
MAINTAINER='LibScript Packager <libscript@local>'
LICENSE_STR='MIT'
URL_STR='https://github.com/SamuelMarks/libscript'
SECTION='admin'
PRIORITY='optional'
RPM_GROUP='Applications/System'
DEPENDS_STR=''
RECOMMENDS_STR=''
SUGGESTS_STR=''
PROVIDES_STR=''
CONFLICTS_STR=''
ROOT_DIR=''
HOOKS_DIR=''
DEBCONF_DIR=''
GPG_KEY=''
APK_KEY=''
APK_KEY_NAME='libscript-alpine.rsa.pub'
FORCE_CROSS="${LIBSCRIPT_FORCE_CROSS_LINUX_PKG:-0}"

# ## show_help
# Displays CLI options for _pack_archive.sh.
show_help() {
  printf 'Usage: %s --format <deb|rpm|apk> --out <file> --name <pkg> --version <ver> --root-dir <dir> [OPTIONS]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h|'/?'|'-?') show_help ;;
    --format) FMT="$2"; shift 2 ;;
    --format=*) FMT="${1#*=}"; shift ;;
    --out|--output) OUT_PATH="$2"; shift 2 ;;
    --out=*|--output=*) OUT_PATH="${1#*=}"; shift ;;
    --name) PKG_NAME="$2"; shift 2 ;;
    --name=*) PKG_NAME="${1#*=}"; shift ;;
    --version) RAW_VER="$2"; shift 2 ;;
    --version=*) RAW_VER="${1#*=}"; shift ;;
    --release) PKG_REL="$2"; shift 2 ;;
    --release=*) PKG_REL="${1#*=}"; shift ;;
    --arch) ARCH_IN="$2"; shift 2 ;;
    --arch=*) ARCH_IN="${1#*=}"; shift ;;
    --summary) SUMMARY="$2"; shift 2 ;;
    --summary=*) SUMMARY="${1#*=}"; shift ;;
    --description) DESC_BODY="$2"; shift 2 ;;
    --description=*) DESC_BODY="${1#*=}"; shift ;;
    --maintainer) MAINTAINER="$2"; shift 2 ;;
    --maintainer=*) MAINTAINER="${1#*=}"; shift ;;
    --license) LICENSE_STR="$2"; shift 2 ;;
    --license=*) LICENSE_STR="${1#*=}"; shift ;;
    --url) URL_STR="$2"; shift 2 ;;
    --url=*) URL_STR="${1#*=}"; shift ;;
    --section) SECTION="$2"; shift 2 ;;
    --priority) PRIORITY="$2"; shift 2 ;;
    --group) RPM_GROUP="$2"; shift 2 ;;
    --depends) DEPENDS_STR="$2"; shift 2 ;;
    --depends=*) DEPENDS_STR="${1#*=}"; shift ;;
    --recommends) RECOMMENDS_STR="$2"; shift 2 ;;
    --recommends=*) RECOMMENDS_STR="${1#*=}"; shift ;;
    --suggests) SUGGESTS_STR="$2"; shift 2 ;;
    --suggests=*) SUGGESTS_STR="${1#*=}"; shift ;;
    --provides) PROVIDES_STR="$2"; shift 2 ;;
    --provides=*) PROVIDES_STR="${1#*=}"; shift ;;
    --conflicts) CONFLICTS_STR="$2"; shift 2 ;;
    --conflicts=*) CONFLICTS_STR="${1#*=}"; shift ;;
    --root-dir) ROOT_DIR="$2"; shift 2 ;;
    --root-dir=*) ROOT_DIR="${1#*=}"; shift ;;
    --hooks-dir) HOOKS_DIR="$2"; shift 2 ;;
    --hooks-dir=*) HOOKS_DIR="${1#*=}"; shift ;;
    --debconf-dir) DEBCONF_DIR="$2"; shift 2 ;;
    --debconf-dir=*) DEBCONF_DIR="${1#*=}"; shift ;;
    --gpg-key) GPG_KEY="$2"; shift 2 ;;
    --gpg-key=*) GPG_KEY="${1#*=}"; shift ;;
    --apk-key) APK_KEY="$2"; shift 2 ;;
    --apk-key=*) APK_KEY="${1#*=}"; shift ;;
    --apk-key-name) APK_KEY_NAME="$2"; shift 2 ;;
    --apk-key-name=*) APK_KEY_NAME="${1#*=}"; shift ;;
    --force-cross) FORCE_CROSS='1'; shift ;;
    *)
      printf '[ERROR] Unknown option in _pack_archive.sh: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

if [ -z "$FMT" ] || [ -z "$OUT_PATH" ] || [ -z "$ROOT_DIR" ]; then
  printf '[ERROR] --format, --out, and --root-dir are required.\n' >&2
  exit 1
fi

# Sanitize version (strip leading 'v', convert '-' to '.', prepend '0.' if non-numeric start)
CLEAN_VER=$(printf '%s' "$RAW_VER" | sed 's/^v//; s/-/./g; s/[^0-9A-Za-z.+~]/./g')
case "$CLEAN_VER" in
  [0-9]*) ;;
  *) CLEAN_VER="0.${CLEAN_VER}" ;;
esac
APK_VER=$(printf '%s' "$CLEAN_VER" | sed 's/[^0-9.]/./g; s/\.\{2,\}/./g; s/\.$//')
case "$APK_VER" in ''|.*) APK_VER='1.0.0' ;; esac

mkdir -p "$(dirname -- "$OUT_PATH")" "$ROOT_DIR"
PACKER_BIN_DIR=$("${SCRIPT_DIR}/ensure_packers.sh")
DEB_PACK="${PACKER_BIN_DIR}/ls-deb-pack"
RPM_PACK="${PACKER_BIN_DIR}/ls-rpm-pack"
APK_PACK="${PACKER_BIN_DIR}/ls-apk-pack"

WORK_TMP=$(mktemp -d "${TMPDIR:-/tmp}/ls_pack_${FMT}.XXXXXX")
trap 'rm -rf "${WORK_TMP:?}"' EXIT INT TERM

# Normalize architecture per format
DEB_ARCH='amd64'
RPM_ARCH='x86_64'
APK_ARCH='x86_64'
case "$ARCH_IN" in
  all|noarch|any)
    DEB_ARCH='all'; RPM_ARCH='noarch'; APK_ARCH='noarch'
    ;;
  arm64|aarch64)
    DEB_ARCH='arm64'; RPM_ARCH='aarch64'; APK_ARCH='aarch64'
    ;;
  *)
    DEB_ARCH='amd64'; RPM_ARCH='x86_64'; APK_ARCH='x86_64'
    ;;
esac

[ -z "$DESC_BODY" ] && DESC_BODY="${SUMMARY} packaged deterministically by LibScript."

# ## write_dep_triplets
# Converts comma-separated dependency specs (`foo (>= 1.0), bar`) into `name|sense|ver` lines for ls-rpm-pack.
write_dep_triplets() {
  _wdt_str="$1"
  _wdt_out="$2"
  : > "$_wdt_out"
  [ -n "$_wdt_str" ] || return 0
  printf '%s\n' "$_wdt_str" | tr ',' '\n' | while IFS= read -r _tok || [ -n "$_tok" ]; do
    _clean=$(printf '%s' "$_tok" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
    [ -n "$_clean" ] || continue
    case "$_clean" in
      *'('*)
        _dn=$(printf '%s' "$_clean" | sed 's/[[:space:]]*(.*$//')
        _op=$(printf '%s' "$_clean" | sed -n 's/^.*(\([<>=]\{1,2\}\)[[:space:]]*\([^)]*\)).*$/\1/p')
        _dv=$(printf '%s' "$_clean" | sed -n 's/^.*([<>=]\{1,2\}[[:space:]]*\([^)]*\)).*$/\1/p')
        printf '%s|%s|%s\n' "$_dn" "$_op" "$_dv" >> "$_wdt_out"
        ;;
      *' = '*|*' >= '*|*' <= '*)
        _dn=$(printf '%s' "$_clean" | awk '{print $1}')
        _op=$(printf '%s' "$_clean" | awk '{print $2}')
        _dv=$(printf '%s' "$_clean" | awk '{print $3}')
        printf '%s|%s|%s\n' "$_dn" "$_op" "$_dv" >> "$_wdt_out"
        ;;
      *)
        printf '%s||\n' "$_clean" >> "$_wdt_out"
        ;;
    esac
  done
}

case "$FMT" in
  deb)
    STAGE_DEB="${WORK_TMP}/deb_stage"
    CTRL_DIR="${WORK_TMP}/control"
    mkdir -p "$STAGE_DEB" "$CTRL_DIR"
    cp -Rf "${ROOT_DIR}"/. "$STAGE_DEB"/ 2>/dev/null || true

    INST_KB=$(du -sk "$STAGE_DEB" 2>/dev/null | awk '{print ($1 > 0) ? $1 : 4}')
    {
      printf 'Package: %s\n' "$PKG_NAME"
      printf 'Version: %s-%s\n' "$CLEAN_VER" "$PKG_REL"
      printf 'Section: %s\n' "$SECTION"
      printf 'Priority: %s\n' "$PRIORITY"
      printf 'Architecture: %s\n' "$DEB_ARCH"
      printf 'Installed-Size: %s\n' "$INST_KB"
      [ -n "$DEPENDS_STR" ] && printf 'Depends: %s\n' "$DEPENDS_STR"
      [ -n "$RECOMMENDS_STR" ] && printf 'Recommends: %s\n' "$RECOMMENDS_STR"
      [ -n "$SUGGESTS_STR" ] && printf 'Suggests: %s\n' "$SUGGESTS_STR"
      [ -n "$PROVIDES_STR" ] && printf 'Provides: %s\n' "$PROVIDES_STR"
      [ -n "$CONFLICTS_STR" ] && printf 'Conflicts: %s\n' "$CONFLICTS_STR"
      printf 'Maintainer: %s\n' "$MAINTAINER"
      printf 'Homepage: %s\n' "$URL_STR"
      printf 'Description: %s\n' "$SUMMARY"
      printf '%s\n' "$DESC_BODY" | awk '{ if ($0 == "") print " ."; else print " " $0 }'
    } > "${CTRL_DIR}/control"

    # Discover /etc conffiles automatically
    if [ -d "${STAGE_DEB}/etc" ]; then
      (cd "$STAGE_DEB" && find etc -type f | sort | sed 's|^|/|') > "${CTRL_DIR}/conffiles"
      [ -s "${CTRL_DIR}/conffiles" ] || rm -f "${CTRL_DIR}/conffiles"
    fi

    if [ -n "$HOOKS_DIR" ] && [ -d "$HOOKS_DIR" ]; then
      for _hk in preinst postinst prerm postrm; do
        if [ -f "${HOOKS_DIR}/${_hk}" ]; then
          cp -f "${HOOKS_DIR}/${_hk}" "${CTRL_DIR}/${_hk}"
          chmod 0755 "${CTRL_DIR}/${_hk}"
        fi
      done
    fi

    if [ -n "$DEBCONF_DIR" ] && [ -d "$DEBCONF_DIR" ]; then
      for _dc in config templates; do
        if [ -f "${DEBCONF_DIR}/${_dc}" ]; then
          cp -f "${DEBCONF_DIR}/${_dc}" "${CTRL_DIR}/${_dc}"
          [ "$_dc" = 'config' ] && chmod 0755 "${CTRL_DIR}/config"
        fi
      done
    fi

    # Compute md5sums/sha256sums manifest inside control
    (
      cd "$STAGE_DEB"
      if command -v md5sum >/dev/null 2>&1; then
        find . -type f | sort | while IFS= read -r _mf; do
          md5sum "${_mf#./}"
        done > "${CTRL_DIR}/md5sums" 2>/dev/null || true
      elif command -v md5 >/dev/null 2>&1; then
        find . -type f | sort | while IFS= read -r _mf; do
          _cl="${_mf#./}"
          _mh=$(md5 -q "$_cl")
          printf '%s  %s\n' "$_mh" "$_cl"
        done > "${CTRL_DIR}/md5sums" 2>/dev/null || true
      fi
    )
    [ -s "${CTRL_DIR}/md5sums" ] || rm -f "${CTRL_DIR}/md5sums"

    if [ "$FORCE_CROSS" != '1' ] && command -v dpkg-deb >/dev/null 2>&1; then
      mkdir -p "${STAGE_DEB}/DEBIAN"
      cp -Rf "${CTRL_DIR}"/. "${STAGE_DEB}/DEBIAN"/
      dpkg-deb --root-owner-group -Zgzip --build "$STAGE_DEB" "$OUT_PATH" >/dev/null
    else
      printf '2.0\n' > "${WORK_TMP}/debian-binary"
      "$APK_PACK" --make-tar "$CTRL_DIR" "${WORK_TMP}/control.tar"
      gzip -9 -n -c "${WORK_TMP}/control.tar" > "${WORK_TMP}/control.tar.gz"
      "$APK_PACK" --make-tar "$STAGE_DEB" "${WORK_TMP}/data.tar"
      gzip -9 -n -c "${WORK_TMP}/data.tar" > "${WORK_TMP}/data.tar.gz"
      "$DEB_PACK" --pack "$OUT_PATH" "${WORK_TMP}/debian-binary" "${WORK_TMP}/control.tar.gz" "${WORK_TMP}/data.tar.gz"
    fi

    if [ -n "$GPG_KEY" ] && command -v dpkg-sig >/dev/null 2>&1; then
      dpkg-sig -k "$GPG_KEY" --sign builder "$OUT_PATH" >/dev/null 2>&1 || true
    fi
    ;;

  rpm)
    STAGE_RPM="${WORK_TMP}/rpm_stage"
    mkdir -p "$STAGE_RPM"
    cp -Rf "${ROOT_DIR}"/. "$STAGE_RPM"/ 2>/dev/null || true
    # Ensure non-empty file tree for RPM %files / CPIO
    if [ -z "$(find "$STAGE_RPM" -mindepth 1 -maxdepth 2 2>/dev/null | head -n 1)" ]; then
      mkdir -p "${STAGE_RPM}/var/lib/libscript"
      printf 'meta=%s\n' "$PKG_NAME" > "${STAGE_RPM}/var/lib/libscript/.${PKG_NAME}.meta"
    fi

    if [ "$FORCE_CROSS" != '1' ] && command -v rpmbuild >/dev/null 2>&1; then
      RPM_TOP="${WORK_TMP}/rpmbuild"
      mkdir -p "${RPM_TOP}/BUILD" "${RPM_TOP}/RPMS" "${RPM_TOP}/SOURCES" "${RPM_TOP}/SPECS" "${RPM_TOP}/SRPMS"
      SPEC_F="${RPM_TOP}/SPECS/${PKG_NAME}.spec"
      RPM_DEPS=$(printf '%s' "$DEPENDS_STR" | sed 's/(\([<>=]\{1,2\}\)[[:space:]]*\([^)]*\))/ \1 \2/g')
      {
        printf 'Name: %s\nVersion: %s\nRelease: %s\nSummary: %s\nLicense: %s\nGroup: %s\nURL: %s\nBuildArch: %s\nAutoReqProv: no\n' \
          "$PKG_NAME" "$CLEAN_VER" "$PKG_REL" "$SUMMARY" "$LICENSE_STR" "$RPM_GROUP" "$URL_STR" "$RPM_ARCH"
        [ -n "$RPM_DEPS" ] && printf 'Requires: %s\n' "$RPM_DEPS"
        [ -n "$RECOMMENDS_STR" ] && printf 'Recommends: %s\n' "$RECOMMENDS_STR"
        [ -n "$PROVIDES_STR" ] && printf 'Provides: %s\n' "$PROVIDES_STR"
        [ -n "$CONFLICTS_STR" ] && printf 'Conflicts: %s\n' "$CONFLICTS_STR"
        printf '%%description\n%s\n\n%%install\nmkdir -p %%{buildroot}\ncp -Rf "%s"/. %%{buildroot}/\n' "$DESC_BODY" "$STAGE_RPM"
        if [ -n "$HOOKS_DIR" ]; then
          [ -f "${HOOKS_DIR}/preinst" ] && { printf '%%pre\n'; cat "${HOOKS_DIR}/preinst"; printf '\n'; }
          [ -f "${HOOKS_DIR}/postinst" ] && { printf '%%post\n'; cat "${HOOKS_DIR}/postinst"; printf '\n'; }
          [ -f "${HOOKS_DIR}/prerm" ] && { printf '%%preun\n'; cat "${HOOKS_DIR}/prerm"; printf '\n'; }
          [ -f "${HOOKS_DIR}/postrm" ] && { printf '%%postun\n'; cat "${HOOKS_DIR}/postrm"; printf '\n'; }
        fi
        printf '%%files\n%%defattr(-,root,root,-)\n'
        (cd "$STAGE_RPM" && find . \( -type f -o -type l \) | sort | sed 's|^\./|/|') | while IFS= read -r _rf; do
          case "$_rf" in
            /etc/*) printf '%%config(noreplace) "%s"\n' "$_rf" ;;
            /usr/share/licenses/*) printf '%%license "%s"\n' "$_rf" ;;
            *) printf '"%s"\n' "$_rf" ;;
          esac
        done
      } > "$SPEC_F"
      rpmbuild --define "_topdir ${RPM_TOP}" -bb "$SPEC_F" >/dev/null 2>&1
      _built_rpm=$(find "${RPM_TOP}/RPMS" -name '*.rpm' | head -n 1)
      mv -f "$_built_rpm" "$OUT_PATH"
    else
      "$RPM_PACK" --make-cpio "$STAGE_RPM" "${WORK_TMP}/payload.cpio"
      UNCOMP_SZ=$(wc -c < "${WORK_TMP}/payload.cpio" | tr -d ' ')
      gzip -9 -n -c "${WORK_TMP}/payload.cpio" > "${WORK_TMP}/payload.cpio.gz"

      printf '%s\n' "$DESC_BODY" > "${WORK_TMP}/desc.txt"
      write_dep_triplets "$DEPENDS_STR" "${WORK_TMP}/requires.kv"
      write_dep_triplets "$PROVIDES_STR" "${WORK_TMP}/provides.kv"
      write_dep_triplets "$RECOMMENDS_STR" "${WORK_TMP}/recommends.kv"
      write_dep_triplets "$CONFLICTS_STR" "${WORK_TMP}/conflicts.kv"

      {
        printf 'NAME=%s\nVERSION=%s\nRELEASE=%s\nSUMMARY=%s\nLICENSE=%s\nVENDOR=%s\nGROUP=%s\nURL=%s\nARCH=%s\nUNCOMPRESSED_SIZE=%s\n' \
          "$PKG_NAME" "$CLEAN_VER" "$PKG_REL" "$SUMMARY" "$LICENSE_STR" "$MAINTAINER" "$RPM_GROUP" "$URL_STR" "$RPM_ARCH" "$UNCOMP_SZ"
        printf 'DESCRIPTION_FILE=%s/desc.txt\n' "$WORK_TMP"
        printf 'REQUIRES_FILE=%s/requires.kv\n' "$WORK_TMP"
        printf 'PROVIDES_FILE=%s/provides.kv\n' "$WORK_TMP"
        printf 'RECOMMENDS_FILE=%s/recommends.kv\n' "$WORK_TMP"
        printf 'CONFLICTS_FILE=%s/conflicts.kv\n' "$WORK_TMP"
        if [ -n "$HOOKS_DIR" ]; then
          [ -f "${HOOKS_DIR}/preinst" ] && printf 'PREIN_FILE=%s/preinst\n' "$HOOKS_DIR"
          [ -f "${HOOKS_DIR}/postinst" ] && printf 'POSTIN_FILE=%s/postinst\n' "$HOOKS_DIR"
          [ -f "${HOOKS_DIR}/prerm" ] && printf 'PREUN_FILE=%s/prerm\n' "$HOOKS_DIR"
          [ -f "${HOOKS_DIR}/postrm" ] && printf 'POSTUN_FILE=%s/postrm\n' "$HOOKS_DIR"
        fi
      } > "${WORK_TMP}/manifest.kv"

      "$RPM_PACK" --pack "$OUT_PATH" "${WORK_TMP}/manifest.kv" "$STAGE_RPM" "${WORK_TMP}/payload.cpio.gz"
    fi

    if [ -n "$GPG_KEY" ] && command -v rpmsign >/dev/null 2>&1; then
      rpmsign --define "_gpg_name ${GPG_KEY}" --addsign "$OUT_PATH" >/dev/null 2>&1 || true
    fi
    ;;

  apk)
    STAGE_APK="${WORK_TMP}/apk_data"
    CTRL_APK="${WORK_TMP}/apk_ctrl"
    mkdir -p "$STAGE_APK" "$CTRL_APK"
    cp -Rf "${ROOT_DIR}"/. "$STAGE_APK"/ 2>/dev/null || true
    if [ -z "$(find "$STAGE_APK" -mindepth 1 -maxdepth 2 2>/dev/null | head -n 1)" ]; then
      mkdir -p "${STAGE_APK}/var/lib/libscript"
      printf 'meta=%s\n' "$PKG_NAME" > "${STAGE_APK}/var/lib/libscript/.${PKG_NAME}.meta"
    fi

    "$APK_PACK" --make-tar "$STAGE_APK" "${WORK_TMP}/data.tar"
    gzip -9 -n -c "${WORK_TMP}/data.tar" > "${WORK_TMP}/data.tar.gz"
    DATA_HASH=$("$APK_PACK" --sha256 "${WORK_TMP}/data.tar.gz")
    INST_BYTES=$(du -sk "$STAGE_APK" 2>/dev/null | awk '{print (($1 > 0) ? $1 : 4) * 1024}')

    if [ -n "$HOOKS_DIR" ] && [ -d "$HOOKS_DIR" ]; then
      if [ -f "${HOOKS_DIR}/preinst" ]; then cp -f "${HOOKS_DIR}/preinst" "${CTRL_APK}/.pre-install"; chmod 0755 "${CTRL_APK}/.pre-install"; fi
      if [ -f "${HOOKS_DIR}/postinst" ]; then cp -f "${HOOKS_DIR}/postinst" "${CTRL_APK}/.post-install"; chmod 0755 "${CTRL_APK}/.post-install"; fi
      if [ -f "${HOOKS_DIR}/prerm" ]; then cp -f "${HOOKS_DIR}/prerm" "${CTRL_APK}/.pre-deinstall"; chmod 0755 "${CTRL_APK}/.pre-deinstall"; fi
      if [ -f "${HOOKS_DIR}/postrm" ]; then cp -f "${HOOKS_DIR}/postrm" "${CTRL_APK}/.post-deinstall"; chmod 0755 "${CTRL_APK}/.post-deinstall"; fi
    fi

    {
      printf '# Generated by LibScript APKv2 Builder\n'
      printf 'pkgname = %s\n' "$PKG_NAME"
      printf 'pkgver = %s-r%s\n' "$APK_VER" "$PKG_REL"
      printf 'pkgdesc = %s\n' "$SUMMARY"
      printf 'url = %s\n' "$URL_STR"
      printf 'builddate = 1700000000\n'
      printf 'packager = %s\n' "$MAINTAINER"
      printf 'size = %s\n' "$INST_BYTES"
      printf 'arch = %s\n' "$APK_ARCH"
      printf 'origin = %s\n' "$PKG_NAME"
      printf 'license = %s\n' "$LICENSE_STR"
      if [ -n "$DEPENDS_STR" ]; then
        printf '%s\n' "$DEPENDS_STR" | tr ',' '\n' | while IFS= read -r _ad || [ -n "$_ad" ]; do
          _adc=$(printf '%s' "$_ad" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s/[[:space:]]*([<>=]*[[:space:]]*\([^)]*\))/>=\1/g; s/ >= />=/g; s/ = /=/g')
          [ -n "$_adc" ] && printf 'depend = %s\n' "$_adc"
        done
      fi
      if [ -n "$PROVIDES_STR" ]; then
        printf '%s\n' "$PROVIDES_STR" | tr ',' '\n' | while IFS= read -r _ap || [ -n "$_ap" ]; do
          _apc=$(printf '%s' "$_ap" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
          [ -n "$_apc" ] && printf 'provides = %s\n' "$_apc"
        done
      fi
      printf 'datahash = %s\n' "$DATA_HASH"
    } > "${CTRL_APK}/.PKGINFO"

    "$APK_PACK" --make-tar "$CTRL_APK" "${WORK_TMP}/control.tar" --no-eof
    gzip -9 -n -c "${WORK_TMP}/control.tar" > "${WORK_TMP}/control.tar.gz"

    if [ -n "$APK_KEY" ] && [ -f "$APK_KEY" ] && command -v openssl >/dev/null 2>&1; then
      SIG_DIR="${WORK_TMP}/apk_sig"
      mkdir -p "$SIG_DIR"
      openssl dgst -sha1 -sign "$APK_KEY" -out "${SIG_DIR}/.SIGN.RSA.${APK_KEY_NAME}" "${WORK_TMP}/control.tar.gz" 2>/dev/null || true
      if [ -s "${SIG_DIR}/.SIGN.RSA.${APK_KEY_NAME}" ]; then
        "$APK_PACK" --make-tar "$SIG_DIR" "${WORK_TMP}/sign.tar" --no-eof
        gzip -9 -n -c "${WORK_TMP}/sign.tar" > "${WORK_TMP}/sign.tar.gz"
        "$APK_PACK" --concat "$OUT_PATH" "${WORK_TMP}/sign.tar.gz" "${WORK_TMP}/control.tar.gz" "${WORK_TMP}/data.tar.gz"
      else
        "$APK_PACK" --concat "$OUT_PATH" "${WORK_TMP}/control.tar.gz" "${WORK_TMP}/data.tar.gz"
      fi
    else
      "$APK_PACK" --concat "$OUT_PATH" "${WORK_TMP}/control.tar.gz" "${WORK_TMP}/data.tar.gz"
    fi
    ;;

  *)
    printf '[ERROR] Unsupported format "%s" in _pack_archive.sh\n' "$FMT" >&2
    exit 1
    ;;
esac
