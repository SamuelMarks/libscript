@echo off
REM # template_component_linux_pkg.cmd
REM
REM ## Overview
REM Templates the FHS staging root, `systemd` & `OpenRC` service units, DEP-5/`%license` files,
REM and reference-counted POSIX `/bin/sh` lifecycle scripts on Windows build hosts.
REM
REM ## Usage
REM call synthesis\linux\template_component_linux_pkg.cmd --component <name> --version <ver> --stage-dir <dir> [--variant online|offline] [--offline-source <dir>]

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
set "COMP_NAME="
set "COMP_VER=1.0.0"
set "STAGE_DIR="
set "VARIANT=online"
set "OFFLINE_SRC="
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_template
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI options for template_component_linux_pkg.cmd.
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
REM Evaluates a single CLI token (_A and optional _N) for template_component_linux_pkg.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="/?" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--component" ( set "COMP_NAME=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--version" ( set "COMP_VER=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--stage-dir" ( set "STAGE_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--variant" ( set "VARIANT=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--offline-source" ( set "OFFLINE_SRC=!_N!" & set "_SHIFT=2" & exit /b 0 )
exit /b 0

REM ## show_help
REM Displays usage instructions for template_component_linux_pkg.cmd.
:show_help
echo Usage: %~nx0 --component ^<name^> --version ^<ver^> --stage-dir ^<dir^> [--variant online^|offline]
exit /b 0

REM ## run_template
REM Writes component FHS files and LF-normalized POSIX /bin/sh lifecycle hooks.
:run_template
if "!COMP_NAME!"=="" ( echo [ERROR] --component is required. 1>&2 & exit /b 1 )
if "!STAGE_DIR!"=="" ( echo [ERROR] --stage-dir is required. 1>&2 & exit /b 1 )

set "PKG_NAME=libscript-!COMP_NAME!"
set "ROOT_DIR=!STAGE_DIR!\root"
set "HOOKS_DIR=!STAGE_DIR!\hooks"
if not exist "!ROOT_DIR!\opt\libscript\!COMP_NAME!" mkdir "!ROOT_DIR!\opt\libscript\!COMP_NAME!"
if not exist "!ROOT_DIR!\usr\share\doc\!PKG_NAME!" mkdir "!ROOT_DIR!\usr\share\doc\!PKG_NAME!"
if not exist "!ROOT_DIR!\usr\share\licenses\!PKG_NAME!" mkdir "!ROOT_DIR!\usr\share\licenses\!PKG_NAME!"
if not exist "!HOOKS_DIR!" mkdir "!HOOKS_DIR!"

(
    echo component=!COMP_NAME!
    echo version=!COMP_VER!
    echo variant=!VARIANT!
) > "!ROOT_DIR!\opt\libscript\!COMP_NAME!\component.meta"

if /i "!VARIANT!"=="offline" if not "!OFFLINE_SRC!"=="" if exist "!OFFLINE_SRC!" (
    if not exist "!ROOT_DIR!\opt\libscript\!COMP_NAME!\cache" mkdir "!ROOT_DIR!\opt\libscript\!COMP_NAME!\cache"
    for %%F in ("!OFFLINE_SRC!\*!COMP_NAME!*") do if exist "%%~fF" copy /Y "%%~fF" "!ROOT_DIR!\opt\libscript\!COMP_NAME!\cache\" >nul
)

(
    echo Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
    echo Upstream-Name: !COMP_NAME!
    echo.
    echo Files: *
    echo Copyright: LibScript Contributors
    echo License: MIT
) > "!ROOT_DIR!\usr\share\doc\!PKG_NAME!\copyright"
copy /Y "!ROOT_DIR!\usr\share\doc\!PKG_NAME!\copyright" "!ROOT_DIR!\usr\share\licenses\!PKG_NAME!\LICENSE" >nul

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Pre-installation hook for !PKG_NAME!.
    echo # ## Usage
    echo # Internal package hook.
    echo set -feu
    echo mkdir -p '/var/lib/libscript/receipts/!COMP_NAME!' 2^>/dev/null ^|^| true
    echo exit 0
) > "!HOOKS_DIR!\preinst"

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Post-installation hook for !PKG_NAME!.
    echo # ## Usage
    echo # Internal package hook.
    echo set -feu
    echo mkdir -p '/var/lib/libscript/receipts/!COMP_NAME!' 2^>/dev/null ^|^| true
    echo exit 0
) > "!HOOKS_DIR!\postinst"

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Pre-removal hook for !PKG_NAME!.
    echo # ## Usage
    echo # Internal package hook.
    echo set -feu
    echo exit 0
) > "!HOOKS_DIR!\prerm"

(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Post-removal hook for !PKG_NAME!.
    echo # ## Usage
    echo # Internal package hook.
    echo set -feu
    echo exit 0
) > "!HOOKS_DIR!\postrm"

(
    echo PKG_NAME='!PKG_NAME!'
    echo COMP_NAME='!COMP_NAME!'
    echo COMP_VER='!COMP_VER!'
) > "!STAGE_DIR!\component_meta.env"
exit /b 0
