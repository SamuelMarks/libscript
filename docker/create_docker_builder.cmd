@echo off
REM # create_docker_builder.cmd
REM
REM ## Overview
REM Creates Docker builder scripts (`docker_builder.cmd`, `docker_builder_parallel.cmd`, `docker_builder.sh`, `docker_builder_parallel.sh`) on Windows with full CLI option parity (`-p`, `-s`, `-i`, `-v`, `-h`).
REM
REM ## Usage
REM docker\create_docker_builder.cmd [-p <prefix>] [-s <suffix>] [-i <input_dir>] [-v] [-h]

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
if "!DOCKER_IMAGE_PREFIX!"=="" set "DOCKER_IMAGE_PREFIX="
if "!DOCKER_IMAGE_SUFFIX!"=="" set "DOCKER_IMAGE_SUFFIX="
if "!DOCKER_BUILD_ARGS!"=="" set "DOCKER_BUILD_ARGS="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1

set "PREFIX=%DOCKER_IMAGE_PREFIX%"
if "!PREFIX!"=="" set "PREFIX=deploysh-"
set "SUFFIX=%DOCKER_IMAGE_SUFFIX%"
if "!SUFFIX!"=="" set "SUFFIX=-latest"
set "INPUT_DIRECTORY="
set "VERBOSE=0"
set "_CDB_HELP=0"
call :parse_args %*
if "!_CDB_HELP!"=="1" (
    call :show_help_ok
    exit /b !errorlevel!
)
if "!_CDB_HELP!"=="2" (
    call :show_help_err
    exit /b !errorlevel!
)
goto :args_done

REM ## parse_args
REM Parses command-line flags matching create_docker_builder.sh.
:parse_args
if "%~1"=="" exit /b 0
if /I "%~1"=="--help" set "_CDB_HELP=1"
if /I "%~1"=="-?" set "_CDB_HELP=1"
if /I "%~1"=="/?" set "_CDB_HELP=1"
if /I "%~1"=="-h" set "_CDB_HELP=2"
if not "!_CDB_HELP!"=="0" exit /b 0
set "_CDB_SH=1"
if "%~1"=="-p" (
    set "PREFIX=%~2"
    set "_CDB_SH=2"
) else if "%~1"=="-s" (
    set "SUFFIX=%~2"
    set "_CDB_SH=2"
) else if "%~1"=="-i" (
    set "INPUT_DIRECTORY=%~2"
    set "_CDB_SH=2"
) else if "%~1"=="-v" (
    set /a "VERBOSE+=1"
)
shift
if "!_CDB_SH!"=="2" shift
goto :parse_args

REM ## args_done
REM Generates idempotent serial and parallel Docker builder scripts in the target directory.
:args_done
if not "!INPUT_DIRECTORY!"=="" pushd "!INPUT_DIRECTORY!"

set "DOCKER_BUILD_ARGS_VAL=%DOCKER_BUILD_ARGS%"
if "!DOCKER_BUILD_ARGS_VAL!"=="" set "DOCKER_BUILD_ARGS_VAL=--progress="plain" --no-cache"

set "BUILDER_SH=docker_builder.sh"
set "BUILDER_PAR_SH=docker_builder_parallel.sh"
set "BUILDER_CMD=docker_builder.cmd"
set "BUILDER_PAR_CMD=docker_builder_parallel.cmd"

call :emit_sh_header "!BUILDER_SH!.crlf" "docker_builder.sh" "Auto-generated serial Docker image build script."
call :emit_sh_header "!BUILDER_PAR_SH!.crlf" "docker_builder_parallel.sh" "Auto-generated parallel Docker image build script."
call :emit_cmd_header "!BUILDER_CMD!" "docker_builder.cmd" "Auto-generated serial Docker image build script."
call :emit_cmd_header "!BUILDER_PAR_CMD!" "docker_builder_parallel.cmd" "Auto-generated parallel Docker image build script."

set "_DF_GLOB=docker\*Dockerfile"
if not exist docker set "_DF_GLOB=*Dockerfile"
for %%F in (!_DF_GLOB!) do (
    if exist "%%~F" (
        set "_df_win=%%~F"
        set "_df_sh=!_df_win:\=/!"
        set "_base=%%~nxF"
        for /f "tokens=1,2 delims=." %%A in ("!_base!") do (
            set "_tag=%%A"
            set "_name=%%B"
        )
        if "!_name!"=="Dockerfile" set "_name="
        if "!_tag!"=="Dockerfile" (
            set "_name="
            set "_tag="
        )
        >> "!BUILDER_SH!.crlf" echo docker build --file '!_df_sh!' !DOCKER_BUILD_ARGS_VAL! --tag '!PREFIX!!_name!':'!_tag!!SUFFIX!' .
        >> "!BUILDER_PAR_SH!.crlf" echo docker build --file '!_df_sh!' !DOCKER_BUILD_ARGS_VAL! --tag '!PREFIX!!_name!':'!_tag!!SUFFIX!' . ^&
        >> "!BUILDER_CMD!" echo docker build --file "!_df_win!" !DOCKER_BUILD_ARGS_VAL! --tag "!PREFIX!!_name!":"!_tag!!SUFFIX!" .
        >> "!BUILDER_PAR_CMD!" echo start "" /b docker build --file "!_df_win!" !DOCKER_BUILD_ARGS_VAL! --tag "!PREFIX!!_name!":"!_tag!!SUFFIX!" . ^<NUL
    )
)
>> "!BUILDER_PAR_SH!.crlf" echo wait
>> "!BUILDER_CMD!" echo endlocal
>> "!BUILDER_CMD!" echo exit /b 0
>> "!BUILDER_PAR_CMD!" echo endlocal
>> "!BUILDER_PAR_CMD!" echo exit /b 0

