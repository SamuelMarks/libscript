#!/bin/sh
# ## Overview
# Universal dependency license harvester and bundler for LibScript installers (.rtf, .txt, .html, UDIF SLA, licenses_manifest.json).
#
# ## Usage
# ./synthesis/msi/harvest_licenses.sh <TARGET_DIR_OR_PLAN> [--out-dir <dir>] [--format <rtf|txt|html|sla|all>] [--force]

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

TARGET_INPUT=''
OUT_DIR=''
FORMAT='all'
FORCE=0

# ## show_help
# Prints usage and options documentation to standard output.
show_help() {
  printf 'Usage: %s <TARGET_DIR_OR_PLAN> [OPTIONS]\n\n' "$(basename "$THIS_FILE")"
  printf 'Options:\n'
  printf '  --out-dir <dir>   Output directory for harvested license assets (default: <target>/licenses)\n'
  printf '  --format <type>   Format to generate: rtf, txt, html, sla, dep5, or all (default: all)\n'
  printf '  --force           Regenerate licenses even if stamp file exists\n'
  printf '  --help, -h        Show this help text\n'
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --out-dir|--output-dir)
      OUT_DIR="$2"
      shift 2
      ;;
    --out-dir=*|--output-dir=*)
      OUT_DIR="${1#*=}"
      shift
      ;;
    --manifest)
      TARGET_INPUT="$2"
      shift 2
      ;;
    --manifest=*)
      TARGET_INPUT="${1#*=}"
      shift
      ;;
    --format)
      FORMAT="$2"
      shift 2
      ;;
    --format=*)
      FORMAT="${1#*=}"
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --help|-h)
      show_help
      ;;
    -*)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
    *)
      if [ -z "$TARGET_INPUT" ]; then
        TARGET_INPUT="$1"
        shift
      else
        printf '[ERROR] Unexpected argument: %s\n' "$1" >&2
        exit 1
      fi
      ;;
  esac
done

case "$FORMAT" in
  rtf|txt|html|sla|dep5|all) ;;
  *)
    printf '[ERROR] Invalid --format "%s" (expected rtf, txt, html, sla, dep5, or all)\n' "$FORMAT" >&2
    exit 1
    ;;
esac

if [ -z "$TARGET_INPUT" ]; then
  printf '[ERROR] Missing required target directory or execution plan argument.\n' >&2
  printf 'Run %s --help for usage.\n' "$(basename "$THIS_FILE")" >&2
  exit 1
fi

if [ -d "$TARGET_INPUT" ]; then
  TARGET_PATH=$(cd -- "$TARGET_INPUT" && pwd)
elif [ -f "$TARGET_INPUT" ]; then
  _dir=$(cd -- "$(dirname -- "$TARGET_INPUT")" && pwd)
  _file=$(basename -- "$TARGET_INPUT")
  TARGET_PATH="$_dir/$_file"
else
  printf '[ERROR] Target input does not exist: %s\n' "$TARGET_INPUT" >&2
  exit 1
fi

if [ -z "$OUT_DIR" ]; then
  if [ -d "$TARGET_PATH" ]; then
    OUT_DIR="$TARGET_PATH/licenses"
  else
    OUT_DIR="$(dirname -- "$TARGET_PATH")/licenses"
  fi
fi

STAMP_FILE="$OUT_DIR/.stamp.licenses_harvested"
if [ "$FORCE" -eq 0 ] && [ -f "$STAMP_FILE" ] && [ -f "$OUT_DIR/licenses_manifest.json" ]; then
  _prev_fmt=$(cat "$STAMP_FILE" 2>/dev/null || printf '')
  if [ "$_prev_fmt" = 'all' ] || [ "$_prev_fmt" = "$FORMAT" ]; then
    printf '[INFO] Licenses already harvested and up-to-date at: %s\n' "$OUT_DIR"
    exit 0
  fi
fi

