#!/bin/sh
# ## Overview
# Zero-dependency macOS branding synthesizer generating valid RGBA PNG backgrounds (Aqua light,
# darkAqua, Finder DMG canvas), Apple .icns icon containers (ic07/ic08), localized Resources/en.lproj
# HTML/RTF documents, and UDIF SLA definitions from packaging.json without Python or ImageMagick.
#
# ## Usage
# ./synthesis/macos/synthesize_branding.sh <path_to_packaging.json_or_dir> [--output-dir DIR] [--force]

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

TARGET_SPEC=''
OUTPUT_DIR=''
FORCE=0

# ## show_help
# Displays CLI usage instructions for macOS branding synthesis.
show_help() {
  printf 'Usage: %s <path_to_packaging.json_or_dir> [--output-dir DIR] [--force]\n' "$(basename "$THIS_FILE")"
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) show_help ;;
    --output-dir|-o) OUTPUT_DIR="$2"; shift 2 ;;
    --output-dir=*) OUTPUT_DIR="${1#*=}"; shift ;;
    --force) FORCE=1; shift ;;
    -*)
      printf '[ERROR] Unknown option: %s\n' "$1" >&2
      exit 1
      ;;
    *)
      if [ -z "$TARGET_SPEC" ]; then
        TARGET_SPEC="$1"
      elif [ -z "$OUTPUT_DIR" ]; then
        OUTPUT_DIR="$1"
      fi
      shift
      ;;
  esac
done

if [ -z "$TARGET_SPEC" ]; then
  printf '[ERROR] No stack directory or packaging.json specified\n' >&2
  exit 1
fi

PKG_JSON="$TARGET_SPEC"
if [ -d "$TARGET_SPEC" ]; then
  PKG_JSON="${TARGET_SPEC}/packaging.json"
fi
if [ ! -f "$PKG_JSON" ]; then
  printf '[ERROR] packaging.json not found at: %s\n' "$PKG_JSON" >&2
  exit 1
fi

if [ -z "$OUTPUT_DIR" ]; then
  OUTPUT_DIR="$(dirname "$PKG_JSON")/assets"
fi
mkdir -p "$OUTPUT_DIR" "${OUTPUT_DIR}/Resources/en.lproj"

if ! command -v jq >/dev/null 2>&1; then
  "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install jq latest >/dev/null 2>&1 || true
fi

# ## compute_sha256_file
# Computes 64-character SHA-256 hex digest of a file.
compute_sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$1" | awk '{print $NF}'
  else
    wc -c < "$1" | tr -d ' '
  fi
}

SPEC_HASH=$(compute_sha256_file "$PKG_JSON")
STAMP_FILE="${OUTPUT_DIR}/.stamp.macos_branding"
if [ "$FORCE" -eq 0 ] && [ -f "$STAMP_FILE" ]; then
  _old_hash=$(cat "$STAMP_FILE" 2>/dev/null || printf '')
  if [ "$_old_hash" = "$SPEC_HASH" ] && \
     [ -s "${OUTPUT_DIR}/installer_background.png" ] && \
     [ -s "${OUTPUT_DIR}/installer_background_dark.png" ] && \
     [ -s "${OUTPUT_DIR}/dmg_background.png" ] && \
     [ -s "${OUTPUT_DIR}/app.icns" ] && \
     [ -s "${OUTPUT_DIR}/volume.icns" ] && \
     [ -s "${OUTPUT_DIR}/shortcut.icns" ] && \
     [ -s "${OUTPUT_DIR}/Resources/en.lproj/welcome.html" ] && \
     [ -s "${OUTPUT_DIR}/Resources/en.lproj/license.html" ] && \
     [ -s "${OUTPUT_DIR}/Resources/en.lproj/license.rtf" ] && \
     [ -s "${OUTPUT_DIR}/Resources/en.lproj/conclusion.html" ]; then
    printf '[INFO] macOS branding assets up-to-date in %s (stamp=%s)\n' "$OUTPUT_DIR" "$SPEC_HASH"
    exit 0
  fi
fi

