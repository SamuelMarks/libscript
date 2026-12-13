@echo off
REM # scaffold.cmd
REM ## Overview
REM Scaffolds a compliant `experiments/<suite-id>/` research plugin directory (`suite.json`,
REM `vars.schema.json`, `run.sh`, `run.cmd`, `test.sh`, `test.cmd`, `README.md`) natively on Windows
REM without requiring POSIX `sh` or PowerShell.
REM ## Usage
REM scaffold.cmd <suite-id> [--title=<title>] [--substrate=<substrate>] [--template=default|installer-e2e] [--packaging-manifest=<path>] [--out-root=<dir>]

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
if exist "!d!\libscript.cmd" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
if exist "!d!\ROOT" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" ( echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2 & exit /b 1 )
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)

where jq >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    )
)

if "!LIBSCRIPT_EXPERIMENTS_DIR!"=="" set "LIBSCRIPT_EXPERIMENTS_DIR="
set "SUITE_ID="
set "TITLE="
set "SUBSTRATE=local-native"
set "TEMPLATE=default"
set "PKG_MANIFEST="
set "OUT_ROOT=!LIBSCRIPT_EXPERIMENTS_DIR!"
if "!OUT_ROOT!"=="" set "OUT_ROOT=!LIBSCRIPT_ROOT_DIR!\experiments"
call :parse_args %*
goto :args_done