mkdir -p "$OUT_DIR"
CANONICAL_LICENSES_DIR="${LIBSCRIPT_ROOT_DIR}/../cc0-assets/libscript/synthesis/msi/licenses"
if [ ! -d "$CANONICAL_LICENSES_DIR" ] && [ -d "${LIBSCRIPT_ROOT_DIR}/cc0-assets/libscript/synthesis/msi/licenses" ]; then
  CANONICAL_LICENSES_DIR="${LIBSCRIPT_ROOT_DIR}/cc0-assets/libscript/synthesis/msi/licenses"
fi

TMP_DIR="${OUT_DIR}/.tmp_harvest_$$"
mkdir -p "$TMP_DIR"

# ## cleanup
# Removes temporary workspace directory upon script termination.
cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT INT TERM

# ## resolve_spdx_file
# Locates the best matching canonical license file for a given SPDX identifier.
resolve_spdx_file() {
  _spdx="$1"
  if [ -f "$CANONICAL_LICENSES_DIR/${_spdx}.txt" ]; then
    printf '%s\n' "$CANONICAL_LICENSES_DIR/${_spdx}.txt"
    return 0
  fi
  for _token in $_spdx; do
    case "$_token" in
      OR|AND|\(|\)) continue ;;
      *)
        if [ -f "$CANONICAL_LICENSES_DIR/${_token}.txt" ]; then
          printf '%s\n' "$CANONICAL_LICENSES_DIR/${_token}.txt"
          return 0
        fi
        ;;
    esac
  done
  if [ -f "$CANONICAL_LICENSES_DIR/MIT.txt" ]; then
    printf '%s\n' "$CANONICAL_LICENSES_DIR/MIT.txt"
    return 0
  fi
  return 1
}

# ## html_escape
# Escapes &, <, >, and " characters for safe HTML output.
html_escape() {
  sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g'
}

# ## convert_to_rtf
# Idempotently converts a plain-text license file to a WiX/Installer.app-compatible RTF document.
convert_to_rtf() {
  _src_txt="$1"
  _dst_rtf="$2"
  _title="$3"
  _spdx="$4"
  {
    printf '{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Courier;}}\\fs20\n'
    printf '{\\b Software License Agreement: %s}\\par\n' "$_title"
    printf '{\\b SPDX License Identifier: %s}\\par\n' "$_spdx"
    printf '%s\n' '--------------------------------------------------------------------------------\par'
    sed 's/\\/\\\\/g; s/{/\\{/g; s/}/\\}/g; s/$/\\par/' "$_src_txt"
    printf '}\n'
  } > "$_dst_rtf"
}

# ## convert_to_html
# Converts a plain-text component license file to a darkAqua-aware UTF-8 HTML5 document for macOS productbuild.
convert_to_html() {
  _src_txt="$1"
  _dst_html="$2"
  _title="$3"
  _spdx="$4"
  _esc_title=$(printf '%s' "$_title" | html_escape)
  _esc_spdx=$(printf '%s' "$_spdx" | html_escape)
  {
    printf '<!DOCTYPE html>\n<html lang="en">\n<head>\n<meta charset="UTF-8" />\n'
    printf '<title>Software License Agreement — %s</title>\n' "$_esc_title"
    printf '<style>\n'
    printf ':root { color-scheme: light dark; }\n'
    printf 'body { font-family: -apple-system, BlinkMacSystemFont, "Helvetica Neue", Arial, sans-serif; font-size: 13px; line-height: 1.5; margin: 16px; color: #1d1d1f; background: transparent; }\n'
    printf '@media (prefers-color-scheme: dark) { body { color: #f5f5f7; } pre { background: rgba(255,255,255,0.06); border-color: rgba(255,255,255,0.16); } .badge { background: rgba(10,132,255,0.22); color: #64d2ff; } }\n'
    printf 'h1 { font-size: 17px; margin: 0 0 6px 0; }\n'
    printf '.badge { display: inline-block; padding: 2px 8px; border-radius: 4px; font-size: 11px; font-weight: 600; background: #e8f0fe; color: #0b57d0; margin-bottom: 12px; }\n'
    printf 'pre { white-space: pre-wrap; word-wrap: break-word; font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, monospace; font-size: 11.5px; padding: 12px; border-radius: 6px; background: rgba(0,0,0,0.04); border: 1px solid rgba(0,0,0,0.12); }\n'
    printf '</style>\n</head>\n<body>\n'
    printf '<h1>Software License Agreement: %s</h1>\n' "$_esc_title"
    printf '<div class="badge">SPDX: %s</div>\n<pre>' "$_esc_spdx"
    html_escape < "$_src_txt"
    printf '</pre>\n</body>\n</html>\n'
  } > "$_dst_html"
}