APP_NAME=$(jq -r '.name // "app"' "$PKG_JSON")
APP_TITLE=$(jq -r '.branding_palette.app_title // .title // .name // "LibScript Application"' "$PKG_JSON")
APP_VERSION=$(jq -r '.version // "1.0.0"' "$PKG_JSON")
APP_PUBLISHER=$(jq -r '.publisher // "LibScript Open Source Project"' "$PKG_JSON")
PRIMARY_HEX=$(jq -r '(.branding_palette.primary_color // "#0078D4") | ltrimstr("#")' "$PKG_JSON")
SECONDARY_HEX=$(jq -r '(.branding_palette.secondary_color // "#2B88D8") | ltrimstr("#")' "$PKG_JSON")
DARK_HEX=$(jq -r '(.branding_palette.dark_color // "#101820") | ltrimstr("#")' "$PKG_JSON")
WELCOME_DESC=$(jq -r '.wizard_copy.welcome_description_online // .branding.text.welcome_body // "This installer will deploy and configure the selected software components on your Mac."' "$PKG_JSON")
EXIT_DESC=$(jq -r '.wizard_copy.exit_description // .branding.text.finish_body // "Installation completed successfully. Services have been configured via launchd."' "$PKG_JSON")
EULA_COMPS=$(jq -r '(.branding_palette.eula_components // [.title // .name // "Application"]) | join(", ")' "$PKG_JSON")

# ## hex_to_r
# Extracts the red channel integer (0-255) from a 6-digit hexadecimal RGB color string.
hex_to_r() { printf '%d' "0x$(printf '%s' "$1" | cut -c1-2)"; }
# ## hex_to_g
# Extracts the green channel integer (0-255) from a 6-digit hexadecimal RGB color string.
hex_to_g() { printf '%d' "0x$(printf '%s' "$1" | cut -c3-4)"; }
# ## hex_to_b
# Extracts the blue channel integer (0-255) from a 6-digit hexadecimal RGB color string.
hex_to_b() { printf '%d' "0x$(printf '%s' "$1" | cut -c5-6)"; }

PR_R=$(hex_to_r "$PRIMARY_HEX"); PR_G=$(hex_to_g "$PRIMARY_HEX"); PR_B=$(hex_to_b "$PRIMARY_HEX")
SC_R=$(hex_to_r "$SECONDARY_HEX"); SC_G=$(hex_to_g "$SECONDARY_HEX"); SC_B=$(hex_to_b "$SECONDARY_HEX")
DK_R=$(hex_to_r "$DARK_HEX"); DK_G=$(hex_to_g "$DARK_HEX"); DK_B=$(hex_to_b "$DARK_HEX")

# Discover companion ../cc0-assets/libscript directory if available
CC0_MAC_ASSETS=''
for _cand_cc0 in \
  "${LIBSCRIPT_ROOT_DIR}/../cc0-assets/libscript/synthesis/macos/assets/${APP_NAME}" \
  "${LIBSCRIPT_ROOT_DIR}/../cc0-assets/libscript/synthesis/macos/assets" \
  "${LIBSCRIPT_ROOT_DIR}/cc0-assets/libscript/synthesis/macos/assets/${APP_NAME}" \
  "${LIBSCRIPT_ROOT_DIR}/cc0-assets/libscript/synthesis/macos/assets"; do
  if [ -d "$_cand_cc0" ]; then
    CC0_MAC_ASSETS="$_cand_cc0"
    break
  fi
done