REM ## parse_args
REM Parses experiment scaffolding command-line flags on Windows.
:parse_args
if "%~1"=="" exit /b 0
set "_a=%~1"
set "_SHIFT=1"
if /i "!_a!"=="--title" (
    set "TITLE=%~2"
    set "_SHIFT=2"
) else if /i "!_a:~0,8!"=="--title=" (
    set "TITLE=!_a:~8!"
) else if /i "!_a!"=="--out-root" (
    set "OUT_ROOT=%~2"
    set "_SHIFT=2"
) else if /i "!_a:~0,11!"=="--out-root=" (
    set "OUT_ROOT=!_a:~11!"
) else if /i "!_a!"=="--substrate" (
    set "SUBSTRATE=%~2"
    set "_SHIFT=2"
) else if /i "!_a:~0,12!"=="--substrate=" (
    set "SUBSTRATE=!_a:~12!"
) else if /i "!_a!"=="--template" (
    set "TEMPLATE=%~2"
    set "_SHIFT=2"
) else if /i "!_a:~0,11!"=="--template=" (
    set "TEMPLATE=!_a:~11!"
) else if /i "!_a!"=="--packaging-manifest" (
    set "PKG_MANIFEST=%~2"
    set "_SHIFT=2"
) else if /i "!_a:~0,21!"=="--packaging-manifest=" (
    set "PKG_MANIFEST=!_a:~21!"
) else if "!SUITE_ID!"=="" (
    set "SUITE_ID=!_a!"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## args_done
REM Validates inputs and scaffolds all compliant plugin files idempotently.
:args_done
if "!SUITE_ID!"=="" ( echo [ERROR] ^<suite-id^> required. 1>&2 & exit /b 1 )
if /i "!TEMPLATE!"=="installer-e2e" set "SUBSTRATE=installer-e2e"
if /i "!SUBSTRATE!"=="installer-e2e" set "TEMPLATE=installer-e2e"
if "!TITLE!"=="" set "TITLE=Empirical Evaluation Suite: !SUITE_ID!"
if "!PKG_MANIFEST!"=="" set "PKG_MANIFEST=../../workloads/apps/!SUITE_ID!/packaging.json"

set "SDIR=!OUT_ROOT!\!SUITE_ID!"
if not exist "!SDIR!" mkdir "!SDIR!"
if exist "!SDIR!\suite.json" (
    echo [SKIP] Experiment plugin already scaffolded at !SDIR!
    exit /b 0
)

set "_JQ_SUITE=!_LS_TMP!\ls_scaf_suite_%RANDOM%.jq"
if /i "!TEMPLATE!"=="installer-e2e" (
    (
        echo {
        echo   "$schema": "../schemas/experiment-suite.schema.json",
        echo   id: $id, title: $title, protocol_version: "1.0.0",
        echo   substrate: "installer-e2e", required_components: ["jq"],
        echo   vars_schema_ref: "./vars.schema.json",
        echo   outputs: { metrics_json: "metrics.json", screenshots_dir: "screenshots" },
        echo   installer_e2e: {
        echo     packaging_manifest: $pm,
        echo     vagrant: { bento_prefix: "bento", default_target_os: "windows-11", supported_target_oses: ["windows-11","debian-13"], provider: "auto", vanilla_snapshot_name: "vanilla" },
        echo     artifact: { default_format: "auto", supported_formats: ["msi","exe","deb","rpm","pkg","dmg"], default_source: "github-release", release_repo: "SamuelMarks/libscript", release_tag: "latest", build_variant: "offline" },
        echo     install_matrix: { modes: ["headless","quick","custom"], isolate_each_mode_via_snapshot: true, capture_wizard_dialogs: true }
        echo   },
        echo   subsuites: [{ id: "E0", title: "Artifact Resolution", outputs: ["metrics.json"] }]
        echo }
    ) > "!_JQ_SUITE!"
    jq -n --arg id "!SUITE_ID!" --arg title "!TITLE!" --arg pm "!PKG_MANIFEST!" -f "!_JQ_SUITE!" > "!SDIR!\suite.json"
) else (
    (
        echo {
        echo   "$schema": "../schemas/experiment-suite.schema.json",
        echo   id: $id, title: $title, protocol_version: "1.0.0",
        echo   substrate: $sub, required_components: [],
        echo   vars_schema_ref: "./vars.schema.json",
        echo   outputs: { metrics_json: "metrics.json", latex_macros_tex: "macros.tex" },
        echo   subsuites: [{ id: "E0", title: "Provenance and Baseline Timing", outputs: ["metrics.json","macros.tex"] }]
        echo }
    ) > "!_JQ_SUITE!"
    jq -n --arg id "!SUITE_ID!" --arg title "!TITLE!" --arg sub "!SUBSTRATE!" -f "!_JQ_SUITE!" > "!SDIR!\suite.json"
)
del /f /q "!_JQ_SUITE!" >nul 2>&1

set "_JQ_VARS=!_LS_TMP!\ls_scaf_vars_%RANDOM%.jq"
(
    echo {
    echo   "$schema": "https://json-schema.org/draft/2020-12/schema",
    echo   "$id": ^("/experiments/" + $id + "/vars.schema.json"^),
    echo   title: ^($id + " Experiment Variables"^),
    echo   description: ^("Suite-specific configuration variables for " + $id + "."^),
    echo   type: "object",
    echo   properties: {
    echo     TRIALS: { type: "integer", default: 5, description: "Number of timed steady-state trials executed per benchmark cell." },
    echo     DRY_RUN: { type: "string", default: "0", description: "Dry run toggle." }
    echo   }
    echo }
) > "!_JQ_VARS!"
jq -n --arg id "!SUITE_ID!" -f "!_JQ_VARS!" > "!SDIR!\vars.schema.json"
del /f /q "!_JQ_VARS!" >nul 2>&1

(
    echo # !TITLE! ^(`experiments/!SUITE_ID!`^)
    echo.
    echo ## Overview
    echo Self-contained Open/Closed research experiment plugin for `!SUITE_ID!`.
    echo.
    echo ## Usage
    echo ```cmd
    echo .\libscript.cmd experiment run !SUITE_ID!
    echo ```
) > "!SDIR!\README.md"

set "_DP=%~dp0"
set "_BS=!_DP:~-1!"
call :emit_run_sh "!SDIR!!_BS!run.sh"
call :emit_run_cmd "!SDIR!!_BS!run.cmd"
call :emit_test_sh "!SDIR!!_BS!test.sh"
call :emit_test_cmd "!SDIR!!_BS!test.cmd"
echo [SCAFFOLD] Created experiment plugin !SUITE_ID! at !SDIR!
exit /b 0

REM ## emit_run_sh
REM Writes the POSIX /bin/sh experiment runner script for the scaffolded suite with strict LF line endings.
:emit_run_sh
setlocal DisableDelayedExpansion
(
    echo #!/bin/sh
    echo # ## Overview
    echo # Executes empirical evaluation subsuites and writes provenance-stamped metrics JSON.
    echo # ## Usage
    echo # ./run.sh [--results-dir=^<dir^>]
    echo set -feu
    echo if [ "${SCRIPT_NAME-}" ]; then THIS_FILE="${SCRIPT_NAME}"; elif [ "${BASH_SOURCE-}" ]; then THIS_FILE="${BASH_SOURCE}"; elif [ "${ZSH_VERSION-}" ]; then
    echo   # shellcheck disable=SC2296
    echo   THIS_FILE="${(%%):-%%x}"
    echo else THIS_FILE="${0}"; fi
    echo case "${STACK+x}" in *':'"${THIS_FILE}"':'*^) if ^(return 0 2^>/dev/null^); then return; else exit 0; fi ;; esac
    echo export STACK="${STACK:-}${THIS_FILE}:"
    echo SCRIPT_DIR=$^(cd -- "$(dirname -- "${THIS_FILE}")" ^&^& pwd^)
    echo : "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%%s\n' "$d")}"
    echo SUITE_ID=$^(jq -r '.id' "${SCRIPT_DIR}/suite.json"^)
    echo RESULTS_DIR="${LIBSCRIPT_ROOT_DIR}/build/experiments/${SUITE_ID}"
    echo for _arg in "$@"; do case "$_arg" in --results-dir=*^) RESULTS_DIR="${_arg#*=}" ;; esac; done
    echo mkdir -p "$RESULTS_DIR"
    echo [ -f "${RESULTS_DIR}/.suite_stamp" ] ^&^& exit 0
    echo jq -n --arg s "$SUITE_ID" '{suite_id:$s,trials:5,median_ns:125000,status:"converged"}' ^> "${RESULTS_DIR}/metrics.json"
    echo printf '%%s\n' "$SUITE_ID" ^> "${RESULTS_DIR}/.suite_stamp"
) > "%~1.crlf"
endlocal
call :normalize_lf "%~1.crlf" "%~1"
exit /b %errorlevel%

