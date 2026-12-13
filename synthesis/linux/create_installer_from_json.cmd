@echo off
REM # create_installer_from_json.cmd
REM
REM ## Overview
REM Synthesizes `.deb`, `.rpm`, and/or `.apk` packages on Windows from an `installer.schema.json`
REM or `libscript.json` specification by converting it into a normalized `packaging.json` manifest.
REM
REM ## Usage
REM call synthesis\linux\create_installer_from_json.cmd [--config] <INSTALL_JSON> [--format deb|rpm|apk|all] [--out-dir <dir>] [OPTIONS]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "IN_JSON="
set "FWD_ARGS="
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :args_done
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses input JSON path and forwards all remaining CLI flags to build.cmd.
:parse_args
if "%~1"=="" (
    if "%1"=="" exit /b 0
)
set "_A=%~1"
set "_N=%~2"
set "_SHIFT=1"
call :parse_one_arg
if "!_SHOW_HELP!"=="1" exit /b 0
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## parse_one_arg
REM Evaluates a single CLI token (_A and optional _N) for create_installer_from_json.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="/?" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-?" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--config" ( set "IN_JSON=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--manifest" ( set "IN_JSON=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,9!"=="--config=" ( set "IN_JSON=!_A:~9!" & exit /b 0 )
if /i "!_A:~0,11!"=="--manifest=" ( set "IN_JSON=!_A:~11!" & exit /b 0 )
if "!IN_JSON!"=="" if not "!_A:~0,1!"=="-" (
    set "IN_JSON=!_A!"
    exit /b 0
)
if defined FWD_ARGS (
    set "FWD_ARGS=!FWD_ARGS! "!_A!""
) else (
    set "FWD_ARGS="!_A!""
)
exit /b 0

REM ## args_done
REM Validates input JSON, normalizes libscript.json into packaging.json when required, and invokes build.cmd.
:args_done
if "!IN_JSON!"=="" (
    echo [ERROR] JSON specification not found: ^<none^> 1>&2
    exit /b 1
)
if not exist "!IN_JSON!" (
    echo [ERROR] JSON specification not found: !IN_JSON! 1>&2
    exit /b 1
)

call :ensure_jq
if errorlevel 1 (
    echo [ERROR] jq is required for create_installer_from_json.cmd 1>&2
    exit /b 1
)

jq -e ".chained_packages or .upgrade_code" "!IN_JSON!" >nul 2>&1
if not errorlevel 1 (
    call "!SCRIPT_DIR!\build.cmd" "!IN_JSON!" !FWD_ARGS!
    exit /b !ERRORLEVEL!
)

set "TMP_SPEC_DIR=!_LS_TMP!\ls_lnx_from_json_!RANDOM!_!RANDOM!"
if not exist "!TMP_SPEC_DIR!" mkdir "!TMP_SPEC_DIR!"

set "NORM_JQ=!TMP_SPEC_DIR!\norm.jq"
(
    echo {
    echo   name: ^(.name // "libscript-stack"^),
    echo   title: ^(.title // .description // .name // "LibScript Stack"^),
    echo   version: ^(.version // "1.0.0"^),
    echo   publisher: ^(.publisher // "LibScript Packager"^),
    echo   topology: "suite_orchestrator",
    echo   chained_packages: [
    echo     ^(.dependencies.required.databases[]? ^| {id: .name, component: .name, version: ^(.version // "1.0.0"^)}^),
    echo     ^(.dependencies.required.toolchains[]? ^| {id: .name, component: .name, version: ^(.version // "1.0.0"^)}^),
    echo     ^(.dependencies.required.servers[]? ^| select^(.name == null ^| not^) ^| {id: .name, component: .name, version: "1.0.0"}^),
    echo     ^(^(.deps // {}^) ^| to_entries[] ^| {id: .key, component: .key, version: ^(if ^(.value ^| type^) == "string" then .value else ^(.value.version // "1.0.0"^) end^)}^)
    echo   ]
    echo }
) > "!NORM_JQ!"

jq -f "!NORM_JQ!" "!IN_JSON!" > "!TMP_SPEC_DIR!\packaging.json"
if errorlevel 1 (
    rd /s /q "!TMP_SPEC_DIR!" >nul 2>&1
    exit /b 1
)

call "!SCRIPT_DIR!\build.cmd" "!TMP_SPEC_DIR!\packaging.json" !FWD_ARGS!
set "_BUILD_RC=!ERRORLEVEL!"
rd /s /q "!TMP_SPEC_DIR!" >nul 2>&1
exit /b !_BUILD_RC!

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

REM ## show_help
REM Prints usage instructions for create_installer_from_json.cmd.
:show_help
echo Usage: %~nx0 [--config] ^<INSTALL_OR_LIBSCRIPT_JSON^> [--format deb^|rpm^|apk^|all] [--out-dir ^<dir^>] [OPTIONS]
exit /b 0
