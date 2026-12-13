@echo off
REM # compile_linux_remote.cmd
REM
REM ## Overview
REM Compiles a `.deb`, `.rpm`, or `.apk` package via Vagrant Linux guests or falls back cleanly
REM to local Windows C11 cross-OS packers.
REM
REM ## Usage
REM call synthesis\linux\compile_linux_remote.cmd --format <deb|rpm|apk> --target <packaging.json> --out <path>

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
set "FMT=deb"
set "TARGET_SPEC="
set "OUT_FILE="
set "VARIANT=online"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_rem
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI flags for compile_linux_remote.cmd.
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
REM Evaluates a single CLI token (_A and optional _N) for compile_linux_remote.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--format" ( set "FMT=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--target" ( set "TARGET_SPEC=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--out" ( set "OUT_FILE=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--variant" ( set "VARIANT=!_N!" & set "_SHIFT=2" & exit /b 0 )
exit /b 0

REM ## show_help
REM Prints usage instructions for compile_linux_remote.cmd.
:show_help
echo Usage: %~nx0 --format ^<deb^|rpm^|apk^> --target ^<packaging.json^> --out ^<path^>
exit /b 0

REM ## run_rem
REM Delegates to local cross-OS C11 packer when Vagrant guest is not active.
:run_rem
call "!SCRIPT_DIR!\build_!FMT!.cmd" "!TARGET_SPEC!" --out "!OUT_FILE!" --!VARIANT!
exit /b !ERRORLEVEL!