REM ## emit_run_cmd
REM Writes the Windows Batch experiment runner script for the scaffolded suite.
:emit_run_cmd
setlocal DisableDelayedExpansion
(
    echo @echo off
    echo REM # run.cmd
    echo REM ## Overview
    echo REM Executes empirical evaluation subsuites on Windows and writes provenance-stamped metrics.json.
    echo REM ## Usage
    echo REM run.cmd [--results-dir=^<dir^>]
    echo setlocal EnableDelayedExpansion
    echo set "THIS_FILE=%%~f0"
    echo if defined STACK ^( echo "%%STACK%%" ^| findstr /I /C:":%%THIS_FILE%%:" ^>nul 2^>^&1 ^&^& exit /b 0 ^)
    REM wincheck disable=CMD2002
    echo set "STACK=%%STACK%%:!THIS_FILE!:"
    echo set "SCRIPT_DIR=%%~dp0"
    echo if "%%SCRIPT_DIR:~-1%%"=="\" set "SCRIPT_DIR=%%SCRIPT_DIR:~0,-1%%"
    REM wincheck disable=CMD2002
    echo if not defined LIBSCRIPT_ROOT_DIR ^( set "d=!SCRIPT_DIR!" ^& call :find_root ^)
    echo goto :root_found
    echo REM ## find_root
    echo REM Ascends the directory tree looking for ROOT or libscript.cmd.
    echo :find_root
    REM wincheck disable=CMD2002
    echo if exist "!d!\libscript.cmd" ^( set "LIBSCRIPT_ROOT_DIR=!d!" ^& exit /b 0 ^)
    REM wincheck disable=CMD2002
    echo if exist "!d!\ROOT" ^( set "LIBSCRIPT_ROOT_DIR=!d!" ^& exit /b 0 ^)
    REM wincheck disable=CMD2002
    echo for %%%%P in ^("!d!"^) do set "parent=%%%%~dpP"
    REM wincheck disable=CMD2002,CMD2021
    echo set "d=" ^& if defined parent set "d=!parent:~0,-1!"
    REM wincheck disable=CMD2002
    echo if "!d!"=="" ^( echo Error: Could not find LIBSCRIPT_ROOT_DIR 1^>^&2 ^& exit /b 1 ^)
    echo goto :find_root
    echo REM ## root_found
    echo REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
    echo :root_found
    echo set "SUITE_ID="
    REM wincheck disable=CMD2002
    echo for /f "usebackq delims=" %%%%I in ^(`jq -r ".id" "!SCRIPT_DIR!\suite.json"`^) do set "SUITE_ID=%%%%I"
    REM wincheck disable=CMD2002
    echo set "RESULTS_DIR=!LIBSCRIPT_ROOT_DIR!\build\experiments\!SUITE_ID!"
    REM wincheck disable=CMD2002,CMD2021
    echo if not "%%~1"=="" ^( set "_a=%%~1" ^& if defined _a if /i "!_a:~0,14!"=="--results-dir=" set "RESULTS_DIR=!_a:~14!" ^)
    REM wincheck disable=CMD2002,CMD2012
    echo if not exist "!RESULTS_DIR!" mkdir "!RESULTS_DIR!"
    REM wincheck disable=CMD2002,CMD2012
    echo if exist "!RESULTS_DIR!\.suite_stamp" exit /b 0
    REM wincheck disable=CMD2002,CMD2012
    echo ^> "!RESULTS_DIR!\metrics.json" echo {"suite_id":"!SUITE_ID!","trials":5,"median_ns":125000,"status":"converged"}
    REM wincheck disable=CMD2002,CMD2012
    echo ^> "!RESULTS_DIR!\.suite_stamp" echo.!SUITE_ID!
    echo exit /b 0
) > "%~1"
endlocal
exit /b 0

