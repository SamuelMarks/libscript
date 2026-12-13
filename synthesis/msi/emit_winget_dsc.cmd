@echo off
REM # emit_winget_dsc.cmd
REM
REM ## Overview
REM Synthesizes declarative WinGet Configuration DSC manifests (`<app>.configuration.dsc.yaml` and `<app>.winget`)
REM plus `distro_variant_manifest.json` on Windows for `--variant=distro` / `--variant=distro-backing` installers.
REM
REM ## Usage
REM call synthesis\msi\emit_winget_dsc.cmd --out <stem_or_file> [--app-name <name>] [--app-version <ver>] [--manifest <packaging.json>] [COMPONENT VERSION ...]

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "OUT_BASE="
set "MANIFEST_JSON="
set "DEPS_COUNT=0"
set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_emit

REM ## show_help
REM Displays usage instructions for emit_winget_dsc.cmd.
:show_help
echo Usage: emit_winget_dsc.cmd --out ^<stem_or_file^> [--app-name ^<name^>] [--app-version ^<ver^>] [--manifest ^<packaging.json^>] [COMPONENT VERSION ...]
exit /b 0

REM ## parse_args
REM Parses CLI options and component/version pairs.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /I "!_A!"=="--help" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /I "!_A!"=="-h" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /I "!_A!"=="--out" (
    set "OUT_BASE=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,6!"=="--out=" (
    set "OUT_BASE=!_A:~6!"
) else if /I "!_A!"=="--out-prefix" (
    set "OUT_BASE=%~2"
    set "_SHIFT=2"
) else if /I "!_A:~0,13!"=="--out-prefix=" (
    set "OUT_BASE=!_A:~13!"
) else if /I "!_A!"=="--app-name" (
    set "_SHIFT=2"
) else if /I "!_A!"=="--app-version" (
    set "_SHIFT=2"
) else if /I "!_A!"=="--manifest" (
    set "MANIFEST_JSON=%~2"
    set "_SHIFT=2"
) else if "!_A:~0,2!"=="--" (
    set "_SHIFT=1"
) else (
    set /a DEPS_COUNT+=1
    REM wincheck disable=CMD2013
    set "DEP_PKG_!DEPS_COUNT!=%~1"
    set "_NX=%~2"
    if "!_NX!"=="" (
        REM wincheck disable=CMD2013
        set "DEP_VER_!DEPS_COUNT!=latest"
    ) else if "!_NX:~0,2!"=="--" (
        REM wincheck disable=CMD2013
        set "DEP_VER_!DEPS_COUNT!=latest"
    ) else (
        REM wincheck disable=CMD2013
        set "DEP_VER_!DEPS_COUNT!=%~2"
        set "_SHIFT=2"
    )
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## run_emit
REM Resolves Windows WinGet IDs for distro components and writes DSC configuration files.
:run_emit
if "!OUT_BASE!"=="" exit /b 0
set "STEM=!OUT_BASE!"
if /I "!STEM:~-4!"==".msi" set "STEM=!STEM:~0,-4!"
if /I "!STEM:~-4!"==".exe" set "STEM=!STEM:~0,-4!"
if /I "!STEM:~-4!"==".wxs" set "STEM=!STEM:~0,-4!"

if "!DEPS_COUNT!"=="0" if not "!MANIFEST_JSON!"=="" if exist "!MANIFEST_JSON!" (
    where jq >nul 2>&1
    if not errorlevel 1 (
        for /f "usebackq tokens=1,2 delims=:" %%A in (`jq -r --arg sep ":" --arg lat "latest" ".chained_packages[]? | ((.component // .id) + $sep + (.version // $lat))" "!MANIFEST_JSON!" 2^>nul`) do (
            set /a DEPS_COUNT+=1
            REM wincheck disable=CMD2013
            set "DEP_PKG_!DEPS_COUNT!=%%A"
            REM wincheck disable=CMD2013
            set "DEP_VER_!DEPS_COUNT!=%%B"
        )
    )
)

set "_SV_OS=!LIBSCRIPT_TARGET_OS!"
set "_SV_DS=!LIBSCRIPT_TARGET_DISTRO!"
set "LIBSCRIPT_TARGET_OS=windows"
set "LIBSCRIPT_TARGET_DISTRO=windows"
set "HAS_DISTRO=0"
set "WINGET_IDS="

for /L %%I in (1,1,!DEPS_COUNT!) do (
    REM wincheck disable=CMD2012
    set "_C=!DEP_PKG_%%I!"
    REM wincheck disable=CMD2012
    set "_V=!DEP_VER_%%I!"
    call :check_win_dep "!_C!" "!_V!"
)

set "LIBSCRIPT_TARGET_OS=!_SV_OS!"
set "LIBSCRIPT_TARGET_DISTRO=!_SV_DS!"

if "!HAS_DISTRO!"=="0" exit /b 0

set "_TMP_DSC=!_LS_TMP!\ls_dsc_%RANDOM%.yaml"
(
    echo # yaml-language-server: $schema=https://aka.ms/configuration-dsc-schema/0.2
    echo properties:
    echo   configurationVersion: 0.2.0
    echo   resources:
    for %%W in (!WINGET_IDS!) do (
        set "_WID=%%W"
        set "_RID=!_WID:.=_!"
        echo     - resource: Microsoft.WinGet.DSC/WinGetPackage
        echo       id: install_!_RID!
        echo       directives:
        echo         description: Install official %%W package via WinGet
        echo         allowPrerelease: false
        echo       settings:
        echo         id: %%W
        echo         source: winget
    )
) > "!_TMP_DSC!"

copy /y "!_TMP_DSC!" "!_TMP_DSC!.2" >nul
call :write_if_changed "!_TMP_DSC!" "!STEM!.configuration.dsc.yaml"
call :write_if_changed "!_TMP_DSC!.2" "!STEM!.winget"
exit /b 0

REM ## check_win_dep
REM Checks whether component (%1, %2) resolves to distro and appends WinGet package IDs.
:check_win_dep
set "_CD_C=%~1"
set "_CD_V=%~2"
set "LIBSCRIPT_WINNING_VARIANT="
call "!VR_CMD!" :libscript_resolve_variant "!_CD_C!" "!_CD_V!" "package"
if /I not "!LIBSCRIPT_WINNING_VARIANT!"=="distro" exit /b 0
set "HAS_DISTRO=1"
set "RESOLVED_DISTRO_PKGS="
call "!VR_CMD!" :libscript_resolve_distro_pkg_spec "!_CD_C!" "!_CD_V!" "windows" "winget"
for %%W in (!RESOLVED_DISTRO_PKGS!) do (
    if defined WINGET_IDS (
        set "WINGET_IDS=!WINGET_IDS! %%W"
    ) else (
        set "WINGET_IDS=%%W"
    )
)
exit /b 0

REM ## write_if_changed
REM Moves source (%1) to destination (%2) only when bytes differ.
:write_if_changed
set "_W_S=%~1"
set "_W_D=%~2"
if exist "!_W_D!" (
    fc /b "!_W_S!" "!_W_D!" >nul 2>&1
    if not errorlevel 1 (
        del /f /q "!_W_S!" >nul 2>&1
        exit /b 0
    )
)
move /y "!_W_S!" "!_W_D!" >nul
exit /b 0
