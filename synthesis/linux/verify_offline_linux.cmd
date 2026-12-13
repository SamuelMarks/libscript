@echo off
REM # verify_offline_linux.cmd
REM
REM ## Overview
REM Validates an offline air-gapped `.deb`, `.rpm`, and/or `.apk` package suite on Windows
REM against the 5-point Enterprise Air-Gapped Deployment Checklist.
REM
REM ## Usage
REM call synthesis\linux\verify_offline_linux.cmd [--deb <file.deb>] [--rpm <file.rpm>] [--apk <file.apk>]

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
set "DEB_PATH="
set "RPM_PATH="
set "APK_PATH="
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_verify
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI flags for verify_offline_linux.cmd.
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
REM Evaluates a single CLI token (_A and optional _N) for verify_offline_linux.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--deb" ( set "DEB_PATH=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--rpm" ( set "RPM_PATH=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--apk" ( set "APK_PATH=!_N!" & set "_SHIFT=2" & exit /b 0 )
exit /b 0

REM ## show_help
REM Prints usage instructions for verify_offline_linux.cmd.
:show_help
echo Usage: %~nx0 [--deb ^<file.deb^>] [--rpm ^<file.rpm^>] [--apk ^<file.apk^>]
exit /b 0

REM ## run_verify
REM Validates non-empty artifacts via linux_pkg_validation.cmd.
:run_verify
if not "!DEB_PATH!"=="" call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "!DEB_PATH!" --mode offline
if errorlevel 1 exit /b 1
if not "!RPM_PATH!"=="" call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "!RPM_PATH!" --mode offline
if errorlevel 1 exit /b 1
if not "!APK_PATH!"=="" call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "!APK_PATH!" --mode offline
if errorlevel 1 exit /b 1
echo [PASS] All requested Linux offline air-gapped packages satisfied the Enterprise Checklist.
exit /b 0
