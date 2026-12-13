@echo off
REM # create_installer_from_json.cmd
REM ## Overview
REM Generates deterministic execution plans, synthesized packaging.json metadata, and macOS .pkg/.dmg build scripts on Windows from a declarative libscript.json manifest.
REM ## Usage
REM call synthesis\macos\create_installer_from_json.cmd -f <manifest.json> [-o <output_dir>] [-a <0|1>] [--build-pkg] [--build-dmg]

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
set "_ALL_DEPS=0"
set "OUTPUT_FOLDER=!LIBSCRIPT_ROOT_DIR!\tmp"
set "FILENAME="
set "BUILD_PKG=0"
set "BUILD_DMG=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b !errorlevel!
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :generate_all

REM ## parse_args
REM Parses CLI flags for JSON-to-macOS installer generation on Windows.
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
) else if /i "!_A!"=="-?" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-a" (
    set "_ALL_DEPS=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="-f" (
    set "FILENAME=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--file" (
    set "FILENAME=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="-o" (
    set "OUTPUT_FOLDER=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--out-dir" (
    set "OUTPUT_FOLDER=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--build-pkg" (
    set "BUILD_PKG=1"
) else if /i "!_A!"=="--build-dmg" (
    set "BUILD_DMG=1"
) else if /i "!_A!"=="-v" (
    set "_SHIFT=1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 -f ^<manifest.json^> [-o ^<output_dir^>] [-a ^<0^|1^>] [--build-pkg] [--build-dmg]
exit /b 0

REM ## generate_all
REM Invokes engine\solver\resolve_stack.cmd and writes packaging.json + build_macos_<slug>.sh/.cmd.
:generate_all
if "!FILENAME!"=="" ( echo [ERROR] JSON file must be specified with -f 1>&2 & exit /b 2 )
if not exist "!FILENAME!" ( echo [ERROR] JSON file not found: !FILENAME! 1>&2 & exit /b 2 )
if not exist "!OUTPUT_FOLDER!" mkdir "!OUTPUT_FOLDER!" 2>nul

REM wincheck disable=CMD2013
set "ALL_DEPS=!_ALL_DEPS!"
set "PLAN_OUT=!OUTPUT_FOLDER!\execution-plan.json"
call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "!FILENAME!" "!PLAN_OUT!"
if errorlevel 1 exit /b 2

call :resolve_jq
if "!JQ_BIN!"=="" ( echo [ERROR] jq is required 1>&2 & exit /b 1 )

set "APP_NAME=libscript-stack"
set "APP_VER=1.0.0"
set "SLUG=stack"

set "_JQ_META=!OUTPUT_FOLDER!\gen_meta.jq"
(
    echo if $field == "name" then ^(.name // .profile_name // "libscript-stack"^)
    echo elif $field == "ver" then ^(.version // "1.0.0"^)
    echo else ^(^(.name // .profile_name // "libscript-stack"^) ^| ascii_downcase ^| gsub^("[^a-z0-9]+"; "-"^) ^| sub^("^-+"; ""^) ^| sub^("-+$"; ""^) ^| if . == "" then "stack" else . end^)
    echo end
) > "!_JQ_META!"
for /f "usebackq delims=" %%N in (`""!JQ_BIN!" -r --arg field "name" -f "!_JQ_META!" "!FILENAME!""`) do set "APP_NAME=%%N"
for /f "usebackq delims=" %%V in (`""!JQ_BIN!" -r --arg field "ver" -f "!_JQ_META!" "!FILENAME!""`) do set "APP_VER=%%V"
for /f "usebackq delims=" %%S in (`""!JQ_BIN!" -r --arg field "slug" -f "!_JQ_META!" "!FILENAME!""`) do set "SLUG=%%S"
del /f /q "!_JQ_META!" 2>nul
if "!SLUG!"=="" set "SLUG=stack"

for /f "usebackq tokens=*" %%G in (`call "!LIBSCRIPT_ROOT_DIR!\engine\common\uuid_gen.cmd" "6ba7b810-9dad-11d1-80b4-00c04fd430c8" "macos|!SLUG!"`) do set "UPG_GUID=%%G"

set "_JQ_PKG=!OUTPUT_FOLDER!\gen_pkg.jq"
(
    echo {
    echo   name: $name,
    echo   title: $title,
    echo   version: $ver,
    echo   publisher: "LibScript Open Source Project",
    echo   upgrade_code: $upg,
    echo   bundle_identifier: $bid,
    echo   topology: "standalone",
    echo   features: ^(^($plan[0].selected // []^) ^| map^({id: .name, title: .name, description: ^("Installs " + .name^), default: true, mandatory: false}^)^)
    echo }
) > "!_JQ_PKG!"
"!JQ_BIN!" -n --arg name "!SLUG!" --arg title "!APP_NAME!" --arg ver "!APP_VER!" --arg upg "!UPG_GUID!" --arg bid "org.libscript.pkg.!SLUG!" --slurpfile plan "!PLAN_OUT!" -f "!_JQ_PKG!" > "!OUTPUT_FOLDER!\packaging.json"
del /f /q "!_JQ_PKG!" 2>nul

set "_POSIX_ROOT="
if defined LIBSCRIPT_ROOT_DIR set "_POSIX_ROOT=!LIBSCRIPT_ROOT_DIR:\=/!"
set "BUILD_MAC_SH=!OUTPUT_FOLDER!\build_macos_!SLUG!.sh"
set "BUILD_MAC_SH_TMP=!OUTPUT_FOLDER!\build_macos_!SLUG!.sh.tmp"
set "BUILD_MAC_CMD=!OUTPUT_FOLDER!\build_macos_!SLUG!.cmd"
call :emit_generated_macos_builders
call :normalize_lf "!BUILD_MAC_SH_TMP!" "!BUILD_MAC_SH!"

if "!BUILD_PKG!"=="1" (
    call "!SCRIPT_DIR!\build_pkg.cmd" "!OUTPUT_FOLDER!\packaging.json" --out "!OUTPUT_FOLDER!\!SLUG!-!APP_VER!.pkg"
)
if "!BUILD_DMG!"=="1" (
    if exist "!SCRIPT_DIR!\build_dmg.cmd" (
        call "!SCRIPT_DIR!\build_dmg.cmd" "!OUTPUT_FOLDER!\packaging.json" --out "!OUTPUT_FOLDER!\!SLUG!-!APP_VER!.dmg"
    )
)
echo [OK] Generated macOS packaging spec, execution plan, and build runner in !OUTPUT_FOLDER!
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

REM ## emit_generated_macos_builders
REM Emits canonical paired build_macos_<slug>.sh and build_macos_<slug>.cmd scripts.
:emit_generated_macos_builders
set "_SD=SCRIPT_DIR"
set "_DV=d"
setlocal DisableDelayedExpansion
set "_B=!"
>  "%BUILD_MAC_SH_TMP%" echo #!/bin/sh
>> "%BUILD_MAC_SH_TMP%" echo # ## Overview
>> "%BUILD_MAC_SH_TMP%" echo # Generated macOS .pkg ^& .dmg builder for %APP_NAME%.
>> "%BUILD_MAC_SH_TMP%" echo #
>> "%BUILD_MAC_SH_TMP%" echo # ## Usage
>> "%BUILD_MAC_SH_TMP%" echo # ./build_macos_%SLUG%.sh [--online^|--offline] [--format pkg^|dmg]
>> "%BUILD_MAC_SH_TMP%" echo.
>> "%BUILD_MAC_SH_TMP%" echo set -feu
>> "%BUILD_MAC_SH_TMP%" echo if [ "${SCRIPT_NAME-}" ]; then
>> "%BUILD_MAC_SH_TMP%" echo   THIS_FILE="${SCRIPT_NAME}"
>> "%BUILD_MAC_SH_TMP%" echo elif [ "${BASH_SOURCE-}" ]; then
>> "%BUILD_MAC_SH_TMP%" echo   THIS_FILE="${BASH_SOURCE}"
>> "%BUILD_MAC_SH_TMP%" echo elif [ "${ZSH_VERSION-}" ]; then
>> "%BUILD_MAC_SH_TMP%" echo   # shellcheck disable=SC2296
>> "%BUILD_MAC_SH_TMP%" echo   THIS_FILE="${(%%):-%%x}"
>> "%BUILD_MAC_SH_TMP%" echo else
>> "%BUILD_MAC_SH_TMP%" echo   THIS_FILE="${0}"
>> "%BUILD_MAC_SH_TMP%" echo fi
>> "%BUILD_MAC_SH_TMP%" echo case "${STACK+x}" in
>> "%BUILD_MAC_SH_TMP%" echo   *':'"${THIS_FILE}"':'*^)
>> "%BUILD_MAC_SH_TMP%" echo     printf '[STOP]     processing "%%s"\n' "${THIS_FILE}" ^>^&2
>> "%BUILD_MAC_SH_TMP%" echo     if ^(return 0 2^>/dev/null^); then return; else exit 0; fi ;;
>> "%BUILD_MAC_SH_TMP%" echo   *^) printf '[CONTINUE] processing "%%s"\n' "${THIS_FILE}" ^>^&2 ;;
>> "%BUILD_MAC_SH_TMP%" echo esac
>> "%BUILD_MAC_SH_TMP%" echo export STACK="${STACK:-}${THIS_FILE}"':'
>> "%BUILD_MAC_SH_TMP%" echo SCRIPT_DIR=$^(cd -- "$(dirname -- "${THIS_FILE}")" ^&^& pwd^)
>> "%BUILD_MAC_SH_TMP%" echo : "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; if [ -f "$d/libscript.sh" ]; then printf '%%s\n' "$d"; else printf '%%s\n' "%_POSIX_ROOT%"; fi)}"
>> "%BUILD_MAC_SH_TMP%" echo unset SCRIPT_NAME ^|^| true
>> "%BUILD_MAC_SH_TMP%" echo exec "${LIBSCRIPT_ROOT_DIR}/synthesis/macos/build_pkg.sh" "${SCRIPT_DIR}/packaging.json" --out-dir "$SCRIPT_DIR" "$@"

>  "%BUILD_MAC_CMD%" echo @echo off
>> "%BUILD_MAC_CMD%" echo REM # build_macos_%SLUG%.cmd
>> "%BUILD_MAC_CMD%" echo REM
>> "%BUILD_MAC_CMD%" echo REM ## Overview
>> "%BUILD_MAC_CMD%" echo REM Generated Windows Batch companion macOS .pkg ^& .dmg builder for %APP_NAME%.
>> "%BUILD_MAC_CMD%" echo REM
>> "%BUILD_MAC_CMD%" echo REM ## Usage
>> "%BUILD_MAC_CMD%" echo REM build_macos_%SLUG%.cmd [--online^|--offline] [--format pkg^|dmg]
>> "%BUILD_MAC_CMD%" echo.
>> "%BUILD_MAC_CMD%" echo setlocal EnableDelayedExpansion
>> "%BUILD_MAC_CMD%" echo set "THIS_FILE=%%~f0"
>> "%BUILD_MAC_CMD%" echo.
>> "%BUILD_MAC_CMD%" echo if defined STACK ^(
>> "%BUILD_MAC_CMD%" echo     echo "%%STACK%%" ^| findstr /I /C:":%%THIS_FILE%%:" ^>nul 2^>^&1
>> "%BUILD_MAC_CMD%" echo     if not errorlevel 1 ^(
>> "%BUILD_MAC_CMD%" echo         echo [STOP] processing "%_B%THIS_FILE%_B%" ^>^&2
>> "%BUILD_MAC_CMD%" echo         exit /b 0
>> "%BUILD_MAC_CMD%" echo     ^)
>> "%BUILD_MAC_CMD%" echo ^)
>> "%BUILD_MAC_CMD%" echo set "STACK=%%STACK%%:%_B%THIS_FILE%_B%:"
>> "%BUILD_MAC_CMD%" echo.
>> "%BUILD_MAC_CMD%" echo set "SCRIPT_DIR=%%~dp0"
>> "%BUILD_MAC_CMD%" echo if "%%SCRIPT_DIR:~-1%%"=="\" set "SCRIPT_DIR=%%SCRIPT_DIR:~0,-1%%"
>> "%BUILD_MAC_CMD%" echo.
>> "%BUILD_MAC_CMD%" echo if not defined LIBSCRIPT_ROOT_DIR ^(
>> "%BUILD_MAC_CMD%" echo     set "d=%_B%%_SD%%_B%"
>> "%BUILD_MAC_CMD%" echo     call :find_root
>> "%BUILD_MAC_CMD%" echo ^)
>> "%BUILD_MAC_CMD%" echo goto :root_found
>> "%BUILD_MAC_CMD%" echo.
>> "%BUILD_MAC_CMD%" echo REM ## find_root
>> "%BUILD_MAC_CMD%" echo REM Ascends the directory tree looking for ROOT or libscript.cmd.
>> "%BUILD_MAC_CMD%" echo :find_root
>> "%BUILD_MAC_CMD%" echo if exist "%_B%%_DV%%_B%\libscript.cmd" ^(
>> "%BUILD_MAC_CMD%" echo     set "LIBSCRIPT_ROOT_DIR=%_B%%_DV%%_B%"
>> "%BUILD_MAC_CMD%" echo     exit /b 0
>> "%BUILD_MAC_CMD%" echo ^)
>> "%BUILD_MAC_CMD%" echo if exist "%_B%%_DV%%_B%\ROOT" ^(
>> "%BUILD_MAC_CMD%" echo     set "LIBSCRIPT_ROOT_DIR=%_B%%_DV%%_B%"
>> "%BUILD_MAC_CMD%" echo     exit /b 0
>> "%BUILD_MAC_CMD%" echo ^)
>> "%BUILD_MAC_CMD%" echo for %%%%P in ^("%_B%%_DV%%_B%"^) do set "parent=%%%%~dpP"
>> "%BUILD_MAC_CMD%" echo set "d=" ^& if defined parent set "d=%_B%parent:~0,-1%_B%"
>> "%BUILD_MAC_CMD%" echo if "%_B%%_DV%%_B%"=="" ^(
>> "%BUILD_MAC_CMD%" echo     set "LIBSCRIPT_ROOT_DIR=%LIBSCRIPT_ROOT_DIR%"
>> "%BUILD_MAC_CMD%" echo     exit /b 0
>> "%BUILD_MAC_CMD%" echo ^)
>> "%BUILD_MAC_CMD%" echo goto :find_root
>> "%BUILD_MAC_CMD%" echo.
>> "%BUILD_MAC_CMD%" echo REM ## root_found
>> "%BUILD_MAC_CMD%" echo REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
>> "%BUILD_MAC_CMD%" echo :root_found
>> "%BUILD_MAC_CMD%" echo call "%_B%LIBSCRIPT_ROOT_DIR%_B%\synthesis\macos\build_pkg.cmd" "%_B%%_SD%%_B%\packaging.json" --out-dir "%_B%%_SD%%_B%" %%*
>> "%BUILD_MAC_CMD%" echo exit /b %_B%ERRORLEVEL%_B%
endlocal
exit /b 0

REM ## normalize_lf
REM Converts a temporary CRLF file (%1) into a strict LF-only POSIX shell script (%2).
:normalize_lf
setlocal EnableDelayedExpansion
set "_LF_SRC=%~1"
set "_LF_DST=%~2"
where tr >nul 2>&1
if not errorlevel 1 (
    tr -d "\r" < "!_LF_SRC!" > "!_LF_DST!"
    del /f /q "!_LF_SRC!" >nul 2>&1
    exit /b 0
)
powershell.exe -NoProfile -Command "$s = $env:_LF_SRC; $d = $env:_LF_DST; [IO.File]::WriteAllText($d, [IO.File]::ReadAllText($s).Replace([string][char]13, ''), (New-Object Text.UTF8Encoding $false))"
del /f /q "!_LF_SRC!" >nul 2>&1
exit /b 0
