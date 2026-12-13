@echo off
REM # synthesize_branding.cmd
REM ## Overview
REM Zero-dependency macOS branding synthesizer on Windows generating valid RGBA PNG backgrounds, Apple .icns icon containers (ic07/ic08), localized Resources/en.lproj HTML/RTF documents, and UDIF SLA definitions using Batch, jq, and gawk without PowerShell or Python.
REM ## Usage
REM call synthesis\macos\synthesize_branding.cmd <path_to_packaging.json_or_dir> [--output-dir DIR] [--force]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        echo [STOP] processing "!THIS_FILE!" >&2
        exit /b 0
    )
)
set "STACK=%STACK%:!THIS_FILE!:"

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

if not defined LIBSCRIPT_ROOT_DIR (
    set "d=!SCRIPT_DIR!"
    call :find_root
)
goto :root_found

REM ## find_root
REM Ascends the directory tree looking for ROOT or libscript.cmd.
:find_root
if exist "!d!\libscript.cmd" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
if exist "!d!\ROOT" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "TARGET_SPEC="
set "OUTPUT_DIR="
set "FORCE=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_synth

REM ## parse_args
REM Parses CLI flags for macOS branding synthesis on Windows.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--help" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="/?" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="--output-dir" (
    set "OUTPUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="-o" (
    set "OUTPUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,13!"=="--output-dir=" (
    set "OUTPUT_DIR=!_A:~13!"
) else if /i "!_A!"=="--force" (
    set "FORCE=1"
) else if "!_A:~0,1!"=="-" (
    echo [ERROR] Unknown option: !_A! 1>&2
    exit /b 1
) else if "!TARGET_SPEC!"=="" (
    set "TARGET_SPEC=%~1"
) else if "!OUTPUT_DIR!"=="" (
    set "OUTPUT_DIR=%~1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 ^<path_to_packaging.json_or_dir^> [--output-dir DIR] [--force]
exit /b 0

REM ## run_synth
REM Resolves packaging.json, synthesizes PNGs, .icns containers, HTML/RTF docs, and UDIF SLA files via jq + gawk.
:run_synth
if "!TARGET_SPEC!"=="" (
    echo [ERROR] No stack directory or packaging.json specified 1>&2
    exit /b 1
)
set "PKG_JSON=!TARGET_SPEC!"
if exist "!TARGET_SPEC!\*" set "PKG_JSON=!TARGET_SPEC!\packaging.json"
if not exist "!PKG_JSON!" (
    echo [ERROR] packaging.json not found at: !PKG_JSON! 1>&2
    exit /b 1
)
if "!OUTPUT_DIR!"=="" (
    for %%P in ("!PKG_JSON!") do set "OUTPUT_DIR=%%~dpPassets"
)
if not exist "!OUTPUT_DIR!\Resources\en.lproj" mkdir "!OUTPUT_DIR!\Resources\en.lproj" 2>nul

call :resolve_jq
if "!JQ_BIN!"=="" (
    echo [ERROR] jq is required for synthesize_branding.cmd 1>&2
    exit /b 1
)
call :resolve_awk
if "!AWK_BIN!"=="" (
    echo [ERROR] gawk is required for synthesize_branding.cmd 1>&2
    exit /b 1
)

call :compute_sha256 "!PKG_JSON!"
set "SPEC_HASH=!FILE_SHA!"
set "STAMP_FILE=!OUTPUT_DIR!\.stamp.macos_branding"
if "!FORCE!"=="0" if exist "!STAMP_FILE!" (
    set "_OLD_H="
    set /p _OLD_H=<"!STAMP_FILE!"
    if /i "!_OLD_H!"=="!SPEC_HASH!" if exist "!OUTPUT_DIR!\installer_background.png" if exist "!OUTPUT_DIR!\app.icns" if exist "!OUTPUT_DIR!\Resources\en.lproj\welcome.html" (
        echo [INFO] macOS branding assets up-to-date in !OUTPUT_DIR!
        exit /b 0
    )
)

set "TMP_WORK=!_LS_TMP!\ls_mac_brand_%RANDOM%"
if not exist "!TMP_WORK!" mkdir "!TMP_WORK!"

set "JQ_PROPS=!TMP_WORK!\props.jq"
(
    echo [
    echo   ^(.branding_palette.app_title // .title // .name // "LibScript Application"^),
    echo   ^(.version // "1.0.0"^),
    echo   ^(.publisher // "LibScript Open Source Project"^),
    echo   ^(^(.branding_palette.primary_color // "#0078D4"^) ^| ltrimstr^("#"^)^),
    echo   ^(^(.branding_palette.secondary_color // "#2B88D8"^) ^| ltrimstr^("#"^)^),
    echo   ^(^(.branding_palette.dark_color // "#101820"^) ^| ltrimstr^("#"^)^),
    echo   ^(.wizard_copy.welcome_description_online // "This installer deploys the selected software stack on macOS."^),
    echo   ^(.wizard_copy.exit_description // "Installation completed successfully."^)
    echo ] ^| .[]
) > "!JQ_PROPS!"

set "_PROPS_TXT=!TMP_WORK!\props.txt"
"!JQ_BIN!" -r -f "!JQ_PROPS!" "!PKG_JSON!" > "!_PROPS_TXT!"
set "_N=0"
for /f "usebackq delims=" %%L in ("!_PROPS_TXT!") do (
    set /a _N+=1
    if "!_N!"=="1" set "APP_TITLE=%%L"
    if "!_N!"=="2" set "APP_VER=%%L"
    if "!_N!"=="3" set "APP_PUB=%%L"
    if "!_N!"=="4" set "PRIMARY_HEX=%%L"
    if "!_N!"=="5" set "SECONDARY_HEX=%%L"
    if "!_N!"=="6" set "DARK_HEX=%%L"
    if "!_N!"=="7" set "WELCOME_DESC=%%L"
    if "!_N!"=="8" set "EXIT_DESC=%%L"
)

set "AWK_PNG=!TMP_WORK!\png.awk"
(
    echo function hex2int^(h,   i, n, c, p^) {
    echo   n = 0; h = toupper^(h^)
    echo   for ^(i = 1; i ^<= length^(h^); i++^) {
    echo     c = substr^(h, i, 1^); p = index^("0123456789ABCDEF", c^) - 1
    echo     if ^(p ^>= 0^) n = n * 16 + p
    echo   }
    echo   return n
    echo }
    echo function init_tables^(   a, b, va, vb, m, x, bit, i, k, b0, b1, b2, b3, odd^) {
    echo   BINMODE = 3
    echo   for ^(a = 0; a ^< 256; a++^) {
    echo     ch[a] = sprintf^("%%c", a^)
    echo     for ^(b = 0; b ^< 256; b++^) {
    echo       va = a; vb = b; m = 1; x = 0
    echo       for ^(bit = 0; bit ^< 8; bit++^) {
    echo         if ^(^(va %% 2^) ^^!= ^(vb %% 2^)^) x += m
    echo         va = int^(va / 2^); vb = int^(vb / 2^); m *= 2
    echo       }
    echo       bxor[a * 256 + b] = x
    echo     }
    echo   }
    echo   for ^(i = 0; i ^< 256; i++^) {
    echo     b0 = i; b1 = 0; b2 = 0; b3 = 0
    echo     for ^(k = 0; k ^< 8; k++^) {
    echo       odd = b0 %% 2
    echo       b0 = int^(b0 / 2^) + ^(b1 %% 2^) * 128
    echo       b1 = int^(b1 / 2^) + ^(b2 %% 2^) * 128
    echo       b2 = int^(b2 / 2^) + ^(b3 %% 2^) * 128
    echo       b3 = int^(b3 / 2^)
    echo       if ^(odd^) {
    echo         b0 = bxor[b0 * 256 + 32]; b1 = bxor[b1 * 256 + 131]
    echo         b2 = bxor[b2 * 256 + 184]; b3 = bxor[b3 * 256 + 237]
    echo       }
    echo     }
    echo     ct0[i] = b0; ct1[i] = b1; ct2[i] = b2; ct3[i] = b3
    echo   }
    echo }
    echo function crc_reset^(^) { c0 = 255; c1 = 255; c2 = 255; c3 = 255 }
    echo function crc_feed^(b,   idx^) {
    echo   idx = bxor[c0 * 256 + b]
    echo   c0 = bxor[c1 * 256 + ct0[idx]]; c1 = bxor[c2 * 256 + ct1[idx]]
    echo   c2 = bxor[c3 * 256 + ct2[idx]]; c3 = ct3[idx]
    echo }
    echo function emit_byte_crc^(b^) { printf "%%c", b; crc_feed^(b^) }
    echo function emit_byte_idat^(b^) { printf "%%c", b; crc_feed^(b^); s1 = ^(s1 + b^) %% 65521; s2 = ^(s2 + s1^) %% 65521 }
    echo function write_u32_be^(v^) { printf "%%c%%c%%c%%c", int^(v / 16777216^) %% 256, int^(v / 65536^) %% 256, int^(v / 256^) %% 256, v %% 256 }
    echo function emit_u32_be_crc^(v^) { emit_byte_crc^(int^(v / 16777216^) %% 256^); emit_byte_crc^(int^(v / 65536^) %% 256^); emit_byte_crc^(int^(v / 256^) %% 256^); emit_byte_crc^(v %% 256^) }
    echo function emit_crc_be^(^) { printf "%%c%%c%%c%%c", 255 - c3, 255 - c2, 255 - c1, 255 - c0 }
    echo BEGIN {
    echo   init_tables^(^)
    echo   pr_r = hex2int^(substr^(phex,1,2^)^); pr_g = hex2int^(substr^(phex,3,2^)^); pr_b = hex2int^(substr^(phex,5,2^)^)
    echo   sc_r = hex2int^(substr^(shex,1,2^)^); sc_g = hex2int^(substr^(shex,3,2^)^); sc_b = hex2int^(substr^(shex,5,2^)^)
    echo   dk_r = hex2int^(substr^(dhex,1,2^)^); dk_g = hex2int^(substr^(dhex,3,2^)^); dk_b = hex2int^(substr^(dhex,5,2^)^)
    echo   printf "%%c%%c%%c%%c%%c%%c%%c%%c", 137, 80, 78, 71, 13, 10, 26, 10
    echo   write_u32_be^(13^); crc_reset^(^)
    echo   emit_byte_crc^(73^); emit_byte_crc^(72^); emit_byte_crc^(68^); emit_byte_crc^(82^)
    echo   emit_u32_be_crc^(w^); emit_u32_be_crc^(h^)
    echo   emit_byte_crc^(8^); emit_byte_crc^(6^); emit_byte_crc^(0^); emit_byte_crc^(0^); emit_byte_crc^(0^)
    echo   emit_crc_be^(^)
    echo   row_len = 1 + w * 4; nlen = 65535 - row_len; idat_len = 2 + h * ^(5 + row_len^) + 4
    echo   write_u32_be^(idat_len^); crc_reset^(^)
    echo   emit_byte_crc^(73^); emit_byte_crc^(68^); emit_byte_crc^(65^); emit_byte_crc^(84^)
    echo   emit_byte_crc^(120^); emit_byte_crc^(1^); s1 = 1; s2 = 0
    echo   cx = w * 0.5; cy = h * 0.5; pad = int^(w * 0.09^); r_inner = w * 0.24
    echo   for ^(y = 0; y ^< h; y++^) {
    echo     bfinal = ^(y == h - 1^) ? 1 : 0
    echo     emit_byte_crc^(bfinal^)
    echo     emit_byte_crc^(row_len %% 256^); emit_byte_crc^(int^(row_len / 256^) %% 256^)
    echo     emit_byte_crc^(nlen %% 256^); emit_byte_crc^(int^(nlen / 256^) %% 256^)
    echo     emit_byte_idat^(0^)
    echo     t = ^(h ^> 1^) ? ^(y / ^(h - 1^)^) : 0
    echo     for ^(x = 0; x ^< w; x++^) {
    echo       r = 245; g = 247; b = 250; al = 255
    echo       if ^(style == "aqua_light"^) { if ^(x ^< 180^) { r = pr_r; g = pr_g; b = pr_b } }
    echo       else if ^(style == "aqua_dark"^) { r = 30; g = 32; b = 36; if ^(x ^< 180^) { r = dk_r; g = dk_g; b = dk_b } }
    echo       else if ^(style == "dmg_canvas"^) { if ^(y ^< 52^) { r = dk_r; g = dk_g; b = dk_b } else if ^(y ^>= 194 ^&^& y ^<= 206 ^&^& x ^>= 255 ^&^& x ^<= 345^) { r = pr_r; g = pr_g; b = pr_b } }
    echo       else {
    echo         if ^(x ^< pad ^|^| x ^>= w - pad ^|^| y ^< pad ^|^| y ^>= h - pad^) { r = 0; g = 0; b = 0; al = 0 }
    echo         else { dx = x - cx; dy = y - cy; if ^(sqrt^(dx*dx+dy*dy^) ^< r_inner^) { r = pr_r; g = pr_g; b = pr_b } else { r = dk_r; g = dk_g; b = dk_b } }
    echo       }
    echo       emit_byte_idat^(r^); emit_byte_idat^(g^); emit_byte_idat^(b^); emit_byte_idat^(al^)
    echo     }
    echo   }
    echo   emit_byte_crc^(int^(s2 / 256^) %% 256^); emit_byte_crc^(s2 %% 256^)
    echo   emit_byte_crc^(int^(s1 / 256^) %% 256^); emit_byte_crc^(s1 %% 256^)
    echo   emit_crc_be^(^)
    echo   write_u32_be^(0^)
    echo   printf "%%c%%c%%c%%c%%c%%c%%c%%c", 73, 69, 78, 68, 174, 66, 96, 130
    echo }
) > "!AWK_PNG!"

set "AWK_ICNS=!TMP_WORK!\icns_hdr.awk"
(
    echo BEGIN {
    echo   BINMODE = 3
    echo   if ^(tag == "icns"^) {
    echo     tot = 8 + ^(8 + s1^) + ^(8 + s2^)
    echo     printf "icns%%c%%c%%c%%c", int^(tot/16777216^)%%256, int^(tot/65536^)%%256, int^(tot/256^)%%256, tot%%256
    echo     c1 = 8 + s1
    echo     printf "ic07%%c%%c%%c%%c", int^(c1/16777216^)%%256, int^(c1/65536^)%%256, int^(c1/256^)%%256, c1%%256
    echo   } else {
    echo     c2 = 8 + s2
    echo     printf "ic08%%c%%c%%c%%c", int^(c2/16777216^)%%256, int^(c2/65536^)%%256, int^(c2/256^)%%256, c2%%256
    echo   }
    echo }
) > "!AWK_ICNS!"

"!AWK_BIN!" -v "w=620" -v "h=418" -v "style=aqua_light" -v "phex=!PRIMARY_HEX!" -v "shex=!SECONDARY_HEX!" -v "dhex=!DARK_HEX!" -f "!AWK_PNG!" > "!OUTPUT_DIR!\installer_background.png"
"!AWK_BIN!" -v "w=620" -v "h=418" -v "style=aqua_dark" -v "phex=!PRIMARY_HEX!" -v "shex=!SECONDARY_HEX!" -v "dhex=!DARK_HEX!" -f "!AWK_PNG!" > "!OUTPUT_DIR!\installer_background_dark.png"
"!AWK_BIN!" -v "w=600" -v "h=400" -v "style=dmg_canvas" -v "phex=!PRIMARY_HEX!" -v "shex=!SECONDARY_HEX!" -v "dhex=!DARK_HEX!" -f "!AWK_PNG!" > "!OUTPUT_DIR!\dmg_background.png"

for %%K in (app volume shortcut) do (
    "!AWK_BIN!" -v "w=128" -v "h=128" -v "style=icon" -v "phex=!PRIMARY_HEX!" -v "shex=!SECONDARY_HEX!" -v "dhex=!DARK_HEX!" -f "!AWK_PNG!" > "!TMP_WORK!\%%K_128.png"
    "!AWK_BIN!" -v "w=256" -v "h=256" -v "style=icon" -v "phex=!PRIMARY_HEX!" -v "shex=!SECONDARY_HEX!" -v "dhex=!DARK_HEX!" -f "!AWK_PNG!" > "!TMP_WORK!\%%K_256.png"
    for %%A in ("!TMP_WORK!\%%K_128.png") do set "_S128=%%~zA"
    for %%B in ("!TMP_WORK!\%%K_256.png") do set "_S256=%%~zB"
    "!AWK_BIN!" -v "tag=icns" -v "s1=!_S128!" -v "s2=!_S256!" -f "!AWK_ICNS!" > "!TMP_WORK!\%%K_h1.bin"
    "!AWK_BIN!" -v "tag=ic08" -v "s1=!_S128!" -v "s2=!_S256!" -f "!AWK_ICNS!" > "!TMP_WORK!\%%K_h2.bin"
    copy /b "!TMP_WORK!\%%K_h1.bin"+"!TMP_WORK!\%%K_128.png"+"!TMP_WORK!\%%K_h2.bin"+"!TMP_WORK!\%%K_256.png" "!OUTPUT_DIR!\%%K.icns" >nul
)
copy /y "!TMP_WORK!\app_256.png" "!OUTPUT_DIR!\app_icon_256.png" >nul 2>&1

call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\harvest_licenses.cmd" "!PKG_JSON!" --out-dir "!OUTPUT_DIR!\licenses" --format all --force >nul

(
    echo ^<^^!DOCTYPE html^>
    echo ^<html lang="en"^>^<head^>^<meta charset="UTF-8" /^>^<title^>Welcome^</title^>^</head^>
    echo ^<body^>^<h1^>Welcome to the !APP_TITLE! Installer^</h1^>^<p^>Version !APP_VER! - !APP_PUB!^</p^>^<p^>!WELCOME_DESC!^</p^>^</body^>^</html^>
) > "!OUTPUT_DIR!\Resources\en.lproj\welcome.html"

(
    echo ^<^^!DOCTYPE html^>
    echo ^<html lang="en"^>^<head^>^<meta charset="UTF-8" /^>^<title^>Complete^</title^>^</head^>
    echo ^<body^>^<h1^>!APP_TITLE! Installed Successfully^</h1^>^<p^>!EXIT_DESC!^</p^>^</body^>^</html^>
) > "!OUTPUT_DIR!\Resources\en.lproj\conclusion.html"

copy /y "!OUTPUT_DIR!\licenses\consolidated_license.html" "!OUTPUT_DIR!\Resources\en.lproj\license.html" >nul
copy /y "!OUTPUT_DIR!\licenses\consolidated_license.rtf" "!OUTPUT_DIR!\Resources\en.lproj\license.rtf" >nul
copy /y "!OUTPUT_DIR!\Resources\en.lproj\welcome.html" "!OUTPUT_DIR!\welcome.html" >nul
copy /y "!OUTPUT_DIR!\Resources\en.lproj\conclusion.html" "!OUTPUT_DIR!\conclusion.html" >nul
copy /y "!OUTPUT_DIR!\Resources\en.lproj\license.html" "!OUTPUT_DIR!\license.html" >nul
copy /y "!OUTPUT_DIR!\Resources\en.lproj\license.rtf" "!OUTPUT_DIR!\license.rtf" >nul
copy /y "!OUTPUT_DIR!\licenses\sla_license.plist" "!OUTPUT_DIR!\sla_license.plist" >nul
copy /y "!OUTPUT_DIR!\licenses\sla.r" "!OUTPUT_DIR!\sla.r" >nul

echo(!SPEC_HASH!>"!STAMP_FILE!"
rmdir /s /q "!TMP_WORK!" >nul 2>&1
echo [SUCCESS] macOS branding synthesis complete in !OUTPUT_DIR!
exit /b 0

REM ## compute_sha256
REM Computes lowercase 64-char SHA-256 digest of %1 into FILE_SHA.
:compute_sha256
set "FILE_SHA="
where sha256sum >nul 2>&1
if not errorlevel 1 (
    for /f "tokens=1" %%H in ('sha256sum "%~1"') do set "FILE_SHA=%%H"
    exit /b 0
)
for /f "skip=1 tokens=1" %%H in ('certutil -hashfile "%~1" SHA256 2^>nul') do (
    if "!FILE_SHA!"=="" set "FILE_SHA=%%H"
)
exit /b 0

REM ## resolve_jq
REM Locates or bootstraps jq.exe via LibScript component isolation.
:resolve_jq
set "JQ_BIN="
for /f "delims=" %%P in ('where jq.exe 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if "!JQ_BIN!"=="" for /f "delims=" %%P in ('where jq 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if not "!JQ_BIN!"=="" exit /b 0
set "_LS_H=%LIBSCRIPT_HOME%"
if "!_LS_H!"=="" set "_LS_H=%USERPROFILE%\.libscript"
if exist "!_LS_H!\jq\default\bin\jq.exe" set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
exit /b 0

REM ## resolve_awk
REM Locates or bootstraps gawk.exe/awk.exe via LibScript component isolation.
:resolve_awk
set "AWK_BIN="
for %%A in (gawk.exe awk.exe gawk awk) do (
    if "!AWK_BIN!"=="" (
        for /f "delims=" %%P in ('where %%A 2^>nul') do if "!AWK_BIN!"=="" set "AWK_BIN=%%P"
    )
)
if not "!AWK_BIN!"=="" exit /b 0
set "_LS_H=%LIBSCRIPT_HOME%"
if "!_LS_H!"=="" set "_LS_H=%USERPROFILE%\.libscript"
if exist "!_LS_H!\gawk\default\bin\gawk.exe" set "AWK_BIN=!_LS_H!\gawk\default\bin\gawk.exe"
exit /b 0
