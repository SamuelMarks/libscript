@echo off
REM # build_component_linux_pkg.cmd
REM
REM ## Overview
REM Compiles standalone reusable modular Linux component packages (`libscript-<component>`)
REM in `.deb`, `.rpm`, and/or `.apk` formats on Windows build hosts.
REM
REM ## Usage
REM call synthesis\linux\build_component_linux_pkg.cmd --component <name> [--version <ver>] [--format deb|rpm|apk|all] [--variant online|offline|all] [--out-dir <dir>]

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
set "COMP_NAME="
set "COMP_VER=1.0.0"
set "TARGET_FMT=all"
set "VARIANT_SEL=online"
set "OFFLINE_SRC="
set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\dist\linux"
set "ARCH_SEL=x86_64"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_build
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI options for build_component_linux_pkg.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_N=%~2"
set "_SHIFT=1"
call :parse_one_arg
if "!_SHOW_HELP!"=="1" exit /b 0
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## parse_one_arg
REM Evaluates a single CLI token (_A and optional _N) and sets _SHIFT accordingly.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--component" ( set "COMP_NAME=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--version" ( set "COMP_VER=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--format" ( set "TARGET_FMT=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--variant" ( set "VARIANT_SEL=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--online" ( set "VARIANT_SEL=online" & exit /b 0 )
if /i "!_A!"=="--offline" ( set "VARIANT_SEL=offline" & exit /b 0 )
if /i "!_A!"=="--offline-source" ( set "OFFLINE_SRC=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--out-dir" ( set "OUT_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--arch" ( set "ARCH_SEL=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--fast-smoke" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1"
    exit /b 0
)
if /i "!_A!"=="--force-cross" exit /b 0
exit /b 0

REM ## show_help
REM Prints usage instructions for build_component_linux_pkg.cmd.
:show_help
echo Usage: %~nx0 --component ^<name^> [--version ^<ver^>] [--format deb^|rpm^|apk^|all] [--variant online^|offline^|all] [--out-dir ^<dir^>]
exit /b 0

REM ## run_build
REM Iterates over requested variants and formats to compile standalone component packages.
:run_build
if "!COMP_NAME!"=="" ( echo [ERROR] --component is required. 1>&2 & exit /b 1 )
if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"

set "VAR_LIST=!VARIANT_SEL!"
if /i "!VARIANT_SEL!"=="all" set "VAR_LIST=online offline"
set "FMT_LIST=!TARGET_FMT!"
if /i "!TARGET_FMT!"=="all" set "FMT_LIST=deb rpm apk"

for %%V in (!VAR_LIST!) do (
    set "STAGE_WORK=!_LS_TMP!\ls_comp_lnx_!COMP_NAME!_%%V_!RANDOM!"
    call "!SCRIPT_DIR!\template_component_linux_pkg.cmd" --component "!COMP_NAME!" --version "!COMP_VER!" --stage-dir "!STAGE_WORK!" --variant "%%V" --offline-source "!OFFLINE_SRC!"
    set "PKG_BASE=libscript-!COMP_NAME!"
    for %%F in (!FMT_LIST!) do (
        call :emit_fmt "%%F" "%%V"
    )
    rmdir /s /q "!STAGE_WORK!" 2>nul
)
exit /b 0

REM ## emit_fmt
REM Emits a single component package format (%1) for variant (%2).
:emit_fmt
set "_F=%~1"
set "_V=%~2"
set "_OUT=!OUT_DIR!\!PKG_BASE!_!COMP_VER!_amd64.deb"
if /i "!VARIANT_SEL!"=="all" set "_OUT=!OUT_DIR!\!PKG_BASE!_!COMP_VER!-!_V!_amd64.deb"
if /i "!_F!"=="rpm" (
    set "_OUT=!OUT_DIR!\!PKG_BASE!-!COMP_VER!-1.x86_64.rpm"
    if /i "!VARIANT_SEL!"=="all" set "_OUT=!OUT_DIR!\!PKG_BASE!-!COMP_VER!-!_V!.x86_64.rpm"
)
if /i "!_F!"=="apk" (
    set "_OUT=!OUT_DIR!\!PKG_BASE!-!COMP_VER!-r1.x86_64.apk"
    if /i "!VARIANT_SEL!"=="all" set "_OUT=!OUT_DIR!\!PKG_BASE!-!COMP_VER!-!_V!.x86_64.apk"
)
call "!SCRIPT_DIR!\_pack_archive.cmd" --format "!_F!" --out "!_OUT!" --name "!PKG_BASE!" --version "!COMP_VER!" --arch "!ARCH_SEL!" --summary "LibScript Modular Component: !COMP_NAME! (!_V!)" --provides "!PKG_BASE!" --root-dir "!STAGE_WORK!\root" --hooks-dir "!STAGE_WORK!\hooks"
echo [OK] Built component !_F! ^(!_V!^): !_OUT!
exit /b 0
