#!/bin/sh
# ## Overview
# Unified Tier 0 (T0) archive and native OS installer extraction library supporting `.tar.*`, `.zip`, `.7z`, `.pkg`, `.dmg`, `.msi`, `.deb`, `.rpm`, and `.apk` without root privileges.
# ## Usage
# Source this file and call `libscript_extract_archive <archive> <dest_dir> [strip_components] [url_or_hint]`, or invoke `./engine/common/extract.sh <archive> <dest_dir>`.
set -feu
_ext_caller_this="${THIS_FILE:-}"; _ext_caller_dir="${SCRIPT_DIR:-}"; _ext_was_sourced=0
if [ "${SCRIPT_NAME-}" ]; then
  THIS_FILE="${SCRIPT_NAME}"; _ext_was_sourced=1
elif [ "${BASH_SOURCE-}" ]; then
  THIS_FILE="${BASH_SOURCE}"; [ "${THIS_FILE}" != "${0}" ] && _ext_was_sourced=1
elif [ "${ZSH_VERSION-}" ]; then
  # shellcheck disable=SC2296
  THIS_FILE="${(%):-%x}"; [ "${THIS_FILE}" != "${0}" ] && _ext_was_sourced=1
else
  THIS_FILE="${0}"
fi
case "${STACK+x}" in
  *':'"${THIS_FILE}"':'*)
    if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[STOP]     processing "%s"\n' "${THIS_FILE}" >&2; fi
    [ -n "${_ext_caller_this:-}" ] && THIS_FILE="${_ext_caller_this}"; [ -n "${_ext_caller_dir:-}" ] && SCRIPT_DIR="${_ext_caller_dir}"
    unset SCRIPT_NAME _ext_caller_this _ext_caller_dir _ext_was_sourced || true; if (return 0 2>/dev/null); then return; else exit 0; fi ;;
  *) if [ "${LIBSCRIPT_DEBUG:-0}" = '1' ]; then printf '[CONTINUE] processing "%s"\n' "${THIS_FILE}" >&2; fi ;;
esac
export STACK="${STACK:-}${THIS_FILE}"':'
SCRIPT_DIR=$(cd -- "$(dirname -- "${THIS_FILE}")" && pwd)
: "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%s\n' "$d")}"