# ## render_png_awk
# Generates a standards-compliant 32-bit RGBA PNG file with valid IEEE 802.3 CRC-32 and Adler-32 checksums using pure POSIX awk.
render_png_awk() {
  _out_png="$1"
  _w="$2"
  _h="$3"
  _style="$4"
  awk \
    -v w="$_w" -v h="$_h" -v style="$_style" \
    -v pr_r="$PR_R" -v pr_g="$PR_G" -v pr_b="$PR_B" \
    -v sc_r="$SC_R" -v sc_g="$SC_G" -v sc_b="$SC_B" \
    -v dk_r="$DK_R" -v dk_g="$DK_G" -v dk_b="$DK_B" '
  function init_tables(   a, b, va, vb, m, x, bit, i, k, b0, b1, b2, b3, odd) {
    for (a = 0; a < 256; a++) {
      ch[a] = sprintf("%c", a)
      for (b = 0; b < 256; b++) {
        va = a; vb = b; m = 1; x = 0
        for (bit = 0; bit < 8; bit++) {
          if ((va % 2) != (vb % 2)) x += m
          va = int(va / 2); vb = int(vb / 2); m *= 2
        }
        bxor[a * 256 + b] = x
      }
    }
    for (i = 0; i < 256; i++) {
      b0 = i; b1 = 0; b2 = 0; b3 = 0
      for (k = 0; k < 8; k++) {
        odd = b0 % 2
        b0 = int(b0 / 2) + (b1 % 2) * 128
        b1 = int(b1 / 2) + (b2 % 2) * 128
        b2 = int(b2 / 2) + (b3 % 2) * 128
        b3 = int(b3 / 2)
        if (odd) {
          b0 = bxor[b0 * 256 + 32]
          b1 = bxor[b1 * 256 + 131]
          b2 = bxor[b2 * 256 + 184]
          b3 = bxor[b3 * 256 + 237]
        }
      }
      ct0[i] = b0; ct1[i] = b1; ct2[i] = b2; ct3[i] = b3
    }
  }
  function crc_reset(d) { d = 0; c0 = 255; c1 = 255; c2 = 255; c3 = 255 }
  function crc_feed(b,   idx) {
    idx = bxor[c0 * 256 + b]
    c0 = bxor[c1 * 256 + ct0[idx]]
    c1 = bxor[c2 * 256 + ct1[idx]]
    c2 = bxor[c3 * 256 + ct2[idx]]
    c3 = ct3[idx]
  }
  function emit_byte_crc(b) {
    printf "%c", b
    crc_feed(b)
  }
  function emit_byte_idat(b) {
    printf "%c", b
    crc_feed(b)
    s1 = (s1 + b) % 65521
    s2 = (s2 + s1) % 65521
  }
  function write_u32_be(v) {
    printf "%c%c%c%c", int(v / 16777216) % 256, int(v / 65536) % 256, int(v / 256) % 256, v % 256
  }
  function emit_u32_be_crc(v) {
    emit_byte_crc(int(v / 16777216) % 256)
    emit_byte_crc(int(v / 65536) % 256)
    emit_byte_crc(int(v / 256) % 256)
    emit_byte_crc(v % 256)
  }
  function emit_crc_be(d) {
    d = 0
    printf "%c%c%c%c", 255 - c3, 255 - c2, 255 - c1, 255 - c0
  }
  BEGIN {
    init_tables()
    # PNG 8-byte signature
    printf "%c%c%c%c%c%c%c%c", 137, 80, 78, 71, 13, 10, 26, 10

    # IHDR chunk (13 bytes, RGBA 8-bit)
    write_u32_be(13)
    crc_reset(0)
    emit_byte_crc(73); emit_byte_crc(72); emit_byte_crc(68); emit_byte_crc(82)
    emit_u32_be_crc(w)
    emit_u32_be_crc(h)
    emit_byte_crc(8); emit_byte_crc(6); emit_byte_crc(0); emit_byte_crc(0); emit_byte_crc(0)
    emit_crc_be(0)

    # IDAT chunk: 2-byte zlib header + h stored deflate blocks + 4-byte Adler-32
    row_len = 1 + w * 4
    nlen = 65535 - row_len
    idat_len = 2 + h * (5 + row_len) + 4
    write_u32_be(idat_len)
    crc_reset(0)
    emit_byte_crc(73); emit_byte_crc(68); emit_byte_crc(65); emit_byte_crc(84)
    # Zlib header 0x78 0x01
    emit_byte_crc(120); emit_byte_crc(1)
    s1 = 1; s2 = 0

    cx = w * 0.5; cy = h * 0.5
    pad = int(w * 0.09)
    rad = int(w * 0.22)
    r_inner = w * 0.24

    for (y = 0; y < h; y++) {
      bfinal = (y == h - 1) ? 1 : 0
      emit_byte_crc(bfinal)
      emit_byte_crc(row_len % 256); emit_byte_crc(int(row_len / 256) % 256)
      emit_byte_crc(nlen % 256); emit_byte_crc(int(nlen / 256) % 256)
      emit_byte_idat(0)

      t = (h > 1) ? (y / (h - 1)) : 0
      for (x = 0; x < w; x++) {
        r = 255; g = 255; b = 255; al = 255
        if (style == "aqua_light") {
          if (x < 180) {
            r = int(pr_r * (1 - t * 0.45) + dk_r * (t * 0.45))
            g = int(pr_g * (1 - t * 0.45) + dk_g * (t * 0.45))
            b = int(pr_b * (1 - t * 0.45) + dk_b * (t * 0.45))
            if (x >= 176) { r = sc_r; g = sc_g; b = sc_b }
          } else if (y < 6) {
            r = pr_r; g = pr_g; b = pr_b
          } else {
            r = 246 - int(t * 8); g = 247 - int(t * 8); b = 250 - int(t * 6)
          }
        } else if (style == "aqua_dark") {
          if (x < 180) {
            r = int(dk_r * (1 - t * 0.35) + pr_r * (t * 0.35))
            g = int(dk_g * (1 - t * 0.35) + pr_g * (t * 0.35))
            b = int(dk_b * (1 - t * 0.35) + pr_b * (t * 0.35))
            if (x >= 176) { r = sc_r; g = sc_g; b = sc_b }
          } else if (y < 6) {
            r = sc_r; g = sc_g; b = sc_b
          } else {
            r = 28 + int(t * 6); g = 30 + int(t * 6); b = 34 + int(t * 8)
          }
        } else if (style == "dmg_canvas") {
          r = int(244 - t * 18); g = int(246 - t * 16); b = int(250 - t * 12)
          if (y < 52) {
            r = dk_r; g = dk_g; b = dk_b
          } else if (y >= 52 && y < 56) {
            r = pr_r; g = pr_g; b = pr_b
          } else if (y >= 194 && y <= 206 && x >= 255 && x <= 345) {
            # Drag-to-Applications chevron bar
            r = pr_r; g = pr_g; b = pr_b
          } else if (x >= 332 && x <= 354 && (y - 200 >= -(354 - x)) && (y - 200 <= (354 - x))) {
            r = pr_r; g = pr_g; b = pr_b
          }
        } else {
          # Rounded macOS icon squircle (app_icon / vol_icon / sc_icon)
          inside = 0
          if (x >= pad && x < w - pad && y >= pad && y < h - pad) {
            inside = 1
            if (x < pad + rad && y < pad + rad) {
              dx = (pad + rad) - x; dy = (pad + rad) - y
              if (dx * dx + dy * dy > rad * rad) inside = 0
            } else if (x >= w - pad - rad && y < pad + rad) {
              dx = x - (w - pad - rad - 1); dy = (pad + rad) - y
              if (dx * dx + dy * dy > rad * rad) inside = 0
            } else if (x < pad + rad && y >= h - pad - rad) {
              dx = (pad + rad) - x; dy = y - (h - pad - rad - 1)
              if (dx * dx + dy * dy > rad * rad) inside = 0
            } else if (x >= w - pad - rad && y >= h - pad - rad) {
              dx = x - (w - pad - rad - 1); dy = y - (h - pad - rad - 1)
              if (dx * dx + dy * dy > rad * rad) inside = 0
            }
          }
          if (!inside) {
            r = 0; g = 0; b = 0; al = 0
          } else {
            dx = x - cx; dy = y - cy
            dist = sqrt(dx * dx + dy * dy)
            if (style == "vol_icon") {
              r = int(232 - t * 30); g = int(235 - t * 30); b = int(242 - t * 26)
              if (dist < r_inner) { r = pr_r; g = pr_g; b = pr_b }
            } else if (style == "sc_icon") {
              r = int(pr_r * (1 - t * 0.3) + sc_r * (t * 0.3))
              g = int(pr_g * (1 - t * 0.3) + sc_g * (t * 0.3))
              b = int(pr_b * (1 - t * 0.3) + sc_b * (t * 0.3))
              if (dist < r_inner * 0.75) { r = 255; g = 255; b = 255 }
            } else {
              r = int(dk_r * (1 - t * 0.25) + pr_r * (t * 0.25))
              g = int(dk_g * (1 - t * 0.25) + pr_g * (t * 0.25))
              b = int(dk_b * (1 - t * 0.25) + pr_b * (t * 0.25))
              if (dist < r_inner) { r = pr_r; g = pr_g; b = pr_b }
              else if (dist < r_inner + 4) { r = sc_r; g = sc_g; b = sc_b }
            }
          }
        }
        emit_byte_idat(r); emit_byte_idat(g); emit_byte_idat(b); emit_byte_idat(al)
      }
    }

    # Adler-32 big-endian
    emit_byte_crc(int(s2 / 256) % 256); emit_byte_crc(s2 % 256)
    emit_byte_crc(int(s1 / 256) % 256); emit_byte_crc(s1 % 256)
    emit_crc_be(0)

    # IEND chunk (0 bytes, CRC 0xAE426082)
    write_u32_be(0)
    printf "%c%c%c%c%c%c%c%c", 73, 69, 78, 68, 174, 66, 96, 130
  }' > "$_out_png"
}

