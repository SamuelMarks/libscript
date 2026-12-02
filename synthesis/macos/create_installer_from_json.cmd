@echo off
:: # create_installer_from_json.cmd
:: ## Overview
:: Generates deterministic execution plans, synthesized packaging.json metadata, and macOS .pkg/.dmg build scripts on Windows from a declarative libscript.json manifest.
:: ## Usage
:: call synthesis\macos\create_installer_from_json.cmd -f <manifest.json> [-o <output_dir>] [-a <0|1>] [--build-pkg]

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
set "BUILD_PKG=0"
goto :parse_args

:: ## parse_args
:: Parses CLI flags for JSON-to-macOS installer generation on Windows.
:parse_args
if "%~1"=="" goto :generate_all
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="-a" ( set "ALL_DEPS=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="-f" ( set "FILENAME=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--file" ( set "FILENAME=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="-o" ( set "OUTPUT_FOLDER=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--out-dir" ( set "OUTPUT_FOLDER=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--build-pkg" ( set "BUILD_PKG=1" & shift & goto :parse_args )
shift
goto :parse_args

:: ## show_help
:: Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 -f ^<manifest.json^> [-o ^<output_dir^>] [-a ^<0^|1^>] [--build-pkg]
exit /b 0

:: ## generate_all
:: Invokes engine\solver\resolve_stack.cmd and writes packaging.json + build_macos_<app>.cmd.
:generate_all
if "!FILENAME!"=="" ( echo [ERROR] JSON file must be specified with -f 1>&2 & exit /b 2 )
if not exist "!FILENAME!" ( echo [ERROR] JSON file not found: !FILENAME! 1>&2 & exit /b 2 )
if not exist "!OUTPUT_FOLDER!" mkdir "!OUTPUT_FOLDER!" 2>nul

call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "!FILENAME!" "!OUTPUT_FOLDER!\execution-plan.json"
if errorlevel 1 exit /b 2

call :resolve_jq
if "!JQ_BIN!"=="" ( echo [ERROR] jq is required 1>&2 & exit /b 1 )

set "_JQ_NAME=!OUTPUT_FOLDER!\gen_name.jq"
>"!_JQ_NAME!" echo .name // .profile_name // "stack"
for /f "usebackq delims=" %%N in (`"!JQ_BIN!" -r -f "!_JQ_NAME!" "!FILENAME!"`) do set "APP_NAME=%%N"
del /f /q "!_JQ_NAME!" 2>nul
for /f "usebackq tokens=*" %%G in (`call "!LIBSCRIPT_ROOT_DIR!\engine\common\uuid_gen.cmd" "6ba7b810-9dad-11d1-80b4-00c04fd430c8" "macos|!APP_NAME!"`) do set "UPG_GUID=%%G"

set "_JQ_PKG=!OUTPUT_FOLDER!\gen_pkg.jq"
>"!_JQ_PKG!" echo {name: $name, title: $name, version: "1.0.0", publisher: "LibScript", upgrade_code: $upg, bundle_identifier: ^("org.libscript.pkg." + $name^), topology: "standalone"}
"!JQ_BIN!" -n --arg name "!APP_NAME!" --arg upg "!UPG_GUID!" -f "!_JQ_PKG!" > "!OUTPUT_FOLDER!\packaging.json"
del /f /q "!_JQ_PKG!" 2>nul

(
    echo @echo off
    echo call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" "%%~dp0packaging.json" --out-dir "%%~dp0" %%*
) > "!OUTPUT_FOLDER!\build_macos_!APP_NAME!.cmd"

if "!BUILD_PKG!"=="1" (
    call "!SCRIPT_DIR!\build_pkg.cmd" "!OUTPUT_FOLDER!\packaging.json" --out "!OUTPUT_FOLDER!\!APP_NAME!-1.0.0.pkg"
)
echo [OK] Generated macOS packaging spec, execution plan, and build runner in !OUTPUT_FOLDER!
exit /b 0

:: ## resolve_jq
:: Locates or bootstraps jq.exe via LibScript component isolation.
:resolve_jq
set "JQ_BIN="
for /f "delims=" %%P in ('where jq.exe 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if "!JQ_BIN!"=="" for /f "delims=" %%P in ('where jq 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if not "!JQ_BIN!"=="" exit /b 0
set "_LS_H=%LIBSCRIPT_HOME%"
if "!_LS_H!"=="" set "_LS_H=%USERPROFILE%\.libscript"
if exist "!_LS_H!\jq\default\bin\jq.exe" set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
exit /b 0