# ## _libscript_ext_abs_path
# Resolves an existing file path to an absolute filesystem path.
_libscript_ext_abs_path() {
  _leap_in="$1"
  case "$_leap_in" in
    /*) printf '%s\n' "$_leap_in" ;;
    *)
      _leap_dir=$(cd -- "$(dirname -- "$_leap_in")" && pwd)
      printf '%s/%s\n' "$_leap_dir" "$(basename -- "$_leap_in")"
      ;;
  esac
}

# ## _libscript_ext_find_tool
# Resolves a helper binary from PATH or isolated LIBSCRIPT_HOME toolchain directories.
_libscript_ext_find_tool() {
  _left_bin="$1"
  if command -v "$_left_bin" >/dev/null 2>&1; then
    command -v "$_left_bin"
    return 0
  fi
  _left_home="${LIBSCRIPT_HOME:-${HOME:-/root}/.libscript}"
  for _left_cand in \
    "${_left_home}/bin/${_left_bin}" \
    "${_left_home}/linux-pkg/bin/${_left_bin}" \
    "${_left_home}/xar/default/bin/${_left_bin}" \
    "${_left_home}/xar/latest/bin/${_left_bin}" \
    "${_left_home}/bomutils/default/bin/${_left_bin}" \
    "${_left_home}/bomutils/latest/bin/${_left_bin}" \
    "${_left_home}/libdmg-hfsplus/default/bin/${_left_bin}" \
    "${_left_home}/libdmg-hfsplus/latest/bin/${_left_bin}" \
    "${_left_home}/msi-rs/default/bin/${_left_bin}" \
    "${_left_home}/msi-rs/v0.0.1/bin/${_left_bin}" \
    "${_left_home}/msitools/default/bin/${_left_bin}" \
    "${_left_home}/7zip/default/bin/${_left_bin}" \
    "${_left_home}/libarchive/default/bin/${_left_bin}"; do
    if [ -x "$_left_cand" ]; then
      printf '%s\n' "$_left_cand"
      return 0
    fi
  done
  return 1
}

# ## _libscript_ext_detect_format
# Infers archive or installer format from filename, optional URL hint, or binary magic bytes.
_libscript_ext_detect_format() {
  _ledf_file="$1"
  _ledf_hint="${2:-}"
  for _ledf_ref in "$_ledf_hint" "$_ledf_file"; do
    [ -n "$_ledf_ref" ] || continue
    _ledf_clean="${_ledf_ref%%\?*}"
    _ledf_clean="${_ledf_clean%%#*}"
    case "$_ledf_clean" in
      *.tar.gz|*.tgz) printf '%s\n' 'tar.gz'; return 0 ;;
      *.tar.xz|*.txz) printf '%s\n' 'tar.xz'; return 0 ;;
      *.tar.bz2|*.tbz2) printf '%s\n' 'tar.bz2'; return 0 ;;
      *.tar.zst|*.tzst) printf '%s\n' 'tar.zst'; return 0 ;;
      *.tar) printf '%s\n' 'tar'; return 0 ;;
      *.zip) printf '%s\n' 'zip'; return 0 ;;
      *.7z) printf '%s\n' '7z'; return 0 ;;
      *.pkg|*.mpkg) printf '%s\n' 'pkg'; return 0 ;;
      *.dmg) printf '%s\n' 'dmg'; return 0 ;;
      *.msi) printf '%s\n' 'msi'; return 0 ;;
      *.deb|*.udeb) printf '%s\n' 'deb'; return 0 ;;
      *.rpm) printf '%s\n' 'rpm'; return 0 ;;
      *.apk) printf '%s\n' 'apk'; return 0 ;;
    esac
  done

  if [ -f "$_ledf_file" ]; then
    _ledf_head=$(dd if="$_ledf_file" bs=1 count=4 2>/dev/null | od -An -tx1 | tr -d ' \n' || true)
    case "$_ledf_head" in
      78617221) printf '%s\n' 'pkg'; return 0 ;;
      d0cf11e0) printf '%s\n' 'msi'; return 0 ;;
      213c6172) printf '%s\n' 'deb'; return 0 ;;
      edabeedb) printf '%s\n' 'rpm'; return 0 ;;
      504b0304) printf '%s\n' 'zip'; return 0 ;;
      1f8b*) printf '%s\n' 'tar.gz'; return 0 ;;
      fd377a58) printf '%s\n' 'tar.xz'; return 0 ;;
      425a68*) printf '%s\n' 'tar.bz2'; return 0 ;;
      377abcaf) printf '%s\n' '7z'; return 0 ;;
    esac
    _ledf_sz=$(wc -c < "$_ledf_file" 2>/dev/null | tr -d ' ' || printf '0')
    if [ "${_ledf_sz:-0}" -ge 512 ]; then
      _ledf_off=$((_ledf_sz - 512))
      _ledf_koly=$(dd if="$_ledf_file" bs=1 skip="$_ledf_off" count=4 2>/dev/null | od -An -tx1 | tr -d ' \n' || true)
      if [ "$_ledf_koly" = '6b6f6c79' ]; then
        printf '%s\n' 'dmg'
        return 0
      fi
    fi
  fi

  printf '%s\n' 'unknown'
}

# ## _libscript_ext_link_app_bins
# Links executables discovered inside extracted .app bundles or FHS subdirectories into dest/bin idempotently.
_libscript_ext_link_app_bins() {
  _lelab_dest="$1"
  mkdir -p "${_lelab_dest}/bin"
  set +f
  for _lelab_macdir in \
    "${_lelab_dest}"/*.app/Contents/MacOS \
    "${_lelab_dest}"/Applications/*.app/Contents/MacOS \
    "${_lelab_dest}"/usr/local/bin \
    "${_lelab_dest}"/usr/bin \
    "${_lelab_dest}"/opt/*/bin \
    "${_lelab_dest}"/opt/*/*/bin \
    "${_lelab_dest}"/Library/*/*/bin; do
    [ -d "$_lelab_macdir" ] || continue
    for _lelab_exe in "$_lelab_macdir"/*; do
      [ -f "$_lelab_exe" ] || continue
      chmod +x "$_lelab_exe" 2>/dev/null || true
      _lelab_bn=$(basename -- "$_lelab_exe")
      if [ ! -e "${_lelab_dest}/bin/${_lelab_bn}" ]; then
        cp -f "$_lelab_exe" "${_lelab_dest}/bin/${_lelab_bn}" 2>/dev/null || ln -sf "$_lelab_exe" "${_lelab_dest}/bin/${_lelab_bn}"
        chmod +x "${_lelab_dest}/bin/${_lelab_bn}" 2>/dev/null || true
      fi
    done
  done
  set -f
}

# ## _libscript_ext_unpack_cpio_payload
# Unpacks a macOS pkg Payload stream (gzip, xz, bzip2, or raw odc cpio) into a destination directory.
_libscript_ext_unpack_cpio_payload() {
  _leuc_payload="$1"
  _leuc_dest="$2"
  [ -f "$_leuc_payload" ] || return 0
  mkdir -p "$_leuc_dest"

  _leuc_bsdtar=$(_libscript_ext_find_tool bsdtar || true)
  if [ -n "$_leuc_bsdtar" ]; then
    if "$_leuc_bsdtar" -xf "$_leuc_payload" -C "$_leuc_dest" 2>/dev/null; then
      return 0
    fi
  fi

  _leuc_magic=$(dd if="$_leuc_payload" bs=1 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n' || true)
  if [ "$_leuc_magic" = '1f8b' ] && command -v gzip >/dev/null 2>&1 && command -v cpio >/dev/null 2>&1; then
    gzip -dc "$_leuc_payload" | (cd "$_leuc_dest" && cpio -idmu 2>/dev/null)
    return 0
  fi
  if [ "$_leuc_magic" = '425a' ] && command -v bzip2 >/dev/null 2>&1 && command -v cpio >/dev/null 2>&1; then
    bzip2 -dc "$_leuc_payload" | (cd "$_leuc_dest" && cpio -idmu 2>/dev/null)
    return 0
  fi
  if [ "$_leuc_magic" = 'fd37' ] && command -v xz >/dev/null 2>&1 && command -v cpio >/dev/null 2>&1; then
    xz -dc "$_leuc_payload" | (cd "$_leuc_dest" && cpio -idmu 2>/dev/null)
    return 0
  fi
  if command -v cpio >/dev/null 2>&1; then
    (cd "$_leuc_dest" && cpio -idmu < "$_leuc_payload" 2>/dev/null) && return 0
  fi
  _leuc_7z=$(_libscript_ext_find_tool 7z || _libscript_ext_find_tool 7za || true)
  if [ -n "$_leuc_7z" ]; then
    "$_leuc_7z" x -y -o"$_leuc_dest" "$_leuc_payload" >/dev/null 2>&1 || true
    if [ -f "${_leuc_dest}/Payload~" ] && command -v cpio >/dev/null 2>&1; then
      (cd "$_leuc_dest" && cpio -idmu < "${_leuc_dest}/Payload~" 2>/dev/null) || true
      rm -f "${_leuc_dest}/Payload~"
    fi
    return 0
  fi
  return 1
}

# ## libscript_extract_pkg
# Extracts a macOS Flat Package (.pkg) or Bundle Package (.mpkg) into dest_dir without root privileges.
libscript_extract_pkg() {
  _lep_arc=$(_libscript_ext_abs_path "$1")
  _lep_dest="$2"
  mkdir -p "$_lep_dest"
  _lep_work="${TMPDIR:-/tmp}/ls_ext_pkg_$$"
  rm -rf "$_lep_work"

  if [ -d "$_lep_arc" ]; then
    set +f
    for _lep_bp in "$_lep_arc"/Contents/Archive.pax.gz "$_lep_arc"/Contents/Packages/*.pkg/Contents/Archive.pax.gz; do
      if [ -f "$_lep_bp" ]; then
        _libscript_ext_unpack_cpio_payload "$_lep_bp" "$_lep_dest" || true
      fi
    done
    set -f
    _libscript_ext_link_app_bins "$_lep_dest"
    return 0
  fi

  if command -v pkgutil >/dev/null 2>&1; then
    if pkgutil --expand-full "$_lep_arc" "${_lep_work}/full" >/dev/null 2>&1; then
      set +f
      if [ -d "${_lep_work}/full/Payload" ]; then
        cp -Rf "${_lep_work}/full/Payload"/. "$_lep_dest"/ 2>/dev/null || true
      fi
      for _lep_sub in "${_lep_work}/full"/*.pkg/Payload; do
        if [ -d "$_lep_sub" ]; then
          cp -Rf "$_lep_sub"/. "$_lep_dest"/ 2>/dev/null || true
        fi
      done
      set -f
      rm -rf "$_lep_work"
      _libscript_ext_link_app_bins "$_lep_dest"
      return 0
    fi
    if pkgutil --expand "$_lep_arc" "${_lep_work}/exp" >/dev/null 2>&1; then
      set +f
      for _lep_pay in "${_lep_work}/exp/Payload" "${_lep_work}/exp"/*.pkg/Payload; do
        if [ -f "$_lep_pay" ]; then
          _libscript_ext_unpack_cpio_payload "$_lep_pay" "$_lep_dest" || true
        fi
      done
      set -f
      rm -rf "$_lep_work"
      _libscript_ext_link_app_bins "$_lep_dest"
      return 0
    fi
  fi

  _lep_xar=$(_libscript_ext_find_tool xar || true)
  if [ -n "$_lep_xar" ]; then
    mkdir -p "${_lep_work}/xar"
    if (cd "${_lep_work}/xar" && "$_lep_xar" -xf "$_lep_arc" 2>/dev/null); then
      set +f
      for _lep_pay in "${_lep_work}/xar/Payload" "${_lep_work}/xar"/*.pkg/Payload; do
        if [ -f "$_lep_pay" ]; then
          _libscript_ext_unpack_cpio_payload "$_lep_pay" "$_lep_dest" || true
        elif [ -d "$_lep_pay" ]; then
          cp -Rf "$_lep_pay"/. "$_lep_dest"/ 2>/dev/null || true
        fi
      done
      set -f
      rm -rf "$_lep_work"
      _libscript_ext_link_app_bins "$_lep_dest"
      return 0
    fi
  fi

  _lep_7z=$(_libscript_ext_find_tool 7z || _libscript_ext_find_tool 7za || true)
  if [ -n "$_lep_7z" ]; then
    mkdir -p "${_lep_work}/7z"
    if "$_lep_7z" x -y -o"${_lep_work}/7z" "$_lep_arc" >/dev/null 2>&1; then
      set +f
      for _lep_pay in "${_lep_work}/7z/Payload" "${_lep_work}/7z/Payload~" "${_lep_work}/7z"/*.pkg/Payload "${_lep_work}/7z"/*.pkg/Payload~; do
        if [ -f "$_lep_pay" ]; then
          _libscript_ext_unpack_cpio_payload "$_lep_pay" "$_lep_dest" || true
        fi
      done
      set -f
      rm -rf "$_lep_work"
      _libscript_ext_link_app_bins "$_lep_dest"
      return 0
    fi
  fi

  rm -rf "$_lep_work"
  printf '[ERROR] Unable to extract .pkg archive %s (requires pkgutil, xar, or 7z)\n' "$_lep_arc" >&2
  return 1
}

# ## _libscript_ext_copy_dmg_tree
# Copies payload items from a mounted or unpacked DMG root into dest_dir and unpacks nested .pkg files if no .app is present.
_libscript_ext_copy_dmg_tree() {
  _lecdt_src="$1"
  _lecdt_dest="$2"
  mkdir -p "$_lecdt_dest"
  _lecdt_has_app=0

  set +f
  for _lecdt_entry in "$_lecdt_src"/*; do
    [ -e "$_lecdt_entry" ] || continue
    _lecdt_bn=$(basename -- "$_lecdt_entry")
    case "$_lecdt_bn" in
      Applications|.Trashes|.fseventsd|.Spotlight-V100|.background|.VolumeIcon.icns|.DS_Store)
        continue
        ;;
    esac
    if [ -L "$_lecdt_entry" ]; then
      _lecdt_tgt=$(readlink "$_lecdt_entry" 2>/dev/null || true)
      if [ "$_lecdt_tgt" = '/Applications' ]; then
        continue
      fi
    fi
    case "$_lecdt_bn" in
      *.app) _lecdt_has_app=1 ;;
    esac
    cp -Rf "$_lecdt_entry" "$_lecdt_dest"/ 2>/dev/null || true
  done

  if [ "$_lecdt_has_app" -eq 0 ]; then
    for _lecdt_pkg in "$_lecdt_src"/*.pkg "$_lecdt_src"/*.mpkg; do
      if [ -e "$_lecdt_pkg" ]; then
        libscript_extract_pkg "$_lecdt_pkg" "$_lecdt_dest" || true
      fi
    done
  fi
  set -f
  _libscript_ext_link_app_bins "$_lecdt_dest"
}

# ## libscript_extract_dmg
# Extracts an Apple Disk Image (.dmg) into dest_dir using read-only hdiutil mount (macOS) or libdmg-hfsplus / 7z (cross-OS).
libscript_extract_dmg() {
  _led_arc=$(_libscript_ext_abs_path "$1")
  _led_dest="$2"
  mkdir -p "$_led_dest"
  _led_work="${TMPDIR:-/tmp}/ls_ext_dmg_$$"
  rm -rf "$_led_work"
  mkdir -p "$_led_work"

  if command -v hdiutil >/dev/null 2>&1; then
    _led_mnt="${_led_work}/mnt"
    mkdir -p "$_led_mnt"
    _led_attached=0
    if printf 'Y\n' | hdiutil attach -nobrowse -readonly -noautoopen -mountpoint "$_led_mnt" "$_led_arc" >/dev/null 2>&1; then
      _led_attached=1
    elif hdiutil attach -nobrowse -readonly -noautoopen -mountpoint "$_led_mnt" "$_led_arc" >/dev/null 2>&1; then
      _led_attached=1
    fi
    if [ "$_led_attached" -eq 1 ]; then
      _libscript_ext_copy_dmg_tree "$_led_mnt" "$_led_dest"
      if ! hdiutil detach "$_led_mnt" -quiet >/dev/null 2>&1; then
        hdiutil detach "$_led_mnt" -force >/dev/null 2>&1 || true
      fi
      rm -rf "$_led_work"
      return 0
    fi
  fi

  _led_dmg=$(_libscript_ext_find_tool dmg || true)
  _led_hfs=$(_libscript_ext_find_tool hfsplus || true)
  if [ -n "$_led_dmg" ] && [ -n "$_led_hfs" ]; then
    if "$_led_dmg" extract "$_led_arc" "${_led_work}/raw.hfs" >/dev/null 2>&1; then
      mkdir -p "${_led_work}/hfs_out"
      if "$_led_hfs" "${_led_work}/raw.hfs" extractall / "${_led_work}/hfs_out" >/dev/null 2>&1; then
        _libscript_ext_copy_dmg_tree "${_led_work}/hfs_out" "$_led_dest"
        rm -rf "$_led_work"
        return 0
      fi
    fi
  fi

  _led_7z=$(_libscript_ext_find_tool 7z || _libscript_ext_find_tool 7za || true)
  if [ -n "$_led_7z" ]; then
    mkdir -p "${_led_work}/7z"
    if "$_led_7z" x -y -o"${_led_work}/7z" "$_led_arc" >/dev/null 2>&1; then
      set +f
      for _led_hfs_img in "${_led_work}/7z"/*.hfs "${_led_work}/7z"/*.hfsx "${_led_work}/7z"/*.iso; do
        if [ -f "$_led_hfs_img" ]; then
          mkdir -p "${_led_work}/7z_inner"
          "$_led_7z" x -y -o"${_led_work}/7z_inner" "$_led_hfs_img" >/dev/null 2>&1 || true
          _libscript_ext_copy_dmg_tree "${_led_work}/7z_inner" "$_led_dest"
          set -f
          rm -rf "$_led_work"
          return 0
        fi
      done
      set -f
      _libscript_ext_copy_dmg_tree "${_led_work}/7z" "$_led_dest"
      rm -rf "$_led_work"
      return 0
    fi
  fi

  _led_bsdtar=$(_libscript_ext_find_tool bsdtar || true)
  if [ -n "$_led_bsdtar" ]; then
    mkdir -p "${_led_work}/iso"
    if "$_led_bsdtar" -xf "$_led_arc" -C "${_led_work}/iso" 2>/dev/null; then
      _libscript_ext_copy_dmg_tree "${_led_work}/iso" "$_led_dest"
      rm -rf "$_led_work"
      return 0
    fi
  fi

  rm -rf "$_led_work"
  printf '[ERROR] Unable to extract .dmg image %s (requires hdiutil, libdmg-hfsplus, 7z, or bsdtar)\n' "$_led_arc" >&2
  return 1
}

# ## libscript_extract_msi
# Extracts a Windows Installer (.msi) package into dest_dir without installing system-wide.
libscript_extract_msi() {
  _lem_arc=$(_libscript_ext_abs_path "$1")
  _lem_dest="$2"
  mkdir -p "$_lem_dest"

  _lem_msiext=$(_libscript_ext_find_tool msiextract || _libscript_ext_find_tool msiextract.exe || true)
  if [ -n "$_lem_msiext" ]; then
    if "$_lem_msiext" -C "$_lem_dest" "$_lem_arc" >/dev/null 2>&1; then
      _libscript_ext_link_app_bins "$_lem_dest"
      return 0
    fi
  fi

  if command -v msiexec.exe >/dev/null 2>&1; then
    _lem_warc=$(cygpath -w "$_lem_arc" 2>/dev/null || printf '%s' "$_lem_arc")
    _lem_wdst=$(cygpath -w "$_lem_dest" 2>/dev/null || printf '%s' "$_lem_dest")
    if msiexec.exe /a "$_lem_warc" /qn "TARGETDIR=${_lem_wdst}" >/dev/null 2>&1; then
      return 0
    fi
  fi

  _lem_7z=$(_libscript_ext_find_tool 7z || _libscript_ext_find_tool 7za || true)
  if [ -n "$_lem_7z" ]; then
    if "$_lem_7z" x -y -o"$_lem_dest" "$_lem_arc" >/dev/null 2>&1; then
      return 0
    fi
  fi

  printf '[ERROR] Unable to extract .msi package %s (requires msiextract, msiexec.exe, or 7z)\n' "$_lem_arc" >&2
  return 1
}

# ## libscript_extract_deb
# Extracts a Debian binary package (.deb) into dest_dir without root privileges.
libscript_extract_deb() {
  _ledeb_arc=$(_libscript_ext_abs_path "$1")
  _ledeb_dest="$2"
  mkdir -p "$_ledeb_dest"

  if command -v dpkg-deb >/dev/null 2>&1; then
    if dpkg-deb -x "$_ledeb_arc" "$_ledeb_dest" >/dev/null 2>&1; then
      _libscript_ext_link_app_bins "$_ledeb_dest"
      return 0
    fi
  fi

  _ledeb_work="${TMPDIR:-/tmp}/ls_ext_deb_$$"
  rm -rf "$_ledeb_work"
  mkdir -p "$_ledeb_work"

  _ledeb_pack=$(_libscript_ext_find_tool ls-deb-pack || _libscript_ext_find_tool ls-deb-pack.exe || true)
  if [ -n "$_ledeb_pack" ]; then
    if "$_ledeb_pack" --extract "$_ledeb_arc" "$_ledeb_work" >/dev/null 2>&1; then
      set +f
      for _ledeb_dt in "${_ledeb_work}"/data.tar.*; do
        if [ -f "$_ledeb_dt" ]; then
          set -f
          libscript_extract_archive "$_ledeb_dt" "$_ledeb_dest"
          rm -rf "$_ledeb_work"
          _libscript_ext_link_app_bins "$_ledeb_dest"
          return 0
        fi
      done
      set -f
    fi
  fi

  if command -v ar >/dev/null 2>&1; then
    if (cd "$_ledeb_work" && ar x "$_ledeb_arc" >/dev/null 2>&1); then
      set +f
      for _ledeb_dt in "${_ledeb_work}"/data.tar.*; do
        if [ -f "$_ledeb_dt" ]; then
          set -f
          libscript_extract_archive "$_ledeb_dt" "$_ledeb_dest"
          rm -rf "$_ledeb_work"
          _libscript_ext_link_app_bins "$_ledeb_dest"
          return 0
        fi
      done
      set -f
    fi
  fi

  _ledeb_bsdtar=$(_libscript_ext_find_tool bsdtar || true)
  if [ -n "$_ledeb_bsdtar" ]; then
    if "$_ledeb_bsdtar" -xf "$_ledeb_arc" -C "$_ledeb_work" 2>/dev/null; then
      set +f
      for _ledeb_dt in "${_ledeb_work}"/data.tar.*; do
        if [ -f "$_ledeb_dt" ]; then
          set -f
          libscript_extract_archive "$_ledeb_dt" "$_ledeb_dest"
          rm -rf "$_ledeb_work"
          _libscript_ext_link_app_bins "$_ledeb_dest"
          return 0
        fi
      done
      set -f
    fi
  fi

  rm -rf "$_ledeb_work"
  printf '[ERROR] Unable to extract .deb package %s (requires dpkg-deb, ls-deb-pack, ar, or bsdtar)\n' "$_ledeb_arc" >&2
  return 1
}

# ## libscript_extract_rpm
# Extracts a Red Hat / Rocky / Fedora RPM v4 package (.rpm) into dest_dir without root privileges.
libscript_extract_rpm() {
  _lerpm_arc=$(_libscript_ext_abs_path "$1")
  _lerpm_dest="$2"
  mkdir -p "$_lerpm_dest"

  if command -v rpm2cpio >/dev/null 2>&1 && command -v cpio >/dev/null 2>&1; then
    if rpm2cpio "$_lerpm_arc" 2>/dev/null | (cd "$_lerpm_dest" && cpio -idmu 2>/dev/null); then
      _libscript_ext_link_app_bins "$_lerpm_dest"
      return 0
    fi
  fi

  _lerpm_pack=$(_libscript_ext_find_tool ls-rpm-pack || _libscript_ext_find_tool ls-rpm-pack.exe || true)
  if [ -n "$_lerpm_pack" ]; then
    _lerpm_work="${TMPDIR:-/tmp}/ls_ext_rpm_$$"
    rm -rf "$_lerpm_work"
    mkdir -p "$_lerpm_work"
    if "$_lerpm_pack" --extract-payload "$_lerpm_arc" "${_lerpm_work}/payload.cpio.gz" >/dev/null 2>&1; then
      if gzip -dc "${_lerpm_work}/payload.cpio.gz" > "${_lerpm_work}/payload.cpio" 2>/dev/null; then
        if "$_lerpm_pack" --unpack-cpio "${_lerpm_work}/payload.cpio" "$_lerpm_dest" >/dev/null 2>&1; then
          rm -rf "$_lerpm_work"
          _libscript_ext_link_app_bins "$_lerpm_dest"
          return 0
        fi
      fi
      if _libscript_ext_unpack_cpio_payload "${_lerpm_work}/payload.cpio.gz" "$_lerpm_dest"; then
        rm -rf "$_lerpm_work"
        _libscript_ext_link_app_bins "$_lerpm_dest"
        return 0
      fi
    fi
    rm -rf "$_lerpm_work"
  fi

  _lerpm_bsdtar=$(_libscript_ext_find_tool bsdtar || true)
  if [ -n "$_lerpm_bsdtar" ]; then
    if "$_lerpm_bsdtar" -xf "$_lerpm_arc" -C "$_lerpm_dest" 2>/dev/null; then
      _libscript_ext_link_app_bins "$_lerpm_dest"
      return 0
    fi
  fi

  _lerpm_7z=$(_libscript_ext_find_tool 7z || _libscript_ext_find_tool 7za || true)
  if [ -n "$_lerpm_7z" ]; then
    _lerpm_work="${TMPDIR:-/tmp}/ls_ext_rpm7z_$$"
    mkdir -p "$_lerpm_work"
    if "$_lerpm_7z" x -y -o"$_lerpm_work" "$_lerpm_arc" >/dev/null 2>&1; then
      set +f
      for _lerpm_cpio in "${_lerpm_work}"/*.cpio*; do
        if [ -f "$_lerpm_cpio" ]; then
          _libscript_ext_unpack_cpio_payload "$_lerpm_cpio" "$_lerpm_dest" || true
        fi
      done
      set -f
      rm -rf "$_lerpm_work"
      _libscript_ext_link_app_bins "$_lerpm_dest"
      return 0
    fi
    rm -rf "$_lerpm_work"
  fi

  printf '[ERROR] Unable to extract .rpm package %s (requires rpm2cpio+cpio, ls-rpm-pack, bsdtar, or 7z)\n' "$_lerpm_arc" >&2
  return 1
}

# ## libscript_extract_apk
# Extracts an Alpine Linux APKv2 multi-stream package (.apk) into dest_dir without root privileges.
libscript_extract_apk() {
  _leapk_arc=$(_libscript_ext_abs_path "$1")
  _leapk_dest="$2"
  mkdir -p "$_leapk_dest"

  _leapk_pack=$(_libscript_ext_find_tool ls-apk-pack || _libscript_ext_find_tool ls-apk-pack.exe || true)
  if [ -n "$_leapk_pack" ]; then
    if "$_leapk_pack" --extract "$_leapk_arc" "$_leapk_dest" >/dev/null 2>&1; then
      _libscript_ext_link_app_bins "$_leapk_dest"
      return 0
    fi
  fi

  if tar -xzf "$_leapk_arc" -C "$_leapk_dest" 2>/dev/null; then
    rm -f "${_leapk_dest}/.PKGINFO" "${_leapk_dest}/.pre-install" "${_leapk_dest}/.post-install" "${_leapk_dest}/.pre-deinstall" "${_leapk_dest}/.post-deinstall"
    set +f
    rm -f "${_leapk_dest}"/.SIGN.RSA.* 2>/dev/null || true
    set -f
    _libscript_ext_link_app_bins "$_leapk_dest"
    return 0
  fi

  printf '[ERROR] Unable to extract .apk package %s (requires ls-apk-pack or tar)\n' "$_leapk_arc" >&2
  return 1
}

# ## _libscript_ext_tar_with_strip
# Extracts a tar archive with optional --strip-components fallback for portable POSIX/BSD/GNU tar implementations.
_libscript_ext_tar_with_strip() {
  _lets_flag="$1"
  _lets_arc="$2"
  _lets_dest="$3"
  _lets_strip="${4:-0}"
  mkdir -p "$_lets_dest"
  if [ "${_lets_strip:-0}" -gt 0 ]; then
    if tar "$_lets_flag" "$_lets_arc" -C "$_lets_dest" "--strip-components=${_lets_strip}" 2>/dev/null; then
      return 0
    fi
  fi
  tar "$_lets_flag" "$_lets_arc" -C "$_lets_dest"
}

# ## libscript_extract_archive
# Extracts any supported archive or native OS installer (.tar.*, .zip, .7z, .pkg, .dmg, .msi) idempotently into dest_dir.
libscript_extract_archive() {
  _lea_arc="${1:-}"
  _lea_dest="${2:-}"
  _lea_strip="${3:-0}"
  _lea_hint="${4:-}"

  if [ -z "$_lea_arc" ] || [ -z "$_lea_dest" ]; then
    printf '[ERROR] Usage: libscript_extract_archive <archive> <dest_dir> [strip_components] [url_or_hint]\n' >&2
    return 1
  fi
  if [ ! -e "$_lea_arc" ]; then
    printf '[ERROR] Archive path does not exist: %s\n' "$_lea_arc" >&2
    return 1
  fi

  mkdir -p "$_lea_dest"
  _lea_fmt=$(_libscript_ext_detect_format "$_lea_arc" "$_lea_hint")

  case "$_lea_fmt" in
    tar.gz) _libscript_ext_tar_with_strip '-xzf' "$_lea_arc" "$_lea_dest" "$_lea_strip" ;;
    tar.xz) _libscript_ext_tar_with_strip '-xJf' "$_lea_arc" "$_lea_dest" "$_lea_strip" ;;
    tar.bz2) _libscript_ext_tar_with_strip '-xjf' "$_lea_arc" "$_lea_dest" "$_lea_strip" ;;
    tar.zst)
      if command -v zstd >/dev/null 2>&1; then
        zstd -dc "$_lea_arc" | tar -xf - -C "$_lea_dest"
      else
        _libscript_ext_tar_with_strip '-xf' "$_lea_arc" "$_lea_dest" "$_lea_strip"
      fi
      ;;
    tar) _libscript_ext_tar_with_strip '-xf' "$_lea_arc" "$_lea_dest" "$_lea_strip" ;;
    zip)
      if command -v unzip >/dev/null 2>&1; then
        unzip -q -o "$_lea_arc" -d "$_lea_dest"
      elif _lea_7z=$(_libscript_ext_find_tool 7z || _libscript_ext_find_tool 7za || true) && [ -n "$_lea_7z" ]; then
        "$_lea_7z" x -y -o"$_lea_dest" "$_lea_arc" >/dev/null
      else
        tar -xf "$_lea_arc" -C "$_lea_dest"
      fi
      ;;
    7z)
      _lea_7z=$(_libscript_ext_find_tool 7z || _libscript_ext_find_tool 7za || true)
      if [ -n "$_lea_7z" ]; then
        "$_lea_7z" x -y -o"$_lea_dest" "$_lea_arc" >/dev/null
      else
        tar -xf "$_lea_arc" -C "$_lea_dest"
      fi
      ;;
    pkg) libscript_extract_pkg "$_lea_arc" "$_lea_dest" ;;
    dmg) libscript_extract_dmg "$_lea_arc" "$_lea_dest" ;;
    msi) libscript_extract_msi "$_lea_arc" "$_lea_dest" ;;
    deb) libscript_extract_deb "$_lea_arc" "$_lea_dest" ;;
    rpm) libscript_extract_rpm "$_lea_arc" "$_lea_dest" ;;
    apk) libscript_extract_apk "$_lea_arc" "$_lea_dest" ;;
    *)
      if tar -xf "$_lea_arc" -C "$_lea_dest" 2>/dev/null; then
        return 0
      fi
      return 2
      ;;
  esac
}

STACK="${STACK%"${THIS_FILE}":}"
export STACK
if [ -n "${_ext_caller_dir:-}" ]; then SCRIPT_DIR="${_ext_caller_dir}"; fi
if [ -n "${_ext_caller_this:-}" ]; then THIS_FILE="${_ext_caller_this}"; fi
_ext_run_cli=0
[ "${_ext_was_sourced}" = '0' ] && _ext_run_cli=1
unset SCRIPT_NAME _ext_caller_this _ext_caller_dir _ext_was_sourced || true

if [ "${_ext_run_cli}" = '1' ]; then
  unset _ext_run_cli || true
  if [ "${1:-}" = '--help' ] || [ "${1:-}" = '-h' ]; then
    printf '%s\n' 'Usage: extract.sh <archive> <dest_dir> [strip_components] [url_or_hint]'
    exit 0
  fi
  libscript_extract_archive "$@"
fi
unset _ext_run_cli || true