# ## build_icns_from_pngs
# Wraps a 128x128 PNG (ic07) and 256x256 PNG (ic08) inside a valid big-endian Apple .icns container.
build_icns_from_pngs() {
  _png128="$1"
  _png256="$2"
  _out_icns="$3"
  _s128=$(wc -c < "$_png128" | tr -d ' ')
  _s256=$(wc -c < "$_png256" | tr -d ' ')
  _c128=$((8 + _s128))
  _c256=$((8 + _s256))
  _tot=$((8 + _c128 + _c256))
  {
    awk -v tot="$_tot" -v c1="$_c128" 'BEGIN {
      printf "icns%c%c%c%c", int(tot/16777216)%256, int(tot/65536)%256, int(tot/256)%256, tot%256
      printf "ic07%c%c%c%c", int(c1/16777216)%256, int(c1/65536)%256, int(c1/256)%256, c1%256
    }'
    cat "$_png128"
    awk -v c2="$_c256" 'BEGIN {
      printf "ic08%c%c%c%c", int(c2/16777216)%256, int(c2/65536)%256, int(c2/256)%256, c2%256
    }'
    cat "$_png256"
  } > "$_out_icns"
}

# ## html_escape_str
# Escapes special HTML characters in a string argument.
html_escape_str() {
  printf '%s' "$1" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g'
}