# ## encode_file_base64
# Base64-encodes a file into a single continuous ASCII line without external Python/Perl dependencies.
encode_file_base64() {
  _b64_in="$1"
  if command -v base64 >/dev/null 2>&1; then
    base64 < "$_b64_in" | tr -d '\r\n '
  elif command -v openssl >/dev/null 2>&1; then
    openssl base64 -in "$_b64_in" | tr -d '\r\n '
  else
    awk '
      BEGIN {
        b64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        for (i = 0; i < 256; i++) ord[sprintf("%c", i)] = i
        raw = ""
      }
      { raw = raw $0 "\n" }
      END {
        len = length(raw)
        out = ""
        for (i = 1; i <= len; i += 3) {
          b1 = ord[substr(raw, i, 1)]
          b2 = (i + 1 <= len) ? ord[substr(raw, i + 1, 1)] : 0
          b3 = (i + 2 <= len) ? ord[substr(raw, i + 2, 1)] : 0
          n = b1 * 65536 + b2 * 256 + b3
          c1 = int(n / 262144) % 64
          c2 = int(n / 4096) % 64
          c3 = int(n / 64) % 64
          c4 = n % 64
          out = out substr(b64, c1 + 1, 1) substr(b64, c2 + 1, 1)
          out = out ((i + 1 <= len) ? substr(b64, c3 + 1, 1) : "=")
          out = out ((i + 2 <= len) ? substr(b64, c4 + 1, 1) : "=")
        }
        printf "%s", out
      }
    ' "$_b64_in"
  fi
}

# ## write_udif_sla
# Emits Apple UDIF Software License Agreement definitions (sla_license.plist and sla.r) from consolidated license text.
write_udif_sla() {
  _cons_txt="$1"
  _plist_out="$2"
  _rez_out="$3"
  _b64_text=$(encode_file_base64 "$_cons_txt")
  cat << EOF_PLIST > "$_plist_out"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>LPic</key>
  <array>
    <dict>
      <key>Attributes</key>
      <string>0x0000</string>
      <key>Data</key>
      <data>AAIAEQADAAEAAAACAAAIAwAAAQQAAAQF</data>
      <key>ID</key>
      <string>5000</string>
      <key>Name</key>
      <string></string>
    </dict>
  </array>
  <key>STR#</key>
  <array>
    <dict>
      <key>Attributes</key>
      <string>0x0000</string>
      <key>Data</key>
      <data>AAYNRW5nbGlzaAVBZ3JlZQdEaXNhZ3JlZQVQcmludAdTYXZlLi4uLElmIHlvdSBhZ3JlZSB0byB0aGUgdGVybXMsIGNsaWNrICJBZ3JlZSIu</data>
      <key>ID</key>
      <string>5000</string>
      <key>Name</key>
      <string>English</string>
    </dict>
  </array>
  <key>TEXT</key>
  <array>
    <dict>
      <key>Attributes</key>
      <string>0x0000</string>
      <key>Data</key>
      <data>${_b64_text}</data>
      <key>ID</key>
      <string>5000</string>
      <key>Name</key>
      <string>English</string>
    </dict>
  </array>
</dict>
</plist>
EOF_PLIST

  {
    printf 'data '\''LPic'\'' (5000) {\n'
    printf '  $"0002 0011 0003 0001 0000 0000 0002 0000"\n'
    printf '  $"0008 0003 0000 0001 0004 0000 0004 0005"\n'
    printf '};\n\n'
    printf 'resource '\''STR#'\'' (5000, "English") {\n'
    printf '  {\n'
    printf '    "English",\n'
    printf '    "Agree",\n'
    printf '    "Disagree",\n'
    printf '    "Print",\n'
    printf '    "Save...",\n'
    printf '    "If you agree to the terms of this Software License Agreement, click Agree to mount the disk image. If you do not agree, click Disagree."\n'
    printf '  }\n'
    printf '};\n'
  } > "$_rez_out"
}

ITEMS_JSON="$TMP_DIR/items.json"
printf '[]' > "$ITEMS_JSON"

if [ -f "$TARGET_PATH" ] && case "$TARGET_PATH" in *.json) true ;; *) false ;; esac; then
  if grep -q '"stages"' "$TARGET_PATH" 2>/dev/null; then
    jq '[.stages[].tasks[] | {name: .name, component: .component, license: (.license // "MIT")}]' "$TARGET_PATH" > "$ITEMS_JSON"
  fi