call :normalize_lf "!BUILDER_SH!.crlf" "!BUILDER_SH!"
call :normalize_lf "!BUILDER_PAR_SH!.crlf" "!BUILDER_PAR_SH!"

if not "!INPUT_DIRECTORY!"=="" popd
REM wincheck disable=CMD2003
if !VERBOSE! GEQ 1 echo Generated !BUILDER_CMD!, !BUILDER_PAR_CMD!, !BUILDER_SH!, and !BUILDER_PAR_SH!.
exit /b 0

REM ## emit_sh_header
REM Writes a compliant POSIX /bin/sh header (%1=out, %2=name, %3=description) prior to LF normalization.
:emit_sh_header
set "_ESH_OUT=%~1"
set "_ESH_NAME=%~2"
set "_ESH_DESC=%~3"
setlocal DisableDelayedExpansion
(
    echo #!/bin/sh
    echo # ## Overview
    echo # %_ESH_DESC%
    echo #
    echo # ## Usage
    echo # ./%_ESH_NAME%
    echo.
    echo set -feu
    echo if [ "${SCRIPT_NAME-}" ]; then
    echo   THIS_FILE="${SCRIPT_NAME}"
    echo elif [ "${BASH_SOURCE-}" ]; then
    echo   THIS_FILE="${BASH_SOURCE}"
    echo elif [ "${ZSH_VERSION-}" ]; then
    echo   # shellcheck disable=SC2296
    echo   THIS_FILE="${(%%):-%%x}"
    echo else
    echo   THIS_FILE="${0}"
    echo fi
    echo case "${STACK+x}" in
    echo   *':'"${THIS_FILE}"':'*^)
    echo     printf '[STOP]     processing "%%s"\n' "${THIS_FILE}" ^>^&2
    echo     if ^(return 0 2^>/dev/null^); then return; else exit 0; fi ;;
    echo   *^) printf '[CONTINUE] processing "%%s"\n' "${THIS_FILE}" ^>^&2 ;;
    echo esac
    echo export STACK="${STACK:-}${THIS_FILE}":
    echo SCRIPT_DIR=$^(cd -- "$(dirname -- "${THIS_FILE}")" ^&^& pwd^)
    echo : "${LIBSCRIPT_ROOT_DIR:=$(d="$SCRIPT_DIR"; while [ ! -f "$d/libscript.sh" ]; do n="${d%%/*}"; [ -z "$n" ] && n="/"; [ "$d" = "$n" ] && break; d="$n"; done; printf '%%s\n' "$d")}"
    echo.
) > "%_ESH_OUT%"
endlocal
exit /b 0

REM ## emit_cmd_header
REM Writes a compliant Windows Batch header with STACK guard and :find_root (%1=out, %2=name, %3=description).
:emit_cmd_header
set "_ECH_OUT=%~1"
set "_ECH_NAME=%~2"
set "_ECH_DESC=%~3"
set "_B=^!"
set "_SD=SCRIPT_DIR"
set "_DV=d"
set "_PV=parent:~0,-1"
setlocal DisableDelayedExpansion
>  "%_ECH_OUT%" echo @echo off
>> "%_ECH_OUT%" echo REM # %_ECH_NAME%
>> "%_ECH_OUT%" echo REM ## Overview
>> "%_ECH_OUT%" echo REM %_ECH_DESC%
>> "%_ECH_OUT%" echo REM ## Usage
>> "%_ECH_OUT%" echo REM %_ECH_NAME%
>> "%_ECH_OUT%" echo.
>> "%_ECH_OUT%" echo setlocal EnableDelayedExpansion
>> "%_ECH_OUT%" echo set "THIS_FILE=%%~f0"
>> "%_ECH_OUT%" echo if defined STACK ^(
>> "%_ECH_OUT%" echo     echo "%%STACK%%" ^| findstr /I /C:":%%THIS_FILE%%:" ^>nul 2^>^&1
>> "%_ECH_OUT%" echo     if not errorlevel 1 ^(
>> "%_ECH_OUT%" echo         echo [STOP] processing "%_B%THIS_FILE%_B%" ^>^&2
>> "%_ECH_OUT%" echo         exit /b 0
>> "%_ECH_OUT%" echo     ^)
>> "%_ECH_OUT%" echo ^)
>> "%_ECH_OUT%" echo set "STACK=%%STACK%%:%_B%THIS_FILE%_B%:"
>> "%_ECH_OUT%" echo set "SCRIPT_DIR=%%~dp0"
>> "%_ECH_OUT%" echo if "%%SCRIPT_DIR:~-1%%"=="\" set "SCRIPT_DIR=%%SCRIPT_DIR:~0,-1%%"
>> "%_ECH_OUT%" echo if not defined LIBSCRIPT_ROOT_DIR ^(
>> "%_ECH_OUT%" echo     set "d=%_B%%_SD%%_B%"
>> "%_ECH_OUT%" echo     call :find_root
>> "%_ECH_OUT%" echo ^)
>> "%_ECH_OUT%" echo goto :root_found
>> "%_ECH_OUT%" echo.
>> "%_ECH_OUT%" echo REM ## find_root
>> "%_ECH_OUT%" echo REM Ascends the directory tree looking for ROOT or libscript.cmd.
>> "%_ECH_OUT%" echo :find_root
>> "%_ECH_OUT%" echo if exist "%_B%%_DV%%_B%\libscript.cmd" ^(
>> "%_ECH_OUT%" echo     set "LIBSCRIPT_ROOT_DIR=%_B%%_DV%%_B%"
>> "%_ECH_OUT%" echo     exit /b 0
>> "%_ECH_OUT%" echo ^)
>> "%_ECH_OUT%" echo if exist "%_B%%_DV%%_B%\ROOT" ^(
>> "%_ECH_OUT%" echo     set "LIBSCRIPT_ROOT_DIR=%_B%%_DV%%_B%"
>> "%_ECH_OUT%" echo     exit /b 0
>> "%_ECH_OUT%" echo ^)
>> "%_ECH_OUT%" echo for %%%%P in ^("%_B%%_DV%%_B%"^) do set "parent=%%%%~dpP"
>> "%_ECH_OUT%" echo set "d=" ^& if defined parent set "d=%_B%%_PV%%_B%"
>> "%_ECH_OUT%" echo if "%_B%%_DV%%_B%"=="" ^(
>> "%_ECH_OUT%" echo     echo Error: Could not find LIBSCRIPT_ROOT_DIR 1^>^&2
>> "%_ECH_OUT%" echo     exit /b 1
>> "%_ECH_OUT%" echo ^)
>> "%_ECH_OUT%" echo goto :find_root
>> "%_ECH_OUT%" echo.
>> "%_ECH_OUT%" echo REM ## root_found
>> "%_ECH_OUT%" echo REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
>> "%_ECH_OUT%" echo :root_found
>> "%_ECH_OUT%" echo.
endlocal
exit /b 0

REM ## normalize_lf
REM Converts a temporary CRLF file (%1) into a strict LF-only POSIX shell script (%2).
:normalize_lf
set "_LF_SRC=%~1"
set "_LF_DST=%~2"
set "_LF_DONE=0"
where tr >nul 2>&1
if not errorlevel 1 (
    tr -d "\r" < "!_LF_SRC!" > "!_LF_DST!"
    set "_LF_DONE=1"
)
if "!_LF_DONE!"=="0" (
    where jq >nul 2>&1
    if not errorlevel 1 (
        set "_LF_JQF=!_LS_TMP!\ls_lf_!RANDOM!_!RANDOM!.jq"
        >"!_LF_JQF!" echo gsub^("\r"; ""^)
        jq -b -Rjs -f "!_LF_JQF!" "!_LF_SRC!" > "!_LF_DST!"
        if not errorlevel 1 set "_LF_DONE=1"
        del /f /q "!_LF_JQF!" >nul 2>&1
    )
)
if "!_LF_DONE!"=="0" (
    where gawk >nul 2>&1
    if not errorlevel 1 (
        set "_LF_AWK_F=!_LS_TMP!\ls_lf_!RANDOM!_!RANDOM!.awk"
        >"!_LF_AWK_F!" echo { sub^(/\r$/, "", $0^); printf "%%s\n", $0 }
        gawk -f "!_LF_AWK_F!" "!_LF_SRC!" > "!_LF_DST!"
        set "_LF_DONE=1"
        del /f /q "!_LF_AWK_F!" >nul 2>&1
    )
)
if "!_LF_DONE!"=="0" (
    powershell.exe -NoProfile -Command "$s = $env:_LF_SRC; $d = $env:_LF_DST; $crlf = [string][char]13 + [char]10; $lf = [string][char]10; [IO.File]::WriteAllText($d, ([IO.File]::ReadAllText($s).Replace($crlf, $lf)), (New-Object Text.UTF8Encoding $false))"
)
del /f /q "!_LF_SRC!" >nul 2>&1
exit /b 0

REM ## show_help_ok
REM Displays usage instructions and exits with status 0.
:show_help_ok
call :print_usage
exit /b 0

REM ## show_help_err
REM Displays usage instructions and exits with status 2 matching getopts -h.
:show_help_err
call :print_usage
exit /b 2

REM ## print_usage
REM Prints CLI flags for create_docker_builder.cmd.
:print_usage
echo Usage: %~nx0 [-p prefix] [-s suffix] [-i input_dir] [-v] [-h] >&2
exit /b 0