# 1. Stage or synthesize PNG backgrounds
if [ "$FORCE" -eq 0 ] && [ -n "$CC0_MAC_ASSETS" ] && [ -s "${CC0_MAC_ASSETS}/installer_background.png" ]; then
  cp -f "${CC0_MAC_ASSETS}/installer_background.png" "${OUTPUT_DIR}/installer_background.png"
else
  render_png_awk "${OUTPUT_DIR}/installer_background.png" 620 418 'aqua_light'
fi
printf '[OK] Generated Aqua light background: %s/installer_background.png (620x418)\n' "$OUTPUT_DIR"

if [ "$FORCE" -eq 0 ] && [ -n "$CC0_MAC_ASSETS" ] && [ -s "${CC0_MAC_ASSETS}/installer_background_dark.png" ]; then
  cp -f "${CC0_MAC_ASSETS}/installer_background_dark.png" "${OUTPUT_DIR}/installer_background_dark.png"
else
  render_png_awk "${OUTPUT_DIR}/installer_background_dark.png" 620 418 'aqua_dark'
fi
printf '[OK] Generated darkAqua background: %s/installer_background_dark.png (620x418)\n' "$OUTPUT_DIR"

if [ "$FORCE" -eq 0 ] && [ -n "$CC0_MAC_ASSETS" ] && [ -s "${CC0_MAC_ASSETS}/dmg_background.png" ]; then
  cp -f "${CC0_MAC_ASSETS}/dmg_background.png" "${OUTPUT_DIR}/dmg_background.png"
else
  render_png_awk "${OUTPUT_DIR}/dmg_background.png" 600 400 'dmg_canvas'
fi
printf '[OK] Generated DMG Finder canvas: %s/dmg_background.png (600x400)\n' "$OUTPUT_DIR"

# 2. Synthesize Apple .icns containers (app.icns, volume.icns, shortcut.icns)
_tmp_icons="${OUTPUT_DIR}/.tmp_icons_$$"
mkdir -p "$_tmp_icons"
trap 'rm -rf "$_tmp_icons"' EXIT INT TERM

for _ikind in app volume shortcut; do
  _istyle='app_icon'
  [ "$_ikind" = 'volume' ] && _istyle='vol_icon'
  [ "$_ikind" = 'shortcut' ] && _istyle='sc_icon'
  if [ "$FORCE" -eq 0 ] && [ -n "$CC0_MAC_ASSETS" ] && [ -s "${CC0_MAC_ASSETS}/${_ikind}.icns" ]; then
    cp -f "${CC0_MAC_ASSETS}/${_ikind}.icns" "${OUTPUT_DIR}/${_ikind}.icns"
  else
    render_png_awk "${_tmp_icons}/${_ikind}_128.png" 128 128 "$_istyle"
    render_png_awk "${_tmp_icons}/${_ikind}_256.png" 256 256 "$_istyle"
    build_icns_from_pngs "${_tmp_icons}/${_ikind}_128.png" "${_tmp_icons}/${_ikind}_256.png" "${OUTPUT_DIR}/${_ikind}.icns"
  fi
  printf '[OK] Generated Apple icon container: %s/%s.icns\n' "$OUTPUT_DIR" "$_ikind"
done
cp -f "${_tmp_icons}/app_256.png" "${OUTPUT_DIR}/app_icon_256.png" 2>/dev/null || true