fi

PKG_JSON=''
if [ -d "$TARGET_PATH" ] && [ -f "$TARGET_PATH/packaging.json" ]; then
  PKG_JSON="$TARGET_PATH/packaging.json"
elif [ -f "$TARGET_PATH" ] && [ "$(basename "$TARGET_PATH")" = 'packaging.json' ]; then
  PKG_JSON="$TARGET_PATH"
fi

if [ -n "$PKG_JSON" ] && [ -f "$PKG_JSON" ]; then
  _has_bundled=$(jq 'if .branding.bundled_licenses then 1 else 0 end' "$PKG_JSON" 2>/dev/null || printf '0')
  if [ "$_has_bundled" = '1' ]; then
    jq '.branding.bundled_licenses | map({
      name: .component,
      title: .title,
      spdx: .spdx_id,
      license_file: (.license_file // ""),
      mandatory: (if .mandatory == false then false else true end)
    })' "$PKG_JSON" > "$ITEMS_JSON"
  fi
fi

MAN_JSON=''
if [ -d "$TARGET_PATH" ] && [ -f "$TARGET_PATH/manifest.json" ]; then
  MAN_JSON="$TARGET_PATH/manifest.json"
elif [ -f "$TARGET_PATH" ] && [ "$(basename "$TARGET_PATH")" = 'manifest.json' ]; then
  MAN_JSON="$TARGET_PATH"
fi

