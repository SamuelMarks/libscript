@echo off
REM # inno.cmd
REM
REM ## Overview
REM Implements packaging logic for the 'innosetup' format on Windows.
REM
REM ## Usage
REM Called by the packaging system to produce Inno Setup installer scripts (.iss).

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
if "!pkg_type!"=="" set "pkg_type="
if "!pos_args!"=="" set "pos_args="
if "!OUT_FILE!"=="" set "OUT_FILE="
if "!APP_NAME!"=="" set "APP_NAME="
if "!APP_VERSION!"=="" set "APP_VERSION="
if "!APP_PUBLISHER!"=="" set "APP_PUBLISHER="
if "!APP_URL!"=="" set "APP_URL="
if "!inno_priv!"=="" set "inno_priv="
if "!UPGRADE_CODE!"=="" set "UPGRADE_CODE="
if "!ICON_PATH!"=="" set "ICON_PATH="
if "!LICENSE_PATH!"=="" set "LICENSE_PATH="
if "!LIBSCRIPT_VARIANT!"=="" set "LIBSCRIPT_VARIANT="
if "!LIBSCRIPT_CLI_VARIANT!"=="" set "LIBSCRIPT_CLI_VARIANT="
if "!LIBSCRIPT_DISTRO_COMPONENTS!"=="" set "LIBSCRIPT_DISTRO_COMPONENTS="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not defined pkg_type set "pkg_type=innosetup"
call "!SCRIPT_DIR!\_common_installer_args.cmd" %*

set "DEPS_LIST="
if defined pos_args (
    call :collect_pos_deps !pos_args!
) else if exist "libscript.json" (
    call :resolve_json_deps "libscript.json"
)

set "_INNO_OUT_DIR="
set "_INNO_OUT_BASE="
for %%F in ("!OUT_FILE!") do (
    set "_INNO_OUT_DIR=%%~dpF"
    set "_INNO_OUT_BASE=%%~nxF"
)
if defined _INNO_OUT_DIR if "!_INNO_OUT_DIR:~-1!"=="\" set "_INNO_OUT_DIR=!_INNO_OUT_DIR:~0,-1!"
if "!_INNO_OUT_DIR!"=="" set "_INNO_OUT_DIR=."
if defined _INNO_OUT_BASE if /I "!_INNO_OUT_BASE:~-4!"==".exe" set "_INNO_OUT_BASE=!_INNO_OUT_BASE:~0,-4!"
if not exist "!_INNO_OUT_DIR!" mkdir "!_INNO_OUT_DIR!" 2>nul

set "iss_file=!OUT_FILE!.iss"
set "_EQ=="
(
    echo [Setup]
    echo AppName!_EQ!!APP_NAME!
    echo AppVersion!_EQ!!APP_VERSION!
    echo AppPublisher!_EQ!!APP_PUBLISHER!
    if not "!APP_URL!"=="" echo AppPublisherURL!_EQ!!APP_URL!
    echo DefaultDirName!_EQ!{autopf}\!APP_NAME!
    echo PrivilegesRequired!_EQ!!inno_priv!
    echo OutputDir!_EQ!!_INNO_OUT_DIR!
    echo OutputBaseFilename!_EQ!!_INNO_OUT_BASE!
    if not "!UPGRADE_CODE!"=="PUT-GUID-HERE" echo AppId!_EQ!!UPGRADE_CODE!
    if not "!ICON_PATH!"=="" echo SetupIconFile!_EQ!!ICON_PATH!
    if not "!LICENSE_PATH!"=="" echo LicenseFile!_EQ!!LICENSE_PATH!
    echo.
    echo [Files]
    echo Source: "!LIBSCRIPT_ROOT_DIR!\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
    echo.
    echo [Run]
    echo Filename: "{app}\libscript.cmd"; Parameters: "install-service"; Flags: runhidden
) > "!iss_file!"

echo Generated %iss_file%
set "_INNO_EMIT_DSC=0"
set "_INNO_VAR="
if defined LIBSCRIPT_VARIANT set "_INNO_VAR=!LIBSCRIPT_VARIANT!"
if defined LIBSCRIPT_CLI_VARIANT set "_INNO_VAR=!LIBSCRIPT_CLI_VARIANT!"
if defined _INNO_VAR (
    if /I "!_INNO_VAR:~0,6!"=="distro" set "_INNO_EMIT_DSC=1"
)
if defined LIBSCRIPT_DISTRO_COMPONENTS set "_INNO_EMIT_DSC=1"
if "!_INNO_EMIT_DSC!"=="1" (
    if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" --app-name "!APP_NAME!" --app-version "!APP_VERSION!" --out-prefix "!OUT_FILE!" !DEPS_LIST! >nul
    )
)

where iscc >nul 2>&1
if not errorlevel 1 (
    echo Compiling %iss_file% with iscc...
    iscc "%iss_file%"
    exit /b !ERRORLEVEL!
)
exit /b 0

REM ## collect_pos_deps
REM Normalizes positional component and optional version tokens into DEPS_LIST.
:collect_pos_deps
if "%~1"=="" exit /b 0
if "%~2"=="" (
    if defined DEPS_LIST ( set "DEPS_LIST=!DEPS_LIST! %~1 latest" ) else ( set "DEPS_LIST=%~1 latest" )
    set "_CPD_SHIFT=1"
) else (
    if defined DEPS_LIST ( set "DEPS_LIST=!DEPS_LIST! %~1 %~2" ) else ( set "DEPS_LIST=%~1 %~2" )
    set "_CPD_SHIFT=2"
)
shift
if "!_CPD_SHIFT!"=="2" shift
goto :collect_pos_deps

REM ## resolve_json_deps
REM Resolves component/version pairs from libscript.json via resolve_stack.cmd.
:resolve_json_deps
set "_RJD_CFG=%~1"
set "_RJD_TMP=!_LS_TMP!\ls_inno_plan_!RANDOM!_!RANDOM!.json"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "!_RJD_CFG!" "!_RJD_TMP!" >nul 2>&1
if not exist "!_RJD_TMP!" exit /b 0
where jq >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
)
where jq >nul 2>&1
if not errorlevel 1 (
    for /f "usebackq tokens=1,2 delims=:" %%A in (`""jq" -r --arg d "latest" --arg s ":" ".selected[]? | (.name + $s + (.version // $d))" "!_RJD_TMP!""`) do (
        if defined DEPS_LIST ( set "DEPS_LIST=!DEPS_LIST! %%A %%B" ) else ( set "DEPS_LIST=%%A %%B" )
    )
)
del /f /q "!_RJD_TMP!" >nul 2>&1
exit /b 0
