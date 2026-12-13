@echo off
REM # nsis.cmd
REM
REM ## Overview
REM Implements packaging logic for the 'nsis' format on Windows.
REM
REM ## Usage
REM Called by the packaging system to produce NSIS installer scripts.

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
if "!nsis_admin!"=="" set "nsis_admin="
if "!WELCOME_TEXT!"=="" set "WELCOME_TEXT="
if "!ICON_PATH!"=="" set "ICON_PATH="
if "!LIBSCRIPT_VARIANT!"=="" set "LIBSCRIPT_VARIANT="
if "!LIBSCRIPT_CLI_VARIANT!"=="" set "LIBSCRIPT_CLI_VARIANT="
if "!LIBSCRIPT_DISTRO_COMPONENTS!"=="" set "LIBSCRIPT_DISTRO_COMPONENTS="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not defined pkg_type set "pkg_type=nsis"
call "!SCRIPT_DIR!\_common_installer_args.cmd" %*

set "DEPS_LIST="
if defined pos_args (
    call :collect_pos_deps !pos_args!
) else if exist "libscript.json" (
    call :resolve_json_deps "libscript.json"
)

set "nsi_file=%OUT_FILE%.nsi"
set "_NSI_DIR="
for %%F in ("%nsi_file%") do set "_NSI_DIR=%%~dpF"
if defined _NSI_DIR if "!_NSI_DIR:~-1!"=="\" set "_NSI_DIR=!_NSI_DIR:~0,-1!"
if not "!_NSI_DIR!"=="" if not exist "!_NSI_DIR!" mkdir "!_NSI_DIR!" 2>nul

set "_NSIS_ROOT=!LIBSCRIPT_ROOT_DIR!"
setlocal DisableDelayedExpansion
> "%nsi_file%" (
    echo !define APP_NAME "%APP_NAME%"
    echo !define APP_VERSION "%APP_VERSION%"
    echo !define APP_PUBLISHER "%APP_PUBLISHER%"
    echo Name "%APP_NAME% %APP_VERSION%"
    echo OutFile "%OUT_FILE%.exe"
    echo InstallDir "$PROGRAMFILES\%APP_NAME%"
    echo RequestExecutionLevel %nsis_admin%
    echo VIProductVersion "%APP_VERSION%"
    echo VIAddVersionKey "ProductName" "%APP_NAME%"
    echo VIAddVersionKey "CompanyName" "%APP_PUBLISHER%"
    echo VIAddVersionKey "FileDescription" "%WELCOME_TEXT%"
    echo VIAddVersionKey "FileVersion" "%APP_VERSION%"
    if not "%ICON_PATH%"=="" echo Icon "%ICON_PATH%"
    echo Section "MainSection" SEC01
    echo   SetOutPath "$INSTDIR"
    echo   File /r "%_NSIS_ROOT%\*.*"
    echo SectionEnd
)
endlocal
setlocal EnableDelayedExpansion

echo Generated %nsi_file%
set "_NSIS_EMIT_DSC=0"
set "_NSIS_VAR="
if defined LIBSCRIPT_VARIANT set "_NSIS_VAR=!LIBSCRIPT_VARIANT!"
if defined LIBSCRIPT_CLI_VARIANT set "_NSIS_VAR=!LIBSCRIPT_CLI_VARIANT!"
if defined _NSIS_VAR (
    if /I "!_NSIS_VAR:~0,6!"=="distro" set "_NSIS_EMIT_DSC=1"
)
if defined LIBSCRIPT_DISTRO_COMPONENTS set "_NSIS_EMIT_DSC=1"
if "!_NSIS_EMIT_DSC!"=="1" (
    if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" --app-name "!APP_NAME!" --app-version "!APP_VERSION!" --out-prefix "!OUT_FILE!" !DEPS_LIST! >nul
    )
)

where makensis >nul 2>&1
if not errorlevel 1 (
    echo Compiling %nsi_file% with makensis...
    makensis "%nsi_file%"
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
set "_RJD_TMP=!_LS_TMP!\ls_nsis_plan_!RANDOM!_!RANDOM!.json"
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