if [ -n "$MAN_JSON" ] && [ -f "$MAN_JSON" ]; then
  _self_name=$(jq -r '.name // "app"' "$MAN_JSON")
  _self_title=$(jq -r '.title // .name // "Application"' "$MAN_JSON")
  _self_spdx=$(jq -r '.license // "Proprietary"' "$MAN_JSON")

  if ! jq -e --arg name "$_self_name" 'any(.[]; .name == $name)' "$ITEMS_JSON" >/dev/null 2>&1; then
    jq --arg name "$_self_name" \
       --arg title "$_self_title" \
       --arg spdx "$_self_spdx" \
       '. += [{name: $name, title: $title, spdx: $spdx, mandatory: true}]' \
       "$ITEMS_JSON" > "$TMP_DIR/tmp_items.json" && mv "$TMP_DIR/tmp_items.json" "$ITEMS_JSON"
  fi

  _reqs=$(jq -r '.requires[]? // empty' "$MAN_JSON")
  for req in $_reqs; do
    _req_man=''
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/${req}/manifest.json" ]; then
      _req_man="${LIBSCRIPT_ROOT_DIR}/_lib/${req}/manifest.json"
    elif [ -f "${LIBSCRIPT_ROOT_DIR}/engine/common/${req}/manifest.json" ]; then
      _req_man="${LIBSCRIPT_ROOT_DIR}/engine/common/${req}/manifest.json"
    else
      _req_man=$(find "${LIBSCRIPT_ROOT_DIR}/_lib" -name 'manifest.json' -path "*/${req}/manifest.json" | head -n 1)
    fi

    if [ -n "$_req_man" ] && [ -f "$_req_man" ]; then
      _req_name=$(jq -r '.name' "$_req_man")
      _req_title=$(jq -r '.title // .name' "$_req_man")
      _req_spdx=$(jq -r '.license // "MIT"' "$_req_man")
      _req_lic_file=$(jq -r '.license_file // ""' "$_req_man")

      if ! jq -e --arg name "$_req_name" 'any(.[]; .name == $name)' "$ITEMS_JSON" >/dev/null 2>&1; then
        jq --arg name "$_req_name" \
           --arg title "$_req_title" \
           --arg spdx "$_req_spdx" \
           --arg lic_file "$_req_lic_file" \
           '. += [{name: $name, title: $title, spdx: $spdx, license_file: $lic_file, mandatory: true}]' \
           "$ITEMS_JSON" > "$TMP_DIR/tmp_items.json" && mv "$TMP_DIR/tmp_items.json" "$ITEMS_JSON"
      fi
    fi
  done
fi

if [ -n "$PKG_JSON" ] && [ -f "$PKG_JSON" ]; then
  _chained=$(jq -r '.chained_packages[]?.component // empty' "$PKG_JSON" 2>/dev/null || true)
  for comp in $_chained; do
    _comp_man=''
    if [ -f "${LIBSCRIPT_ROOT_DIR}/_lib/${comp}/manifest.json" ]; then
      _comp_man="${LIBSCRIPT_ROOT_DIR}/_lib/${comp}/manifest.json"
    else
      _comp_man=$(find "${LIBSCRIPT_ROOT_DIR}/_lib" -name 'manifest.json' -path "*/${comp}/manifest.json" | head -n 1)
    fi

    if [ -n "$_comp_man" ] && [ -f "$_comp_man" ]; then
      _req_name=$(jq -r '.name' "$_comp_man")
      _req_title=$(jq -r '.title // .name' "$_comp_man")
      _req_spdx=$(jq -r '.license // "MIT"' "$_comp_man")
      _req_lic_file=$(jq -r '.license_file // ""' "$_comp_man")

      if ! jq -e --arg name "$_req_name" 'any(.[]; .name == $name)' "$ITEMS_JSON" >/dev/null 2>&1; then
        jq --arg name "$_req_name" \
           --arg title "$_req_title" \
           --arg spdx "$_req_spdx" \
           --arg lic_file "$_req_lic_file" \
           '. += [{name: $name, title: $title, spdx: $spdx, license_file: $lic_file, mandatory: true}]' \
           "$ITEMS_JSON" > "$TMP_DIR/tmp_items.json" && mv "$TMP_DIR/tmp_items.json" "$ITEMS_JSON"
      fi
    fi
  done
fi

FINAL_LICENSES_JSON="$TMP_DIR/final_licenses.json"
printf '[]' > "$FINAL_LICENSES_JSON"
CONS_TXT_WORK="$TMP_DIR/consolidated_license.txt"
CONS_HTML_BODY="$TMP_DIR/consolidated_body.html"
CONS_HTML_TOC="$TMP_DIR/consolidated_toc.html"
DEP5_WORK="$TMP_DIR/debian_copyright"
SPDX_ACCUM=''
: > "$CONS_TXT_WORK"
: > "$CONS_HTML_BODY"
: > "$CONS_HTML_TOC"
_dep5_upstream=$(basename -- "$TARGET_PATH")
if [ -n "$PKG_JSON" ] && [ -f "$PKG_JSON" ]; then
  _dep5_cand=$(jq -r '.title // .app_title // .name // .app_id // empty' "$PKG_JSON" 2>/dev/null || printf '')
  [ -n "$_dep5_cand" ] && _dep5_upstream="$_dep5_cand"
