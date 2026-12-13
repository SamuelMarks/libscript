@echo off
REM # harvest_licenses.cmd
REM ## Overview
REM Universal dependency license harvester and bundler for LibScript installers on Windows (.rtf, .txt, .html, UDIF SLA, licenses_manifest.json) using native Batch, jq, and gawk without PowerShell.
REM ## Usage
REM call synthesis\msi\harvest_licenses.cmd <TARGET_DIR_OR_PLAN> [--out-dir <dir>] [--format <rtf|txt|html|sla|all>] [--force]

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
set "TARGET_INPUT="
set "OUT_DIR="
set "FORMAT=all"
set "FORCE=0"
set "_SHOW_HELP=0"
set "_PARSE_ERR=0"
call :parse_args %*
if "!_PARSE_ERR!"=="1" exit /b 1
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :validate_args

REM ## parse_args
REM Parses CLI flags and positional target input without PowerShell.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--help" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="/?" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="--out-dir" (
    set "OUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--out-dir=" (
    set "OUT_DIR=!_A:~10!"
) else if /i "!_A!"=="--output-dir" (
    set "OUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,13!"=="--output-dir=" (
    set "OUT_DIR=!_A:~13!"
) else if /i "!_A!"=="--manifest" (
    set "TARGET_INPUT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--manifest=" (
    set "TARGET_INPUT=!_A:~11!"
) else if /i "!_A!"=="--format" (
    set "FORMAT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--format=" (
    set "FORMAT=!_A:~9!"
) else if /i "!_A!"=="--force" (
    set "FORCE=1"
) else if "!_A:~0,1!"=="-" (
    echo [ERROR] Unknown option: !_A! 1>&2
    set "_PARSE_ERR=1"
    exit /b 1
) else if "!TARGET_INPUT!"=="" (
    set "TARGET_INPUT=%~1"
) else (
    echo [ERROR] Unexpected argument: %~1 1>&2
    set "_PARSE_ERR=1"
    exit /b 1
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo Usage: %~nx0 ^<TARGET_DIR_OR_PLAN^> [OPTIONS]
echo.
echo Options:
echo   --out-dir ^<dir^>       Output directory for harvested license assets
echo   --format ^<type^>       Format to generate: rtf, txt, html, sla, or all ^(default: all^)
echo   --force               Regenerate licenses even if stamp file exists
echo   --help, -h            Show this help text
exit /b 0

REM ## validate_args
REM Validates target path, output directory, format flag, and idempotency stamp.
:validate_args
if "!TARGET_INPUT!"=="" (
    echo [ERROR] Missing required target directory or execution plan argument. 1>&2
    exit /b 1
)
set "_FMT_OK=0"
for %%F in (rtf txt html sla dep5 all) do if /i "!FORMAT!"=="%%F" set "_FMT_OK=1"
if "!_FMT_OK!"=="0" (
    echo [ERROR] Invalid --format "!FORMAT!" ^(expected rtf, txt, html, sla, dep5, or all^) 1>&2
    exit /b 1
)
if not exist "!TARGET_INPUT!" (
    echo [ERROR] Target input does not exist: !TARGET_INPUT! 1>&2
    exit /b 1
)
for %%T in ("!TARGET_INPUT!") do set "TARGET_PATH=%%~fT"
if "!OUT_DIR!"=="" (
    if exist "!TARGET_PATH!\*" (
        set "OUT_DIR=!TARGET_PATH!\licenses"
    ) else (
        for %%P in ("!TARGET_PATH!") do set "OUT_DIR=%%~dpPlicenses"
    )
)

set "STAMP_FILE=!OUT_DIR!\.stamp.licenses_harvested"
if "!FORCE!"=="0" if exist "!STAMP_FILE!" if exist "!OUT_DIR!\licenses_manifest.json" (
    set "_PREV_FMT="
    set /p _PREV_FMT=<"!STAMP_FILE!"
    if /i "!_PREV_FMT!"=="all" (
        echo [INFO] Licenses already harvested and up-to-date at: !OUT_DIR!
        exit /b 0
    )
    if /i "!_PREV_FMT!"=="!FORMAT!" (
        echo [INFO] Licenses already harvested and up-to-date at: !OUT_DIR!
        exit /b 0
    )
)

call :resolve_jq
if "!JQ_BIN!"=="" (
    echo [ERROR] jq is required for harvest_licenses.cmd ^(run: libscript.cmd install jq latest^) 1>&2
    exit /b 1
)
call :resolve_awk
if "!AWK_BIN!"=="" (
    echo [ERROR] gawk/awk is required for harvest_licenses.cmd ^(run: libscript.cmd depends awk^) 1>&2
    exit /b 1
)

if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
set "CANONICAL_LICENSES_DIR=!LIBSCRIPT_ROOT_DIR!\..\cc0-assets\libscript\synthesis\msi\licenses"
if not exist "!CANONICAL_LICENSES_DIR!" (
    if exist "!LIBSCRIPT_ROOT_DIR!\cc0-assets\libscript\synthesis\msi\licenses" (
        set "CANONICAL_LICENSES_DIR=!LIBSCRIPT_ROOT_DIR!\cc0-assets\libscript\synthesis\msi\licenses"
    )
)

set "TMP_DIR=!OUT_DIR!\.tmp_harvest_%RANDOM%"
if not exist "!TMP_DIR!" mkdir "!TMP_DIR!"
set "ITEMS_JSON=!TMP_DIR!\items.json"
>"!ITEMS_JSON!" echo []

set "JQ_STAGES=!TMP_DIR!\stages.jq"
>"!JQ_STAGES!" echo [.stages[].tasks[] ^| {name: .name, component: .component, license: ^(.license // "MIT"^)}]

set "JQ_BUNDLED=!TMP_DIR!\bundled.jq"
>"!JQ_BUNDLED!" echo .branding.bundled_licenses ^| map^({name: .component, title: .title, spdx: .spdx_id, license_file: ^(.license_file // ""^), mandatory: ^(if .mandatory == false then false else true end^)}^)

set "JQ_SELF=!TMP_DIR!\self.jq"
>"!JQ_SELF!" echo if any^(.[]; .name == ^($m[0].name // "app"^)^) then . else . + [{name: ^($m[0].name // "app"^), title: ^($m[0].title // $m[0].name // "Application"^), spdx: ^($m[0].license // "Proprietary"^), mandatory: true}] end

set "JQ_APPEND=!TMP_DIR!\append.jq"
>"!JQ_APPEND!" echo . += [{name: $name, title: $title, spdx: $spdx, rtf_file: $rtf, txt_file: $txt, html_file: $html, property_id: $prop, mandatory: $mand}]

set "JQ_MANIFEST=!TMP_DIR!\manifest.jq"
>"!JQ_MANIFEST!" echo {target: $target, format: $format, count: ^($count ^| tonumber^), spdx_expression: $spdx_expr, consolidated_txt: "licenses/consolidated_license.txt", consolidated_rtf: "licenses/consolidated_license.rtf", consolidated_html: "licenses/consolidated_license.html", debian_copyright: "licenses/debian_copyright", sla_plist: "licenses/sla_license.plist", sla_r: "licenses/sla.r", licenses: $items[0]}

set "PKG_JSON="
set "MAN_JSON="
if exist "!TARGET_PATH!\*" (
    if exist "!TARGET_PATH!\packaging.json" set "PKG_JSON=!TARGET_PATH!\packaging.json"
    if exist "!TARGET_PATH!\manifest.json" set "MAN_JSON=!TARGET_PATH!\manifest.json"
) else (
    for %%N in ("!TARGET_PATH!") do (
        if /i "%%~nxN"=="packaging.json" set "PKG_JSON=!TARGET_PATH!"
        if /i "%%~nxN"=="manifest.json" set "MAN_JSON=!TARGET_PATH!"
        if /i "%%~xN"==".json" (
            "!JQ_BIN!" -e ".stages" "!TARGET_PATH!" >nul 2>&1
            if not errorlevel 1 (
                "!JQ_BIN!" -f "!JQ_STAGES!" "!TARGET_PATH!" > "!ITEMS_JSON!"
            )
        )
    )
)

if not "!PKG_JSON!"=="" if exist "!PKG_JSON!" (
    "!JQ_BIN!" -e ".branding.bundled_licenses" "!PKG_JSON!" >nul 2>&1
    if not errorlevel 1 (
        "!JQ_BIN!" -f "!JQ_BUNDLED!" "!PKG_JSON!" > "!ITEMS_JSON!"
    )
)

if not "!MAN_JSON!"=="" if exist "!MAN_JSON!" (
    "!JQ_BIN!" --slurpfile m "!MAN_JSON!" -f "!JQ_SELF!" "!ITEMS_JSON!" > "!TMP_DIR!\items2.json"
    move /y "!TMP_DIR!\items2.json" "!ITEMS_JSON!" >nul
)

set "FINAL_LICENSES_JSON=!TMP_DIR!\final_licenses.json"
>"!FINAL_LICENSES_JSON!" echo []
set "CONS_TXT=!TMP_DIR!\consolidated_license.txt"
type nul > "!CONS_TXT!"
set "DEP5_TXT=!TMP_DIR!\debian_copyright"
(
    echo Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
    echo Upstream-Name: LibScriptStack
    echo Source: https://github.com/SamuelMarks/libscript
    echo.
) > "!DEP5_TXT!"
set "SPDX_ACCUM="

for /f "usebackq delims=" %%C in (`""!JQ_BIN!" -r "length" "!ITEMS_JSON!""`) do set "ITEM_COUNT=%%C"
echo [INFO] Harvesting licenses for !ITEM_COUNT! components ^(format=!FORMAT!^)...

set "AWK_RENDER=!TMP_DIR!\render.awk"
(
    echo function esc_html^(s,   r^) { r = s; gsub^(amp, "\\&amp;", r^); gsub^(lt, "\\&lt;", r^); gsub^(gt, "\\&gt;", r^); gsub^(q, "\\&quot;", r^); return r }
    echo function esc_rtf^(s,   r^) { r = s; gsub^(/\\/, "\\\\\\\\", r^); gsub^(/\{/, "\\\\{", r^); gsub^(/\}/, "\\\\}", r^); return r }
    echo BEGIN {
    echo   q = sprintf^("%%c", 34^)
    echo   bang = sprintf^("%%c", 33^)
    echo   amp = sprintf^("%%c", 38^)
    echo   lt = sprintf^("%%c", 60^)
    echo   gt = sprintf^("%%c", 62^)
    echo   if ^(mode == "rtf"^) {
    echo     print "{\\rtf1\\ansi\\deff0 {\\fonttbl {\\f0 Courier;}}\\fs20"
    echo     print "{\\b Software License Agreement: " esc_rtf^(title^) "}\\par"
    echo     print "{\\b SPDX License Identifier: " esc_rtf^(spdx^) "}\\par"
    echo     print "--------------------------------------------------------------------------------\\par"
    echo   } else if ^(mode == "html"^) {
    echo     print "<" bang "DOCTYPE html><html lang=" q "en" q "><head><meta charset=" q "UTF-8" q " /><title>Software License Agreement</title>"
    echo     print "<style>:root{color-scheme:light dark}body{font-family:-apple-system,BlinkMacSystemFont,sans-serif;font-size:13px;margin:16px}pre{white-space:pre-wrap;padding:12px;border:1px solid #8884;border-radius:6px}</style></head><body>"
    echo     print "<h1>Software License Agreement: " esc_html^(title^) "</h1><p><strong>SPDX:</strong> " esc_html^(spdx^) "</p><pre>"
    echo   }
    echo }
    echo {
    echo   sub^(/\r$/, "", $0^)
    echo   if ^(mode == "rtf"^) print esc_rtf^($0^) "\\par"
    echo   else if ^(mode == "html"^) print esc_html^($0^)
    echo }
    echo END {
    echo   if ^(mode == "rtf"^) print "}"
    echo   else if ^(mode == "html"^) print "</pre></body></html>"
    echo }
) > "!AWK_RENDER!"

set "AWK_B64=!TMP_DIR!\b64.awk"
(
    echo BEGIN {
    echo   b64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    echo   for ^(i = 0; i ^< 256; i++^) ord[sprintf^("%%c", i^)] = i
    echo   raw = ""
    echo }
    echo { sub^(/\r$/, "", $0^); raw = raw $0 "\n" }
    echo END {
    echo   len = length^(raw^); out = ""
    echo   for ^(i = 1; i ^<= len; i += 3^) {
    echo     b1 = ord[substr^(raw, i, 1^)]
    echo     b2 = ^(i + 1 ^<= len^) ? ord[substr^(raw, i + 1, 1^)] : 0
    echo     b3 = ^(i + 2 ^<= len^) ? ord[substr^(raw, i + 2, 1^)] : 0
    echo     n = b1 * 65536 + b2 * 256 + b3
    echo     c1 = int^(n / 262144^) %% 64; c2 = int^(n / 4096^) %% 64; c3 = int^(n / 64^) %% 64; c4 = n %% 64
    echo     out = out substr^(b64, c1 + 1, 1^) substr^(b64, c2 + 1, 1^)
    echo     out = out ^(^(i + 1 ^<= len^) ? substr^(b64, c3 + 1, 1^) : "="^)
    echo     out = out ^(^(i + 2 ^<= len^) ? substr^(b64, c4 + 1, 1^) : "="^)
    echo   }
    echo   printf "%%s", out
    echo }
) > "!AWK_B64!"

set /a LAST_IDX=!ITEM_COUNT! - 1
if not "!ITEM_COUNT!"=="0" (
    for /L %%I in (0,1,!LAST_IDX!) do (
        call :process_license_item %%I
    )
)

if not exist "!CONS_TXT!" (
    >"!CONS_TXT!" echo Software License Agreement ^(MIT^)
)

if /i "!FORMAT!"=="txt" copy /y "!CONS_TXT!" "!OUT_DIR!\consolidated_license.txt" >nul
if /i "!FORMAT!"=="sla" copy /y "!CONS_TXT!" "!OUT_DIR!\consolidated_license.txt" >nul
if /i "!FORMAT!"=="all" copy /y "!CONS_TXT!" "!OUT_DIR!\consolidated_license.txt" >nul

if /i "!FORMAT!"=="rtf" "!AWK_BIN!" -v "mode=rtf" -v "title=Consolidated Stack Licenses" -v "spdx=Multiple" -f "!AWK_RENDER!" "!CONS_TXT!" > "!OUT_DIR!\consolidated_license.rtf"
if /i "!FORMAT!"=="all" "!AWK_BIN!" -v "mode=rtf" -v "title=Consolidated Stack Licenses" -v "spdx=Multiple" -f "!AWK_RENDER!" "!CONS_TXT!" > "!OUT_DIR!\consolidated_license.rtf"

if /i "!FORMAT!"=="html" "!AWK_BIN!" -v "mode=html" -v "title=Consolidated Software License Agreements" -v "spdx=Multiple" -f "!AWK_RENDER!" "!CONS_TXT!" > "!OUT_DIR!\consolidated_license.html"
if /i "!FORMAT!"=="all" "!AWK_BIN!" -v "mode=html" -v "title=Consolidated Software License Agreements" -v "spdx=Multiple" -f "!AWK_RENDER!" "!CONS_TXT!" > "!OUT_DIR!\consolidated_license.html"

if /i "!FORMAT!"=="sla" call :emit_sla_files
if /i "!FORMAT!"=="all" call :emit_sla_files
if "!SPDX_ACCUM!"=="" set "SPDX_ACCUM=MIT"
if /i "!FORMAT!"=="dep5" (
    copy /y "!DEP5_TXT!" "!OUT_DIR!\debian_copyright" >nul
    echo(!SPDX_ACCUM!>"!OUT_DIR!\spdx_expression.txt"
)
if /i "!FORMAT!"=="all" (
    copy /y "!DEP5_TXT!" "!OUT_DIR!\debian_copyright" >nul
    echo(!SPDX_ACCUM!>"!OUT_DIR!\spdx_expression.txt"
)

"!JQ_BIN!" -n --arg target "!TARGET_PATH!" --arg format "!FORMAT!" --arg count "!ITEM_COUNT!" --arg spdx_expr "!SPDX_ACCUM!" --slurpfile items "!FINAL_LICENSES_JSON!" -f "!JQ_MANIFEST!" > "!OUT_DIR!\licenses_manifest.json"

echo(!FORMAT!>"!STAMP_FILE!"
rmdir /s /q "!TMP_DIR!" >nul 2>&1
echo [INFO] Successfully harvested !ITEM_COUNT! licenses into !OUT_DIR!
echo [INFO] Manifest written to !OUT_DIR!\licenses_manifest.json
exit /b 0

REM ## process_license_item
REM Extracts and formats a single license entry at index %1 into TXT, RTF, and/or HTML.
:process_license_item
set "_IDX=%~1"
set "_JQ_ROW=!TMP_DIR!\row_!_IDX!.jq"
>"!_JQ_ROW!" echo .[!_IDX!] ^| [ ^(.name // "app"^), ^(.title // .name // "App"^), ^(.spdx // .license // "MIT"^), ^(.license_file // ""^), ^(if .mandatory == false then "false" else "true" end^) ] ^| .[]
set "_ROW_OUT=!TMP_DIR!\row_!_IDX!.txt"
"!JQ_BIN!" -r -f "!_JQ_ROW!" "!ITEMS_JSON!" > "!_ROW_OUT!"

set "_L_N=0"
set "_L_NAME=app"
set "_L_TITLE=Application"
set "_L_SPDX=MIT"
set "_L_FILE="
set "_L_MAND=true"
for /f "usebackq delims=" %%V in ("!_ROW_OUT!") do (
    set /a _L_N+=1
    if "!_L_N!"=="1" set "_L_NAME=%%V"
    if "!_L_N!"=="2" set "_L_TITLE=%%V"
    if "!_L_N!"=="3" set "_L_SPDX=%%V"
    if "!_L_N!"=="4" set "_L_FILE=%%V"
    if "!_L_N!"=="5" set "_L_MAND=%%V"
)

set "_SAFE=!_L_NAME:-=_!"
set "_SAFE=!_SAFE:.=_!"
set "_SAFE=!_SAFE:/=_!"
set "_SAFE=!_SAFE: =_!"
set "_WORK_TXT=!TMP_DIR!\!_SAFE!_license.txt"
set "_SRC_FOUND="
if not "!_L_FILE!"=="" (
    if exist "!_L_FILE!" set "_SRC_FOUND=!_L_FILE!"
    if "!_SRC_FOUND!"=="" if exist "!LIBSCRIPT_ROOT_DIR!\!_L_FILE!" set "_SRC_FOUND=!LIBSCRIPT_ROOT_DIR!\!_L_FILE!"
)
if "!_SRC_FOUND!"=="" if exist "!CANONICAL_LICENSES_DIR!\!_L_SPDX!.txt" set "_SRC_FOUND=!CANONICAL_LICENSES_DIR!\!_L_SPDX!.txt"
if "!_SRC_FOUND!"=="" if exist "!CANONICAL_LICENSES_DIR!\MIT.txt" set "_SRC_FOUND=!CANONICAL_LICENSES_DIR!\MIT.txt"

(
    echo ================================================================================
    echo Software License Agreement: !_L_TITLE! ^(!_L_NAME!^)
    echo SPDX License Identifier: !_L_SPDX!
    echo ================================================================================
    echo.
) > "!_WORK_TXT!"
if not "!_SRC_FOUND!"=="" (
    type "!_SRC_FOUND!" >> "!_WORK_TXT!"
    echo.>> "!_WORK_TXT!"
) else (
    echo This component is distributed under the terms of the !_L_SPDX! license.>> "!_WORK_TXT!"
)
type "!_WORK_TXT!" >> "!CONS_TXT!"
if "!SPDX_ACCUM!"=="" (
    set "SPDX_ACCUM=!_L_SPDX!"
) else (
    set "SPDX_ACCUM=!SPDX_ACCUM! AND !_L_SPDX!"
)
(
    echo Files: opt/libscript/!_L_NAME!/*
    echo Copyright: Upstream Contributors ^(!_L_TITLE!^)
    echo License: !_L_SPDX!
    echo  Distributed under the terms of !_L_SPDX!.
    echo.
) >> "!DEP5_TXT!"

if /i "!FORMAT!"=="txt" copy /y "!_WORK_TXT!" "!OUT_DIR!\!_SAFE!_license.txt" >nul
if /i "!FORMAT!"=="all" copy /y "!_WORK_TXT!" "!OUT_DIR!\!_SAFE!_license.txt" >nul
if /i "!FORMAT!"=="rtf" "!AWK_BIN!" -v "mode=rtf" -v "title=!_L_TITLE!" -v "spdx=!_L_SPDX!" -f "!AWK_RENDER!" "!_WORK_TXT!" > "!OUT_DIR!\!_SAFE!_license.rtf"
if /i "!FORMAT!"=="all" "!AWK_BIN!" -v "mode=rtf" -v "title=!_L_TITLE!" -v "spdx=!_L_SPDX!" -f "!AWK_RENDER!" "!_WORK_TXT!" > "!OUT_DIR!\!_SAFE!_license.rtf"
if /i "!FORMAT!"=="html" "!AWK_BIN!" -v "mode=html" -v "title=!_L_TITLE!" -v "spdx=!_L_SPDX!" -f "!AWK_RENDER!" "!_WORK_TXT!" > "!OUT_DIR!\!_SAFE!_license.html"
if /i "!FORMAT!"=="all" "!AWK_BIN!" -v "mode=html" -v "title=!_L_TITLE!" -v "spdx=!_L_SPDX!" -f "!AWK_RENDER!" "!_WORK_TXT!" > "!OUT_DIR!\!_SAFE!_license.html"

"!JQ_BIN!" --arg name "!_SAFE!" --arg title "!_L_TITLE!" --arg spdx "!_L_SPDX!" --arg rtf "licenses/!_SAFE!_license.rtf" --arg txt "licenses/!_SAFE!_license.txt" --arg html "licenses/!_SAFE!_license.html" --arg prop "LICENSE_ACCEPTED_!_SAFE!" --argjson mand "!_L_MAND!" -f "!JQ_APPEND!" "!FINAL_LICENSES_JSON!" > "!TMP_DIR!\final2.json"
move /y "!TMP_DIR!\final2.json" "!FINAL_LICENSES_JSON!" >nul
exit /b 0

REM ## emit_sla_files
REM Writes Apple UDIF sla_license.plist and sla.r definitions into OUT_DIR.
:emit_sla_files
set "_B64_OUT=!TMP_DIR!\cons.b64"
"!AWK_BIN!" -f "!AWK_B64!" "!CONS_TXT!" > "!_B64_OUT!"
set "_B64_VAL="
set /p _B64_VAL=<"!_B64_OUT!"
(
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<^^!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"^>
    echo ^<plist version="1.0"^>
    echo ^<dict^>
    echo   ^<key^>LPic^</key^>
    echo   ^<array^>^<dict^>^<key^>Attributes^</key^>^<string^>0x0000^</string^>^<key^>Data^</key^>^<data^>AAIAEQADAAEAAAACAAAIAwAAAQQAAAQF^</data^>^<key^>ID^</key^>^<string^>5000^</string^>^<key^>Name^</key^>^<string^>^</string^>^</dict^>^</array^>
    echo   ^<key^>STR#^</key^>
    echo   ^<array^>^<dict^>^<key^>Attributes^</key^>^<string^>0x0000^</string^>^<key^>Data^</key^>^<data^>AAYNRW5nbGlzaAVBZ3JlZQdEaXNhZ3JlZQVQcmludAdTYXZlLi4uLElmIHlvdSBhZ3JlZSB0byB0aGUgdGVybXMsIGNsaWNrICJBZ3JlZSIu^</data^>^<key^>ID^</key^>^<string^>5000^</string^>^<key^>Name^</key^>^<string^>English^</string^>^</dict^>^</array^>
    echo   ^<key^>TEXT^</key^>
    echo   ^<array^>^<dict^>^<key^>Attributes^</key^>^<string^>0x0000^</string^>^<key^>Data^</key^>^<data^>!_B64_VAL!^</data^>^<key^>ID^</key^>^<string^>5000^</string^>^<key^>Name^</key^>^<string^>English^</string^>^</dict^>^</array^>
    echo ^</dict^>
    echo ^</plist^>
) > "!OUT_DIR!\sla_license.plist"
(
    echo data 'LPic' ^(5000^) {
    echo   $"0002 0011 0003 0001 0000 0000 0002 0000"
    echo   $"0008 0003 0000 0001 0004 0000 0004 0005"
    echo };
    echo resource 'STR#' ^(5000, "English"^) {
    echo   { "English", "Agree", "Disagree", "Print", "Save...", "If you agree to the terms of this Software License Agreement, click Agree." }
    echo };
) > "!OUT_DIR!\sla.r"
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
if exist "!_LS_H!\jq\default\bin\jq.exe" (
    set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
    exit /b 0
)
if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install jq latest >nul 2>&1
    if exist "!_LS_H!\jq\default\bin\jq.exe" set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
)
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
if exist "!_LS_H!\gawk\default\bin\gawk.exe" (
    set "AWK_BIN=!_LS_H!\gawk\default\bin\gawk.exe"
    exit /b 0
)
if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" depends awk >nul 2>&1
    if exist "!_LS_H!\gawk\default\bin\gawk.exe" set "AWK_BIN=!_LS_H!\gawk\default\bin\gawk.exe"
)
exit /b 0
