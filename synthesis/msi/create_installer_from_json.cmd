@echo off
REM # create_installer_from_json.cmd
REM
REM ## Overview
REM Generates deterministic POSIX (.sh) and Windows Batch (.cmd) stack installer packages from a JSON manifest using jq and resolve_stack.cmd.
REM
REM ## Usage
REM create_installer_from_json.cmd -f <manifest.json> [-o <output_dir>] [-a <0|1>]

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

REM wincheck disable=CMD2013
set "ALL_DEPS=0"
set "OUTPUT_FOLDER=!LIBSCRIPT_ROOT_DIR!\tmp"
set "FILENAME="
REM wincheck disable=CMD2013
set "BASE=alpine:latest debian:bookworm-slim"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :validate_args

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="-h" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="--help" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="/?" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-?" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-a" (
    REM wincheck disable=CMD2013
    set "ALL_DEPS=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="-b" (
    REM wincheck disable=CMD2013
    set "BASE=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="-f" (
    set "FILENAME=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="-o" (
    set "OUTPUT_FOLDER=%~2"
    set "_SHIFT=2"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo Create install scripts from JSON.
echo   -a whether to install all dependencies (required AND optional)
echo   -b base images for docker
echo   -f filename
echo   -o output folder (defaults to .\tmp)
echo   -h show help text
exit /b 0

REM ## validate_args
REM Validates required command-line arguments and synthesizes installer scripts via jq.
:validate_args
if "!FILENAME!"=="" (
    call :show_help
    echo Error: JSON file must be specified with -f 1>&2
    exit /b 2
)
if not exist "!FILENAME!" (
    call :show_help
    echo Error: JSON file specified with -f must exist 1>&2
    exit /b 2
)

call :ensure_jq
if errorlevel 1 exit /b 1

if not exist "!OUTPUT_FOLDER!" mkdir "!OUTPUT_FOLDER!"
set "PLAN_OUT=!OUTPUT_FOLDER!\execution-plan.json"
call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "!FILENAME!" "!PLAN_OUT!"
if errorlevel 1 exit /b 1

set "APP_NAME=libscript-stack"
for /f "usebackq delims=" %%N in (`jq -r --arg def "libscript-stack" ".name // .profile_name // $def" "!FILENAME!"`) do set "APP_NAME=%%N"

set "_POSIX_ROOT="
if defined LIBSCRIPT_ROOT_DIR set "_POSIX_ROOT=!LIBSCRIPT_ROOT_DIR:\=/!"
set "INSTALL_SH=!OUTPUT_FOLDER!\install_!APP_NAME!.sh"
set "INSTALL_SH_TMP=!OUTPUT_FOLDER!\install_!APP_NAME!.sh.tmp"
set "INSTALL_CMD=!OUTPUT_FOLDER!\install_!APP_NAME!.cmd"
call :emit_generated_installers
call :normalize_lf "!INSTALL_SH_TMP!" "!INSTALL_SH!"
echo [OK] Generated installer plan and scripts in !OUTPUT_FOLDER!
exit /b 0

REM ## ensure_jq
REM Bootstraps _lib\utilities\jq when jq is not already available on PATH.
:ensure_jq
where jq >nul 2>&1
if not errorlevel 1 exit /b 0
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
where jq >nul 2>&1
if not errorlevel 1 exit /b 0
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install jq latest >nul 2>&1
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
where jq >nul 2>&1
exit /b !ERRORLEVEL!

REM ## emit_generated_installers
REM Emits canonical install_<app>.sh and install_<app>.cmd scripts with delayed expansion disabled.
:emit_generated_installers
set "_SD=SCRIPT_DIR"
set "_DV=d"
setlocal DisableDelayedExpansion
set "_B=!"
>  "%INSTALL_SH_TMP%" echo #!/bin/sh
>> "%INSTALL_SH_TMP%" echo # ## Overview
>> "%INSTALL_SH_TMP%" echo # Generated stack installer for %APP_NAME%.
>> "%INSTALL_SH_TMP%" echo #
>> "%INSTALL_SH_TMP%" echo # ## Usage
>> "%INSTALL_SH_TMP%" echo # ./install_%APP_NAME%.sh [args...]
>> "%INSTALL_SH_TMP%" echo.
>> "%INSTALL_SH_TMP%" echo set -feu
>> "%INSTALL_SH_TMP%" echo.
>> "%INSTALL_SH_TMP%" echo if [ "${SCRIPT_NAME-}" ]; then
>> "%INSTALL_SH_TMP%" echo   THIS_FILE="${SCRIPT_NAME}"
>> "%INSTALL_SH_TMP%" echo elif [ "${BASH_SOURCE-}" ]; then
>> "%INSTALL_SH_TMP%" echo   THIS_FILE="${BASH_SOURCE}"
>> "%INSTALL_SH_TMP%" echo elif [ "${ZSH_VERSION-}" ]; then
>> "%INSTALL_SH_TMP%" echo   # shellcheck disable=SC2296
>> "%INSTALL_SH_TMP%" echo   THIS_FILE="${(%%):-%%x}"
>> "%INSTALL_SH_TMP%" echo else
>> "%INSTALL_SH_TMP%" echo   THIS_FILE="${0}"
>> "%INSTALL_SH_TMP%" echo fi
>> "%INSTALL_SH_TMP%" echo.
>> "%INSTALL_SH_TMP%" echo case "${STACK+x}" in
>> "%INSTALL_SH_TMP%" echo   *':'"${THIS_FILE}"':'*^)
>> "%INSTALL_SH_TMP%" echo     printf '[STOP]     processing "%%s"\n' "${THIS_FILE}" ^>^&2
>> "%INSTALL_SH_TMP%" echo     if ^(return 0 2^>/dev/null^); then return; else exit 0; fi ;;
>> "%INSTALL_SH_TMP%" echo   *^) printf '[CONTINUE] processing "%%s"\n' "${THIS_FILE}" ^>^&2 ;;
>> "%INSTALL_SH_TMP%" echo esac
>> "%INSTALL_SH_TMP%" echo export STACK="${STACK:-}${THIS_FILE}"':'
>> "%INSTALL_SH_TMP%" echo SCRIPT_DIR=$^(cd -- "$(dirname -- "${THIS_FILE}")" ^&^& pwd^)
>> "%INSTALL_SH_TMP%" echo : "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; if [ -f "$d/libscript.sh" ]; then printf '%%s\n' "$d"; else printf '%%s\n' "%_POSIX_ROOT%"; fi)}"
>> "%INSTALL_SH_TMP%" echo unset SCRIPT_NAME ^|^| true
>> "%INSTALL_SH_TMP%" echo.
>> "%INSTALL_SH_TMP%" echo if jq -e '.stages' "${SCRIPT_DIR}/execution-plan.json" ^>/dev/null 2^>^&1; then
>> "%INSTALL_SH_TMP%" echo   exec "${LIBSCRIPT_ROOT_DIR}/engine/solver/execute_plan.sh" "${SCRIPT_DIR}/execution-plan.json" "$@"
>> "%INSTALL_SH_TMP%" echo fi
>> "%INSTALL_SH_TMP%" echo for _pkg in $^(jq -r '.selected[]?.name // empty' "${SCRIPT_DIR}/execution-plan.json"^); do
>> "%INSTALL_SH_TMP%" echo   "${LIBSCRIPT_ROOT_DIR}/libscript.sh" install "$_pkg" latest
>> "%INSTALL_SH_TMP%" echo done