# 3. Harvest component licenses (HTML, RTF, TXT, UDIF SLA)
"${LIBSCRIPT_ROOT_DIR}/synthesis/msi/harvest_licenses.sh" "$PKG_JSON" --out-dir "${OUTPUT_DIR}/licenses" --format all --force >/dev/null

# 4. Synthesize localized Resources/en.lproj/{welcome.html,license.html,license.rtf,conclusion.html}
ESC_TITLE=$(html_escape_str "$APP_TITLE")
ESC_VER=$(html_escape_str "$APP_VERSION")
ESC_PUB=$(html_escape_str "$APP_PUBLISHER")
ESC_WELCOME=$(html_escape_str "$WELCOME_DESC")
ESC_EXIT=$(html_escape_str "$EXIT_DESC")
ESC_COMPS=$(html_escape_str "$EULA_COMPS")

cat << EOF_WELCOME > "${OUTPUT_DIR}/Resources/en.lproj/welcome.html"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<title>Welcome — ${ESC_TITLE}</title>
<style>
:root { color-scheme: light dark; }
body { font-family: -apple-system, BlinkMacSystemFont, "Helvetica Neue", Arial, sans-serif; font-size: 13px; line-height: 1.55; margin: 18px; color: #1d1d1f; background: transparent; }
@media (prefers-color-scheme: dark) { body { color: #f5f5f7; } .card { background: rgba(255,255,255,0.07); border-color: rgba(255,255,255,0.16); } }
h1 { font-size: 20px; margin: 0 0 6px 0; color: #${PRIMARY_HEX}; }
.meta { font-size: 12px; opacity: 0.78; margin-bottom: 14px; }
.card { padding: 12px 14px; border-radius: 8px; background: rgba(0,0,0,0.04); border: 1px solid rgba(0,0,0,0.10); margin-top: 14px; }
</style>
</head>
<body>
<h1>Welcome to the ${ESC_TITLE} Installer</h1>
<div class="meta">Version ${ESC_VER} &bull; Published by ${ESC_PUB}</div>
<p>${ESC_WELCOME}</p>
<div class="card">
  <strong>Bundled Stack Components:</strong><br />
  ${ESC_COMPS}
</div>
</body>
</html>
EOF_WELCOME

cat << EOF_CONCL > "${OUTPUT_DIR}/Resources/en.lproj/conclusion.html"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<title>Installation Complete — ${ESC_TITLE}</title>
<style>
:root { color-scheme: light dark; }
body { font-family: -apple-system, BlinkMacSystemFont, "Helvetica Neue", Arial, sans-serif; font-size: 13px; line-height: 1.55; margin: 18px; color: #1d1d1f; background: transparent; }
@media (prefers-color-scheme: dark) { body { color: #f5f5f7; } code { background: rgba(255,255,255,0.10); } }
h1 { font-size: 20px; margin: 0 0 8px 0; color: #${PRIMARY_HEX}; }
code { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 12px; padding: 2px 6px; border-radius: 4px; background: rgba(0,0,0,0.06); }
</style>
</head>
<body>
<h1>${ESC_TITLE} Installed Successfully</h1>
<p>${ESC_EXIT}</p>
<p>Companion management shortcuts and service logs are available under <code>/Applications/${ESC_TITLE}</code> and <code>/Library/Logs</code>.</p>
</body>
</html>
EOF_CONCL

cp -f "${OUTPUT_DIR}/licenses/consolidated_license.html" "${OUTPUT_DIR}/Resources/en.lproj/license.html"
cp -f "${OUTPUT_DIR}/licenses/consolidated_license.rtf" "${OUTPUT_DIR}/Resources/en.lproj/license.rtf"
cp -f "${OUTPUT_DIR}/Resources/en.lproj/welcome.html" "${OUTPUT_DIR}/welcome.html"
cp -f "${OUTPUT_DIR}/Resources/en.lproj/conclusion.html" "${OUTPUT_DIR}/conclusion.html"
cp -f "${OUTPUT_DIR}/Resources/en.lproj/license.html" "${OUTPUT_DIR}/license.html"
cp -f "${OUTPUT_DIR}/Resources/en.lproj/license.rtf" "${OUTPUT_DIR}/license.rtf"
cp -f "${OUTPUT_DIR}/licenses/sla_license.plist" "${OUTPUT_DIR}/sla_license.plist"
cp -f "${OUTPUT_DIR}/licenses/sla.r" "${OUTPUT_DIR}/sla.r"

printf '%s\n' "$SPEC_HASH" > "$STAMP_FILE"
printf '[SUCCESS] macOS branding synthesis complete in %s\n' "$OUTPUT_DIR"