fi
{
  printf 'Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/\n'
  printf 'Upstream-Name: %s\n' "$_dep5_upstream"
  printf 'Source: https://github.com/SamuelMarks/libscript\n\n'
} > "$DEP5_WORK"

_item_count=$(jq 'length' "$ITEMS_JSON")
printf '[INFO] Harvesting licenses for %s components (format=%s)...\n' "$_item_count" "$FORMAT"

_idx=0
while [ "$_idx" -lt "$_item_count" ]; do
  _name=$(jq -r ".[$_idx].name" "$ITEMS_JSON")
  _title=$(jq -r ".[$_idx].title // .[$_idx].name" "$ITEMS_JSON")
  _spdx=$(jq -r ".[$_idx].spdx // .[$_idx].license // \"MIT\"" "$ITEMS_JSON")
  _custom_file=$(jq -r ".[$_idx].license_file // \"\"" "$ITEMS_JSON")
  _mandatory=$(jq -r "if .[$_idx].mandatory == false then false else true end" "$ITEMS_JSON")

  _safe_id=$(printf '%s' "$_name" | tr -c 'a-zA-Z0-9_' '_')
  _work_txt="$TMP_DIR/${_safe_id}_license.txt"
  _txt_out="$OUT_DIR/${_safe_id}_license.txt"
  _rtf_out="$OUT_DIR/${_safe_id}_license.rtf"
  _html_out="$OUT_DIR/${_safe_id}_license.html"

  _src_file=''
  if [ -n "$_custom_file" ] && [ -f "$_custom_file" ]; then
    _src_file="$_custom_file"
  elif [ -n "$_custom_file" ] && [ -f "$LIBSCRIPT_ROOT_DIR/$_custom_file" ]; then
    _src_file="$LIBSCRIPT_ROOT_DIR/$_custom_file"
  elif [ -n "$_custom_file" ] && [ -f "$CANONICAL_LICENSES_DIR/$(basename "$_custom_file")" ]; then
    _src_file="$CANONICAL_LICENSES_DIR/$(basename "$_custom_file")"
  else
    _src_file=$(resolve_spdx_file "$_spdx" || printf '')
  fi

  if [ -n "$_src_file" ] && [ -f "$_src_file" ]; then
    {
      printf '================================================================================\n'
      printf 'Software License Agreement: %s (%s)\n' "$_title" "$_name"
      printf 'SPDX License Identifier: %s\n' "$_spdx"
      printf '================================================================================\n\n'
      cat "$_src_file"
      printf '\n'
    } > "$_work_txt"
  else
    {
      printf '================================================================================\n'
      printf 'Software License Agreement: %s (%s)\n' "$_title" "$_name"
      printf 'SPDX License Identifier: %s\n' "$_spdx"
      printf '================================================================================\n\n'
      printf 'This component is distributed under the terms of the %s license.\n' "$_spdx"
      printf 'Please refer to upstream source documentation for full legal text.\n\n'
    } > "$_work_txt"
  fi

  cat "$_work_txt" >> "$CONS_TXT_WORK"
  printf '\n' >> "$CONS_TXT_WORK"

  if [ -z "$SPDX_ACCUM" ]; then
    SPDX_ACCUM="$_spdx"
  else
    case " $SPDX_ACCUM " in
      *" $_spdx "*) ;;
      *) SPDX_ACCUM="${SPDX_ACCUM} AND ${_spdx}" ;;
    esac
  fi
  {
    printf 'Files: opt/libscript/%s/*\n' "$_name"
    printf 'Copyright: Upstream Contributors (%s)\n' "$_title"
    printf 'License: %s\n' "$_spdx"
    awk '{ if ($0 == "") print " ."; else print " " $0 }' "$_work_txt"
    printf '\n'
  } >> "$DEP5_WORK"

  _esc_t=$(printf '%s' "$_title" | html_escape)
  _esc_s=$(printf '%s' "$_spdx" | html_escape)
  _mand_lbl='Required'
  [ "$_mandatory" = 'false' ] && _mand_lbl='Optional'
  printf '<li><a href="#lic-%s">%s</a> <span class="badge">%s</span> <small>(%s)</small></li>\n' "$_safe_id" "$_esc_t" "$_esc_s" "$_mand_lbl" >> "$CONS_HTML_TOC"
  {
    printf '<section id="lic-%s">\n<h2>%s <span class="badge">%s</span></h2>\n<pre>' "$_safe_id" "$_esc_t" "$_esc_s"
    html_escape < "$_work_txt"
    printf '</pre>\n</section>\n'
  } >> "$CONS_HTML_BODY"

  case "$FORMAT" in
    txt)
      cp -f "$_work_txt" "$_txt_out"
      rm -f "$_rtf_out" "$_html_out"
      ;;
    rtf)
      convert_to_rtf "$_work_txt" "$_rtf_out" "$_title" "$_spdx"
      rm -f "$_txt_out" "$_html_out"
      ;;
    html)
      convert_to_html "$_work_txt" "$_html_out" "$_title" "$_spdx"
      rm -f "$_txt_out" "$_rtf_out"
      ;;
    sla|dep5)
      rm -f "$_txt_out" "$_rtf_out" "$_html_out"
      ;;
    all)
      cp -f "$_work_txt" "$_txt_out"
      convert_to_rtf "$_work_txt" "$_rtf_out" "$_title" "$_spdx"
      convert_to_html "$_work_txt" "$_html_out" "$_title" "$_spdx"
      ;;
  esac

  _rel_txt="licenses/${_safe_id}_license.txt"
  _rel_rtf="licenses/${_safe_id}_license.rtf"
  _rel_html="licenses/${_safe_id}_license.html"

  jq \
    --arg name "$_safe_id" \
    --arg title "$_title" \
    --arg spdx "$_spdx" \
    --arg rtf "$_rel_rtf" \
    --arg txt "$_rel_txt" \
    --arg html "$_rel_html" \
    --arg prop "LICENSE_ACCEPTED_${_safe_id}" \
    --argjson mand "$_mandatory" \
    '. += [{
      name: $name,
      title: $title,
      spdx: $spdx,
      rtf_file: $rtf,
      txt_file: $txt,
      html_file: $html,
      property_id: $prop,
      mandatory: $mand
    }]' "$FINAL_LICENSES_JSON" > "$TMP_DIR/tmp_final.json" && mv "$TMP_DIR/tmp_final.json" "$FINAL_LICENSES_JSON"

  _idx=$((_idx + 1))