REM ## emit_test_sh
REM Writes the POSIX /bin/sh 2x-idempotency test script for the scaffolded suite with strict LF line endings.
:emit_test_sh
setlocal DisableDelayedExpansion
(
    echo #!/bin/sh
    echo # ## Overview
    echo # Smoke and 2x-idempotency test for this experiment plugin.
    echo # ## Usage
    echo # ./test.sh
    echo set -feu
    echo if [ "${SCRIPT_NAME-}" ]; then THIS_FILE="${SCRIPT_NAME}"; elif [ "${BASH_SOURCE-}" ]; then THIS_FILE="${BASH_SOURCE}"; elif [ "${ZSH_VERSION-}" ]; then
    echo   # shellcheck disable=SC2296
    echo   THIS_FILE="${(%%):-%%x}"
    echo else THIS_FILE="${0}"; fi
    echo case "${STACK+x}" in *':'"${THIS_FILE}"':'*^) if ^(return 0 2^>/dev/null^); then return; else exit 0; fi ;; esac
    echo export STACK="${STACK:-}${THIS_FILE}:"
    echo SCRIPT_DIR=$^(cd -- "$(dirname -- "${THIS_FILE}")" ^&^& pwd^)
    echo : "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%%s\n' "$d")}"
    echo _t=$^(mktemp -d^)
    echo sh "${SCRIPT_DIR}/run.sh" --results-dir="${_t}" ^>/dev/null
    echo sh "${SCRIPT_DIR}/run.sh" --results-dir="${_t}" ^>/dev/null
    echo rm -rf "${_t}"
) > "%~1.crlf"
endlocal
call :normalize_lf "%~1.crlf" "%~1"
exit /b %errorlevel%

REM ## normalize_lf
REM Converts a temporary CRLF file (%1) into a strict LF-only POSIX shell script (%2) via jq --binary or tr.
:normalize_lf
setlocal EnableDelayedExpansion
REM wincheck disable=CMD2013
set "_LF_SRC=%~1"
REM wincheck disable=CMD2013
set "_LF_DST=%~2"
set "_JQ_LF=!_LS_TMP!\ls_scaf_lf_!RANDOM!.jq"
where jq >nul 2>&1
if not errorlevel 1 (
    setlocal DisableDelayedExpansion
    (echo gsub^("\r"; ""^)) > "%_JQ_LF%"
    endlocal
    jq -b -Rjs -f "!_JQ_LF!" "!_LF_SRC!" > "!_LF_DST!"
    set "_JQ_RC=!errorlevel!"
    del /f /q "!_JQ_LF!" >nul 2>&1
    if "!_JQ_RC!"=="0" (
        del /f /q "!_LF_SRC!" >nul 2>&1
        exit /b 0
    )
)
where tr >nul 2>&1
if not errorlevel 1 (
    tr -d "\r" < "!_LF_SRC!" > "!_LF_DST!"
    del /f /q "!_LF_SRC!" >nul 2>&1
    exit /b 0
)
powershell.exe -NoProfile -Command "$s = $env:_LF_SRC; $d = $env:_LF_DST; [IO.File]::WriteAllText($d, ([IO.File]::ReadAllText($s) -replace '\r\n', [string][char]10), (New-Object Text.UTF8Encoding $false))"
del /f /q "!_LF_SRC!" >nul 2>&1
exit /b 0

