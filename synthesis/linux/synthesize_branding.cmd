@echo off
REM # synthesize_branding.cmd
REM
REM ## Overview
REM Synthesizes Linux package branding, FreeDesktop `.desktop` application entries, SVG icons,
REM DEP-5 `copyright`, and SPDX license files on Windows build hosts.
REM
REM ## Usage
REM call synthesis\linux\synthesize_branding.cmd <PACKAGING_JSON> --output-dir <dir> [--app-id <id>] [--app-title <title>]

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
set "PKG_JSON="
set "OUT_DIR="
set "APP_ID_OVR="
set "APP_TITLE_OVR="
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_synth
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI options for synthesize_branding.cmd.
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
REM Evaluates a single CLI token (_A and optional _N) for synthesize_branding.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="/?" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--output-dir" ( set "OUT_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--out-dir" ( set "OUT_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A:~0,13!"=="--output-dir=" ( set "OUT_DIR=!_A:~13!" & exit /b 0 )
if /i "!_A:~0,10!"=="--out-dir=" ( set "OUT_DIR=!_A:~10!" & exit /b 0 )
if /i "!_A!"=="--app-id" ( set "APP_ID_OVR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--app-title" ( set "APP_TITLE_OVR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if "!PKG_JSON!"=="" set "PKG_JSON=!_A!"
exit /b 0

REM ## show_help
REM Prints usage instructions for synthesize_branding.cmd.
:show_help
echo Usage: %~nx0 ^<PACKAGING_JSON^> --output-dir ^<dir^> [--app-id ^<id^>] [--app-title ^<title^>]
exit /b 0

REM ## run_synth
REM Harvests licenses and writes FreeDesktop .desktop and SVG assets.
:run_synth
if "!PKG_JSON!"=="" ( echo [ERROR] PACKAGING_JSON is required. 1>&2 & exit /b 1 )
if exist "!PKG_JSON!\packaging.json" set "PKG_JSON=!PKG_JSON!\packaging.json"
if "!OUT_DIR!"=="" ( echo [ERROR] --output-dir is required. 1>&2 & exit /b 1 )
if not exist "!OUT_DIR!\licenses" mkdir "!OUT_DIR!\licenses"
if not exist "!OUT_DIR!\icons" mkdir "!OUT_DIR!\icons"
if not exist "!OUT_DIR!\applications" mkdir "!OUT_DIR!\applications"

set "APP_ID=!APP_ID_OVR!"
if "!APP_ID!"=="" set "APP_ID=libscript-app"
set "APP_TITLE=!APP_TITLE_OVR!"
if "!APP_TITLE!"=="" set "APP_TITLE=LibScript Application"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\harvest_licenses.cmd" "!PKG_JSON!" --out-dir "!OUT_DIR!\licenses" --format all >nul
if exist "!OUT_DIR!\licenses\debian_copyright" (
    copy /Y "!OUT_DIR!\licenses\debian_copyright" "!OUT_DIR!\copyright" >nul
) else (
    echo Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/> "!OUT_DIR!\copyright"
)
if exist "!OUT_DIR!\licenses\consolidated_license.txt" (
    copy /Y "!OUT_DIR!\licenses\consolidated_license.txt" "!OUT_DIR!\LICENSE.txt" >nul
) else (
    echo Software License Agreement for !APP_TITLE!> "!OUT_DIR!\LICENSE.txt"
)
if exist "!OUT_DIR!\licenses\spdx_expression.txt" (
    copy /Y "!OUT_DIR!\licenses\spdx_expression.txt" "!OUT_DIR!\spdx_expression.txt" >nul
) else (
    echo MIT> "!OUT_DIR!\spdx_expression.txt"
)

(
    echo ^<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256"^>
    echo   ^<rect x="12" y="12" width="232" height="232" rx="44" fill="#0B57D0"/^>
    echo ^</svg^>
) > "!OUT_DIR!\icons\!APP_ID!.svg"

(
    echo [Desktop Entry]
    echo Version=1.0
    echo Type=Application
    echo Name=!APP_TITLE!
    echo Exec=/usr/local/bin/!APP_ID!-cli status
    echo Icon=!APP_ID!
    echo Terminal=true
    echo Categories=System;Server;
) > "!OUT_DIR!\applications\!APP_ID!.desktop"

echo Welcome to !APP_TITLE! Linux Package Setup.> "!OUT_DIR!\welcome.txt"
echo !APP_TITLE! installation complete.> "!OUT_DIR!\conclusion.txt"

echo [OK] Synthesized Linux branding and DEP-5/SPDX assets at !OUT_DIR!
exit /b 0