done

if [ ! -s "$CONS_TXT_WORK" ]; then
  printf 'Software License Agreement\nSPDX License Identifier: MIT\n' > "$CONS_TXT_WORK"
fi

if [ "$FORMAT" = 'txt' ] || [ "$FORMAT" = 'sla' ] || [ "$FORMAT" = 'all' ]; then
  cp -f "$CONS_TXT_WORK" "$OUT_DIR/consolidated_license.txt"
fi
if [ "$FORMAT" = 'rtf' ] || [ "$FORMAT" = 'all' ]; then
  convert_to_rtf "$CONS_TXT_WORK" "$OUT_DIR/consolidated_license.rtf" 'Consolidated Stack Licenses' 'Multiple'
fi
if [ "$FORMAT" = 'html' ] || [ "$FORMAT" = 'all' ]; then
  {
    printf '<!DOCTYPE html>\n<html lang="en">\n<head>\n<meta charset="UTF-8" />\n'
    printf '<title>Consolidated Software License Agreements</title>\n<style>\n'
    printf ':root { color-scheme: light dark; }\n'
    printf 'body { font-family: -apple-system, BlinkMacSystemFont, "Helvetica Neue", Arial, sans-serif; font-size: 13px; line-height: 1.5; margin: 16px; color: #1d1d1f; background: transparent; }\n'
    printf '@media (prefers-color-scheme: dark) { body { color: #f5f5f7; } a { color: #64d2ff; } pre { background: rgba(255,255,255,0.06); border-color: rgba(255,255,255,0.16); } .badge { background: rgba(10,132,255,0.22); color: #64d2ff; } }\n'
    printf 'h1 { font-size: 18px; margin: 0 0 8px 0; } h2 { font-size: 15px; margin: 18px 0 6px 0; }\n'
    printf '.badge { display: inline-block; padding: 1px 7px; border-radius: 4px; font-size: 11px; font-weight: 600; background: #e8f0fe; color: #0b57d0; }\n'
    printf 'pre { white-space: pre-wrap; word-wrap: break-word; font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, monospace; font-size: 11.5px; padding: 12px; border-radius: 6px; background: rgba(0,0,0,0.04); border: 1px solid rgba(0,0,0,0.12); }\n'
    printf '</style>\n</head>\n<body>\n'
    printf '<h1>Software License Agreements (%s Components)</h1>\n' "$_item_count"
    printf '<p>By continuing with installation, you acknowledge and accept the software license agreements for all bundled components listed below:</p>\n<ul>\n'
    cat "$CONS_HTML_TOC"
    printf '</ul>\n<hr />\n'
    cat "$CONS_HTML_BODY"
    printf '</body>\n</html>\n'
  } > "$OUT_DIR/consolidated_license.html"
