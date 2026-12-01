@echo off
:: # create_installer_from_json.cmd
::
:: ## Overview
:: Generates deterministic POSIX (.sh) and Windows Batch (.cmd) stack installer packages from a JSON manifest using jq and resolve_stack.cmd.
::
:: ## Usage
:: create_installer_from_json.cmd -f <manifest.json> [-o <output_dir>] [-a <0|1>]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found

set "ALL_DEPS=0"
set "OUTPUT_FOLDER=!LIBSCRIPT_ROOT_DIR!\tmp"
set "FILENAME="
set "BASE=alpine:latest debian:bookworm-slim"
goto :parse_args

:: ## parse_args
:: Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" goto :validate_args
if /i "%~1"=="-h" goto :show_help
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="/?" goto :show_help
if /i "%~1"=="-?" goto :show_help
if /i "%~1"=="-a" (
    set "ALL_DEPS=%~2"
    shift
    shift
    goto :parse_args
)
if /i "%~1"=="-b" (
    set "BASE=%~2"
    shift
    shift
    goto :parse_args
)
if /i "%~1"=="-f" (
    set "FILENAME=%~2"
    shift
    shift
    goto :parse_args
)
if /i "%~1"=="-o" (
    set "OUTPUT_FOLDER=%~2"
    shift
    shift
    goto :parse_args
)
shift
goto :parse_args

:: ## show_help
:: Displays command-line usage instructions and available options.
:show_help
echo Create install scripts from JSON.
echo   -a whether to install all dependencies (required AND optional)
echo   -b base images for docker
echo   -f filename
echo   -o output folder (defaults to .\tmp)
echo   -h show help text
exit /b 0

:: ## validate_args
:: Validates required command-line arguments and synthesizes installer scripts via jq.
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
for /f "usebackq delims=" %%N in (`jq -r ".name // .profile_name // \"libscript-stack\"" "!FILENAME!"`) do set "APP_NAME=%%N"

set "INSTALL_SH=!OUTPUT_FOLDER!\install_!APP_NAME!.sh"
set "INSTALL_CMD=!OUTPUT_FOLDER!\install_!APP_NAME!.cmd"
call :emit_generated_installers
echo [OK] Generated installer plan and scripts in !OUTPUT_FOLDER!
exit /b 0

:: ## ensure_jq
:: Bootstraps _lib\utilities\jq when jq is not already available on PATH.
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

:: ## emit_generated_installers
:: Emits canonical install_<app>.sh and install_<app>.cmd scripts with delayed expansion disabled.
:emit_generated_installers
setlocal DisableDelayedExpansion
>  "%INSTALL_SH%" echo #!/bin/sh
>> "%INSTALL_SH%" echo # ## Overview
>> "%INSTALL_SH%" echo # Generated stack installer for %APP_NAME%.
>> "%INSTALL_SH%" echo #
>> "%INSTALL_SH%" echo # ## Usage
>> "%INSTALL_SH%" echo # ./install_%APP_NAME%.sh [args...]
>> "%INSTALL_SH%" echo.
>> "%INSTALL_SH%" echo set -feu
>> "%INSTALL_SH%" echo if [ "${SCRIPT_NAME-}" ]; then
>> "%INSTALL_SH%" echo   THIS_FILE="${SCRIPT_NAME}"
>> "%INSTALL_SH%" echo elif [ "${BASH_SOURCE-}" ]; then
>> "%INSTALL_SH%" echo   THIS_FILE="${BASH_SOURCE}"
>> "%INSTALL_SH%" echo elif [ "${ZSH_VERSION-}" ]; then
>> "%INSTALL_SH%" echo   # shellcheck disable=SC2296
>> "%INSTALL_SH%" echo   THIS_FILE="${^(%%^):-%%x}"
>> "%INSTALL_SH%" echo else
>> "%INSTALL_SH%" echo   THIS_FILE="${0}"
>> "%INSTALL_SH%" echo fi
>> "%INSTALL_SH%" echo case "${STACK+x}" in
>> "%INSTALL_SH%" echo   *':'"${THIS_FILE}"':'*^)
>> "%INSTALL_SH%" echo     printf '[STOP]     processing "%%s"\n' "${THIS_FILE}" ^>^&2
>> "%INSTALL_SH%" echo     if ^(return 0 2^>/dev/null^); then return; else exit 0; fi ;;
>> "%INSTALL_SH%" echo   *^) printf '[CONTINUE] processing "%%s"\n' "${THIS_FILE}" ^>^&2 ;;
>> "%INSTALL_SH%" echo esac
>> "%INSTALL_SH%" echo export STACK="${STACK:-}${THIS_FILE}"':'
>> "%INSTALL_SH%" echo SCRIPT_DIR=$^(cd -- "$^(dirname -- "${THIS_FILE}"^)" ^&^& pwd^)
>> "%INSTALL_SH%" echo : "${LIBSCRIPT_ROOT_DIR:=%LIBSCRIPT_ROOT_DIR%}"
>> "%INSTALL_SH%" echo unset SCRIPT_NAME ^|^| true
>> "%INSTALL_SH%" echo exec "${LIBSCRIPT_ROOT_DIR}/engine/solver/execute_plan.sh" "${SCRIPT_DIR}/execution-plan.json" "$@"

>  "%INSTALL_CMD%" echo @echo off
>> "%INSTALL_CMD%" echo :: # install_%APP_NAME%.cmd
>> "%INSTALL_CMD%" echo ::
>> "%INSTALL_CMD%" echo :: ## Overview
>> "%INSTALL_CMD%" echo :: Generated Windows Batch stack installer for %APP_NAME%.
>> "%INSTALL_CMD%" echo ::
>> "%INSTALL_CMD%" echo :: ## Usage
>> "%INSTALL_CMD%" echo :: install_%APP_NAME%.cmd [args...]
>> "%INSTALL_CMD%" echo.
>> "%INSTALL_CMD%" echo setlocal EnableDelayedExpansion
>> "%INSTALL_CMD%" echo set "THIS_FILE=%%~f0"
>> "%INSTALL_CMD%" echo if defined STACK (
REM wincheck disable=CMD2002
>> "%INSTALL_CMD%" echo     echo "!STACK!" ^| findstr /I /C:":!THIS_FILE!:" ^>nul 2^>^&1
>> "%INSTALL_CMD%" echo     if not errorlevel 1 (
REM wincheck disable=CMD2002
>> "%INSTALL_CMD%" echo         echo [STOP] processing "!THIS_FILE!" ^>^&2
>> "%INSTALL_CMD%" echo         exit /b 0
>> "%INSTALL_CMD%" echo     )
>> "%INSTALL_CMD%" echo )
REM wincheck disable=CMD2002
>> "%INSTALL_CMD%" echo set "STACK=%%STACK%%:!THIS_FILE!:"
>> "%INSTALL_CMD%" echo if not defined LIBSCRIPT_ROOT_DIR set "LIBSCRIPT_ROOT_DIR=%LIBSCRIPT_ROOT_DIR%"
>> "%INSTALL_CMD%" echo call "%%LIBSCRIPT_ROOT_DIR%%\engine\solver\execute_plan.cmd" "%%~dp0execution-plan.json" %%*
REM wincheck disable=CMD2002
>> "%INSTALL_CMD%" echo exit /b !ERRORLEVEL!
endlocal
exit /b 0
