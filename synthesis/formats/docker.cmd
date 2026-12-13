@echo off
REM # docker.cmd
REM ## Overview
REM Dual-modality container export driver on Windows for `libscript.cmd package-as docker`.
REM Routes between (a) single monolithic / mega-Dockerfile synthesis (--monolithic) and
REM (b) coordinated multi-Dockerfile + docker-compose.yml synthesis (--compose).
REM ## Usage
REM call synthesis\formats\docker.cmd [--monolithic | --compose] [--online | --offline] [OPTIONS] [args...]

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
REM Inspects CLI topology flags via shift loop and delegates to build_dockerfile.cmd or build_compose.cmd.
:root_found
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-?" (call :show_help & exit /b !errorlevel!)

set "_DD_TOPO="
set "_DD_POS_COUNT=0"
set "_DD_FIRST_POS="
call :scan_docker_args %*

if "!_DD_TOPO!"=="" if "!_DD_POS_COUNT!"=="1" if not "!_DD_FIRST_POS!"=="" (
    set "_DD_CAND=!_DD_FIRST_POS!"
    if exist "!_DD_CAND!\packaging.json" (
        set "_DD_CAND=!_DD_CAND!\packaging.json"
    ) else if exist "!LIBSCRIPT_ROOT_DIR!\!_DD_CAND!\packaging.json" (
        set "_DD_CAND=!LIBSCRIPT_ROOT_DIR!\!_DD_CAND!\packaging.json"
    )
    if exist "!_DD_CAND!" (
        where jq >nul 2>&1
        if errorlevel 1 (
            if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
        )
        where jq >nul 2>&1
        if not errorlevel 1 (
            for /f "usebackq delims=" %%T in (`jq -r ".docker.default_topology // empty" "!_DD_CAND!" 2^>nul`) do set "_DD_TOPO=%%T"
        )
    )
)

set "STACK="
if /i "!_DD_TOPO!"=="compose" (
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\build_compose.cmd" %*
    exit /b !ERRORLEVEL!
)
call "!LIBSCRIPT_ROOT_DIR!\synthesis\docker\build_dockerfile.cmd" %*
exit /b !ERRORLEVEL!

REM ## scan_docker_args
REM Walks arguments with shift to detect --topology / --compose / --monolithic and positional targets.
:scan_docker_args
if "%~1"=="" if "%1"=="" exit /b 0
call :scan_one_docker_arg "%~1" "%~2"
shift
if "!_SHIFT!"=="2" shift
goto :scan_docker_args

REM ## scan_one_docker_arg
REM Classifies a single CLI token for docker.cmd topology routing.
:scan_one_docker_arg
set "_T=%~1"
set "_T2=%~2"
set "_SHIFT=1"
if /i "!_T!"=="--topology" ( set "_DD_TOPO=!_T2!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_T:~0,11!"=="--topology=" ( set "_DD_TOPO=!_T:~11!" & exit /b 0 )
if /i "!_T!"=="--compose" ( set "_DD_TOPO=compose" & exit /b 0 )
if /i "!_T!"=="--multi-dockerfile" ( set "_DD_TOPO=compose" & exit /b 0 )
if /i "!_T!"=="--multi-package" ( set "_DD_TOPO=compose" & exit /b 0 )
if /i "!_T!"=="--monolithic" ( set "_DD_TOPO=monolithic" & exit /b 0 )
if /i "!_T!"=="--mega-dockerfile" ( set "_DD_TOPO=monolithic" & exit /b 0 )
if /i "!_T!"=="--single-dockerfile" ( set "_DD_TOPO=monolithic" & exit /b 0 )
if /i "!_T!"=="--base" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--base-image" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--arch" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--image-strategy" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--official-components" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--custom-components" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--distro-components" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--libscript-components" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--variant" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--docker-runtime-reuse" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--version-policy" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--target-distro" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--pkg-mgr" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--app-name" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--app-version" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--out" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--output" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--out-file" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--out-dir" ( set "_SHIFT=2" & exit /b 0 )
if /i "!_T!"=="--profile" (
    set /a _DD_POS_COUNT+=1
    if "!_DD_FIRST_POS!"=="" set "_DD_FIRST_POS=!_T2!"
    set "_SHIFT=2"
    exit /b 0
)
if /i "!_T:~0,10!"=="--profile=" (
    set /a _DD_POS_COUNT+=1
    if "!_DD_FIRST_POS!"=="" set "_DD_FIRST_POS=!_T:~10!"
    exit /b 0
)
if "!_T:~0,1!"=="-" exit /b 0
set /a _DD_POS_COUNT+=1
if "!_DD_FIRST_POS!"=="" set "_DD_FIRST_POS=!_T!"
exit /b 0

REM ## show_help
REM Displays command-line usage instructions for docker.cmd.
:show_help
echo Usage: docker.cmd [--monolithic ^| --compose] [--online ^| --offline] [--add-checksum] [--out FILE] [--out-dir DIR] [args...]
exit /b 0