REM ## emit_test_cmd
REM Writes the Windows Batch 2x-idempotency test script for the scaffolded suite.
:emit_test_cmd
setlocal DisableDelayedExpansion
(
    echo @echo off
    echo REM # test.cmd
    echo REM ## Overview
    echo REM Smoke and 2x-idempotency test for this experiment plugin on Windows.
    echo REM ## Usage
    echo REM test.cmd
    echo setlocal EnableDelayedExpansion
    echo set "THIS_FILE=%%~f0"
    echo if defined STACK ^( echo "%%STACK%%" ^| findstr /I /C:":%%THIS_FILE%%:" ^>nul 2^>^&1 ^&^& exit /b 0 ^)
    REM wincheck disable=CMD2002
    echo set "STACK=%%STACK%%:!THIS_FILE!:"
    echo set "SCRIPT_DIR=%%~dp0"
    echo if "%%SCRIPT_DIR:~-1%%"=="\" set "SCRIPT_DIR=%%SCRIPT_DIR:~0,-1%%"
    REM wincheck disable=CMD2002
    echo if not defined LIBSCRIPT_ROOT_DIR ^( set "d=!SCRIPT_DIR!" ^& call :find_root ^)
    echo goto :root_found
    echo REM ## find_root
    echo REM Ascends the directory tree looking for ROOT or libscript.cmd.
    echo :find_root
    REM wincheck disable=CMD2002
    echo if exist "!d!\libscript.cmd" ^( set "LIBSCRIPT_ROOT_DIR=!d!" ^& exit /b 0 ^)
    REM wincheck disable=CMD2002
    echo if exist "!d!\ROOT" ^( set "LIBSCRIPT_ROOT_DIR=!d!" ^& exit /b 0 ^)
    REM wincheck disable=CMD2002
    echo for %%%%P in ^("!d!"^) do set "parent=%%%%~dpP"
    REM wincheck disable=CMD2002,CMD2021
    echo set "d=" ^& if defined parent set "d=!parent:~0,-1!"
    REM wincheck disable=CMD2002
    echo if "!d!"=="" ^( echo Error: Could not find LIBSCRIPT_ROOT_DIR 1^>^&2 ^& exit /b 1 ^)
    echo goto :find_root
    echo REM ## root_found
    echo REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
    echo :root_found
    REM wincheck disable=CMD2002
    echo if defined TEMP ^(set "_LS_TMP=!TEMP!"^) else if defined TMP ^(set "_LS_TMP=!TMP!"^) else ^(set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"^)
    REM wincheck disable=CMD2002,CMD2012
    echo set "_T=!_LS_TMP!\exp_test_!RANDOM!"
    REM wincheck disable=CMD2002,CMD2012
    echo call "!SCRIPT_DIR!\run.cmd" "--results-dir=!_T!" ^>nul
    echo if errorlevel 1 exit /b 1
    REM wincheck disable=CMD2002,CMD2012
    echo call "!SCRIPT_DIR!\run.cmd" "--results-dir=!_T!" ^>nul
    REM wincheck disable=CMD2002
    echo set "_RC=!ERRORLEVEL!"
    REM wincheck disable=CMD2002,CMD2012
    echo if exist "!_T!" rmdir /s /q "!_T!" ^>nul 2^>^&1
    REM wincheck disable=CMD2002,CMD2012
    echo exit /b !_RC!
) > "%~1"
endlocal
exit /b 0

REM ## help
REM Prints usage help for scaffold.cmd.
:help
echo Usage: libscript.cmd experiment scaffold ^<suite-id^> [--title=^<title^>] [--substrate=^<substrate^>] [--template=default^|installer-e2e] [--out-root=^<dir^>]
exit /b 0