>  "%INSTALL_CMD%" echo @echo off
>> "%INSTALL_CMD%" echo REM # install_%APP_NAME%.cmd
>> "%INSTALL_CMD%" echo REM
>> "%INSTALL_CMD%" echo REM ## Overview
>> "%INSTALL_CMD%" echo REM Generated Windows Batch stack installer for %APP_NAME%.
>> "%INSTALL_CMD%" echo REM
>> "%INSTALL_CMD%" echo REM ## Usage
>> "%INSTALL_CMD%" echo REM install_%APP_NAME%.cmd [args...]
>> "%INSTALL_CMD%" echo.
>> "%INSTALL_CMD%" echo setlocal EnableDelayedExpansion
>> "%INSTALL_CMD%" echo set "THIS_FILE=%%~f0"
>> "%INSTALL_CMD%" echo.
>> "%INSTALL_CMD%" echo if defined STACK ^(
>> "%INSTALL_CMD%" echo     echo "%%STACK%%" ^| findstr /I /C:":%%THIS_FILE%%:" ^>nul 2^>^&1
>> "%INSTALL_CMD%" echo     if not errorlevel 1 ^(
>> "%INSTALL_CMD%" echo         echo [STOP] processing "%_B%THIS_FILE%_B%" ^>^&2
>> "%INSTALL_CMD%" echo         exit /b 0
>> "%INSTALL_CMD%" echo     ^)
>> "%INSTALL_CMD%" echo ^)
>> "%INSTALL_CMD%" echo set "STACK=%%STACK%%:%_B%THIS_FILE%_B%:"
>> "%INSTALL_CMD%" echo.
>> "%INSTALL_CMD%" echo set "SCRIPT_DIR=%%~dp0"
>> "%INSTALL_CMD%" echo if "%%SCRIPT_DIR:~-1%%"=="\" set "SCRIPT_DIR=%%SCRIPT_DIR:~0,-1%%"
>> "%INSTALL_CMD%" echo.
>> "%INSTALL_CMD%" echo if not defined LIBSCRIPT_ROOT_DIR ^(
>> "%INSTALL_CMD%" echo     set "d=%_B%%_SD%%_B%"
>> "%INSTALL_CMD%" echo     call :find_root
>> "%INSTALL_CMD%" echo ^)
>> "%INSTALL_CMD%" echo goto :root_found
>> "%INSTALL_CMD%" echo.
>> "%INSTALL_CMD%" echo REM ## find_root
>> "%INSTALL_CMD%" echo REM Ascends the directory tree looking for ROOT or libscript.cmd.
>> "%INSTALL_CMD%" echo :find_root
>> "%INSTALL_CMD%" echo if exist "%_B%%_DV%%_B%\libscript.cmd" ^(
>> "%INSTALL_CMD%" echo     set "LIBSCRIPT_ROOT_DIR=%_B%%_DV%%_B%"
>> "%INSTALL_CMD%" echo     exit /b 0
>> "%INSTALL_CMD%" echo ^)
>> "%INSTALL_CMD%" echo if exist "%_B%%_DV%%_B%\ROOT" ^(
>> "%INSTALL_CMD%" echo     set "LIBSCRIPT_ROOT_DIR=%_B%%_DV%%_B%"
>> "%INSTALL_CMD%" echo     exit /b 0
>> "%INSTALL_CMD%" echo ^)
>> "%INSTALL_CMD%" echo for %%%%P in ^("%_B%%_DV%%_B%"^) do set "parent=%%%%~dpP"
>> "%INSTALL_CMD%" echo set "d=" ^& if defined parent set "d=%_B%parent:~0,-1%_B%"
>> "%INSTALL_CMD%" echo if "%_B%%_DV%%_B%"=="" ^(
>> "%INSTALL_CMD%" echo     set "LIBSCRIPT_ROOT_DIR=%LIBSCRIPT_ROOT_DIR%"
>> "%INSTALL_CMD%" echo     exit /b 0
>> "%INSTALL_CMD%" echo ^)
>> "%INSTALL_CMD%" echo goto :find_root
>> "%INSTALL_CMD%" echo.
>> "%INSTALL_CMD%" echo REM ## root_found
>> "%INSTALL_CMD%" echo REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
>> "%INSTALL_CMD%" echo :root_found
>> "%INSTALL_CMD%" echo jq -e ".stages" "%_B%%_SD%%_B%\execution-plan.json" ^>nul 2^>^&1
>> "%INSTALL_CMD%" echo if not errorlevel 1 ^(
>> "%INSTALL_CMD%" echo     call "%_B%LIBSCRIPT_ROOT_DIR%_B%\engine\solver\execute_plan.cmd" "%_B%%_SD%%_B%\execution-plan.json" %%*
>> "%INSTALL_CMD%" echo     exit /b %_B%ERRORLEVEL%_B%
>> "%INSTALL_CMD%" echo ^)
>> "%INSTALL_CMD%" echo for /f "usebackq delims=" %%%%P in ^(`jq -r ".selected[]?.name // empty" "%_B%%_SD%%_B%\execution-plan.json"`^) do ^(
>> "%INSTALL_CMD%" echo     call "%_B%LIBSCRIPT_ROOT_DIR%_B%\libscript.cmd" install "%%%%P" latest ^|^| exit /b 1
>> "%INSTALL_CMD%" echo ^)
>> "%INSTALL_CMD%" echo exit /b 0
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
powershell.exe -NoProfile -Command "$s = $env:_LF_SRC; $d = $env:_LF_DST; $crlf = [string][char]13 + [char]10; $lf = [string][char]10; [IO.File]::WriteAllText($d, [IO.File]::ReadAllText($s).Replace($crlf, $lf), (New-Object Text.UTF8Encoding $false))"
del /f /q "!_LF_SRC!" >nul 2>&1
exit /b 0
