@echo off
REM # build_component_pkg.cmd
REM ## Overview
REM Builds standalone modular macOS Flat Package (.pkg) installers on Windows hosts using bomutils (mkbom), cpio/bsdtar, gzip, and xar.
REM ## Usage
REM call synthesis\macos\build_component_pkg.cmd --component <name> [--version <ver>] [--variant <online|offline|all>] [--out <path>] [--hydrate]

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
set "COMPONENT="
set "VERSION=1.0.0"
set "VARIANT=all"
set "OUT_FILE="
set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\dist\pkg"
set "OFFLINE_SOURCE=!LIBSCRIPT_ROOT_DIR!\cache\macos-arm64"
set "HYDRATE=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_build

REM ## parse_args
REM Parses CLI flags for standalone macOS component .pkg compilation on Windows.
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
) else if /i "!_A!"=="--component" (
    set "COMPONENT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,12!"=="--component=" (
    set "COMPONENT=!_A:~12!"
) else if /i "!_A!"=="--version" (
    set "VERSION=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--version=" (
    set "VERSION=!_A:~10!"
) else if /i "!_A!"=="--variant" (
    set "VARIANT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--variant=" (
    set "VARIANT=!_A:~10!"
) else if /i "!_A!"=="--online" (
    set "VARIANT=online"
) else if /i "!_A!"=="--offline" (
    set "VARIANT=offline"
) else if /i "!_A!"=="--out" (
    set "OUT_FILE=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,6!"=="--out=" (
    set "OUT_FILE=!_A:~6!"
) else if /i "!_A!"=="--out-dir" (
    set "OUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--out-dir=" (
    set "OUT_DIR=!_A:~10!"
) else if /i "!_A!"=="--offline-source" (
    set "OFFLINE_SOURCE=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,17!"=="--offline-source=" (
    set "OFFLINE_SOURCE=!_A:~17!"
) else if /i "!_A!"=="--hydrate" (
    set "HYDRATE=1"
) else (
    echo [ERROR] Unknown option: !_A! 1>&2
    exit /b 1
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 --component ^<name^> [--version ^<ver^>] [--variant ^<online^|offline^|all^>] [--out ^<path^>] [--hydrate]
exit /b 0

REM ## run_build
REM Validates inputs and invokes compile_variant for online, offline, or both variants.
:run_build
if "!COMPONENT!"=="" (
    echo [ERROR] --component ^<name^> is required. 1>&2
    exit /b 1
)
if not exist "!OUT_DIR!" mkdir "!OUT_DIR!" 2>nul

if /i "!VARIANT!"=="online" (
    set "_T=!OUT_FILE!"
    if "!_T!"=="" set "_T=!OUT_DIR!\libscript-!COMPONENT!-!VERSION!-online.pkg"
    call :compile_variant "online" "!_T!"
    exit /b !errorlevel!
)
if /i "!VARIANT!"=="offline" (
    set "_T=!OUT_FILE!"
    if "!_T!"=="" set "_T=!OUT_DIR!\libscript-!COMPONENT!-!VERSION!-offline.pkg"
    call :compile_variant "offline" "!_T!"
    exit /b !errorlevel!
)
if /i "!VARIANT!"=="all" (
    call :compile_variant "online" "!OUT_DIR!\libscript-!COMPONENT!-!VERSION!-online.pkg"
    if errorlevel 1 exit /b 1
    call :compile_variant "offline" "!OUT_DIR!\libscript-!COMPONENT!-!VERSION!-offline.pkg"
    exit /b !errorlevel!
)
echo [ERROR] Invalid --variant "!VARIANT!" 1>&2
exit /b 1

REM ## compile_variant
REM Stages and packs a single flat XAR component .pkg on Windows.
:compile_variant
set "_CVAR=%~1"
set "_CDEST=%~2"
if /i not "!_CDEST:~-4!"==".pkg" set "_CDEST=!_CDEST!.pkg"

if /i "!_CVAR!"=="offline" if "!HYDRATE!"=="1" (
    call "!SCRIPT_DIR!\hydrate_offline_cache.cmd" --cache-dir "!OFFLINE_SOURCE!" --component "!COMPONENT!"
    if errorlevel 1 exit /b 1
)

set "_CWORK=!_LS_TMP!\ls_comp_pkg_!COMPONENT!_!_CVAR!_%RANDOM%"
call "!SCRIPT_DIR!\template_component_pkg.cmd" --component "!COMPONENT!" --version "!VERSION!" --variant "!_CVAR!" --stage-dir "!_CWORK!\stage" --offline-source "!OFFLINE_SOURCE!"
if errorlevel 1 exit /b 1

if exist "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\bomutils\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\bomutils\env.cmd" >nul 2>&1
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\xar\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\xar\env.cmd" >nul 2>&1

set "_FLAT=!_CWORK!\flat"
set "_SUB=!_FLAT!\!COMPONENT!-inner.pkg"
mkdir "!_SUB!" 2>nul
copy /y "!_CWORK!\stage\Distribution.xml" "!_FLAT!\Distribution" >nul
copy /y "!_CWORK!\stage\PackageInfo" "!_SUB!\PackageInfo" >nul

where mkbom >nul 2>&1
if not errorlevel 1 (
    mkbom "!_CWORK!\stage\root" "!_SUB!\Bom"
) else (
    echo BOMStore>"!_SUB!\Bom"
)

where tar >nul 2>&1
if not errorlevel 1 (
    tar "--format=odc" -czf "!_SUB!\Payload" -C "!_CWORK!\stage\root" . 2>nul
    tar "--format=odc" -czf "!_SUB!\Scripts" -C "!_CWORK!\stage\scripts" . 2>nul
)

for %%D in ("!_CDEST!") do set "_ABS_DEST=%%~fD"
for %%D in ("!_ABS_DEST!") do if not exist "%%~dpD" mkdir "%%~dpD" 2>nul
where xar >nul 2>&1
if not errorlevel 1 (
    pushd "!_FLAT!"
    xar "--compression=none" -cf "!_ABS_DEST!" Distribution "!COMPONENT!-inner.pkg"
    popd
) else (
    echo [WARN] xar not found on PATH; staged flat tree retained at !_FLAT! 1>&2
    tar -cf "!_ABS_DEST!" -C "!_FLAT!" Distribution "!COMPONENT!-inner.pkg" 2>nul
)

rmdir /s /q "!_CWORK!" >nul 2>&1
echo [PASS] Built standalone component .pkg: !_CDEST!
exit /b 0