fi
if [ "$FORMAT" = 'sla' ] || [ "$FORMAT" = 'all' ]; then
  write_udif_sla "$CONS_TXT_WORK" "$OUT_DIR/sla_license.plist" "$OUT_DIR/sla.r"
fi
[ -z "$SPDX_ACCUM" ] && SPDX_ACCUM='MIT'
if [ "$FORMAT" = 'dep5' ] || [ "$FORMAT" = 'all' ]; then
  if [ "$_item_count" -eq 0 ]; then
    {
      printf 'Files: *\nCopyright: LibScript Contributors\nLicense: MIT\n'
      printf ' Permission is hereby granted, free of charge, to any person obtaining a copy.\n'
    } >> "$DEP5_WORK"
  fi
  cp -f "$DEP5_WORK" "$OUT_DIR/debian_copyright"
  printf '%s\n' "$SPDX_ACCUM" > "$OUT_DIR/spdx_expression.txt"
fi

jq -n \
  --arg target "$TARGET_PATH" \
  --arg format "$FORMAT" \
  --arg count "$_item_count" \
  --arg spdx_expr "$SPDX_ACCUM" \
  --slurpfile items "$FINAL_LICENSES_JSON" \
  '{
    target: $target,
    format: $format,
    count: ($count | tonumber),
    spdx_expression: $spdx_expr,
    consolidated_txt: "licenses/consolidated_license.txt",
    consolidated_rtf: "licenses/consolidated_license.rtf",
    consolidated_html: "licenses/consolidated_license.html",
    debian_copyright: "licenses/debian_copyright",
    sla_plist: "licenses/sla_license.plist",
    sla_r: "licenses/sla.r",
    licenses: $items[0]
  }' > "$OUT_DIR/licenses_manifest.json"

printf '%s\n' "$FORMAT" > "$STAMP_FILE"

printf '[INFO] Successfully harvested %s licenses into %s\n' "$_item_count" "$OUT_DIR"
printf '[INFO] Manifest written to %s/licenses_manifest.json\n' "$OUT_DIR"
