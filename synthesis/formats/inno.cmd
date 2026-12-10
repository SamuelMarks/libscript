@echo off
:: # inno.cmd
::
:: ## Overview
:: Implements packaging logic for the 'innosetup' format on Windows.
::
:: ## Usage
:: Called by the packaging system to produce Inno Setup installer scripts (.iss).

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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
if not defined pkg_type set "pkg_type=innosetup"
call "!SCRIPT_DIR!\_common_installer_args.cmd" %*

set "DEPS_LIST="
if defined pos_args (
    call :collect_pos_deps !pos_args!
) else if exist "libscript.json" (
    call :resolve_json_deps "libscript.json"
)

for %%F in ("%OUT_FILE%") do (
    set "_INNO_OUT_DIR=%%~dpF"
    set "_INNO_OUT_BASE=%%~nxF"
)
if "!_INNO_OUT_DIR:~-1!"=="\" set "_INNO_OUT_DIR=!_INNO_OUT_DIR:~0,-1!"
if "!_INNO_OUT_DIR!"=="" set "_INNO_OUT_DIR=."
if /I "!_INNO_OUT_BASE:~-4!"==".exe" set "_INNO_OUT_BASE=!_INNO_OUT_BASE:~0,-4!"
if not exist "!_INNO_OUT_DIR!" mkdir "!_INNO_OUT_DIR!" 2>nul

set "iss_file=%OUT_FILE%.iss"
> "%iss_file%" (
    echo [Setup]
    echo AppName=%APP_NAME%
    echo AppVersion=%APP_VERSION%
    echo AppPublisher=%APP_PUBLISHER%
    if not "%APP_URL%"=="" echo AppPublisherURL=%APP_URL%
    echo DefaultDirName={autopf}\%APP_NAME%
    echo PrivilegesRequired=%inno_priv%
    echo OutputDir=!_INNO_OUT_DIR!
    echo OutputBaseFilename=!_INNO_OUT_BASE!
    if not "%UPGRADE_CODE%"=="PUT-GUID-HERE" echo AppId=%UPGRADE_CODE%
    if not "%ICON_PATH%"=="" echo SetupIconFile=%ICON_PATH%
    if not "%LICENSE_PATH%"=="" echo LicenseFile=%LICENSE_PATH%
    echo.
    echo [Files]
    echo Source: "!LIBSCRIPT_ROOT_DIR!\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
    echo.
    echo [Run]
    echo Filename: "{app}\libscript.cmd"; Parameters: "install-service"; Flags: runhidden
)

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

:: ## collect_pos_deps
:: Normalizes positional component and optional version tokens into DEPS_LIST.
:collect_pos_deps
if "%~1"=="" exit /b 0
if "%~2"=="" (
    if defined DEPS_LIST ( set "DEPS_LIST=!DEPS_LIST! %~1 latest" ) else ( set "DEPS_LIST=%~1 latest" )
    shift
    goto :collect_pos_deps
)
if defined DEPS_LIST ( set "DEPS_LIST=!DEPS_LIST! %~1 %~2" ) else ( set "DEPS_LIST=%~1 %~2" )
shift
shift
goto :collect_pos_deps

:: ## resolve_json_deps
:: Resolves component/version pairs from libscript.json via resolve_stack.cmd.
:resolve_json_deps
set "_RJD_CFG=%~1"
set "_RJD_TMP=%TEMP%\ls_inno_plan_!RANDOM!_!RANDOM!.json"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "!_RJD_CFG!" "!_RJD_TMP!" >nul 2>&1
if not exist "!_RJD_TMP!" exit /b 0
where jq >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
)
where jq >nul 2>&1
if not errorlevel 1 (
    for /f "usebackq tokens=1,2 delims=:" %%A in (`jq -r ".selected[]? | \"\(.name):\(.version // \"latest\")\"" "!_RJD_TMP!" 2^>nul`) do (
        if defined DEPS_LIST ( set "DEPS_LIST=!DEPS_LIST! %%A %%B" ) else ( set "DEPS_LIST=%%A %%B" )
    )
)
del /f /q "!_RJD_TMP!" >nul 2>&1
exit /b 0
