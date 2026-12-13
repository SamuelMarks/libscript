@echo off
REM # setup_generic.cmd
REM ## Overview
REM Multi-Unikernel Pod & Constellation Composer on Windows decomposing validated `topology.json`
REM constellations or component lists into isolated single-process unikernel images.
REM ## Usage
REM setup_generic.cmd [install|assemble|clean|status] [--topology=<topology.json>] [--framework=<fw>] [--allow-stub-sdk]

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
if "!LIBSCRIPT_UNIKERNEL_FRAMEWORK!"=="" set "LIBSCRIPT_UNIKERNEL_FRAMEWORK="
if "!UNIKERNEL_POD_VMM!"=="" set "UNIKERNEL_POD_VMM="
if "!LIBSCRIPT_POD_DAEMONS!"=="" set "LIBSCRIPT_POD_DAEMONS="
if "!UNIKERNEL_POD_DAEMONS!"=="" set "UNIKERNEL_POD_DAEMONS="
if "!UNIKERNEL_POD_TOPOLOGY!"=="" set "UNIKERNEL_POD_TOPOLOGY="
if "!LIBSCRIPT_ALLOW_STUB!"=="" set "LIBSCRIPT_ALLOW_STUB="
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="
if "!UNIKERNEL_POD_OUT_DIR!"=="" set "UNIKERNEL_POD_OUT_DIR="

set "ACTION=assemble"
set "FRAMEWORK=unikraft"
if not "!LIBSCRIPT_UNIKERNEL_FRAMEWORK!"=="" set "FRAMEWORK=!LIBSCRIPT_UNIKERNEL_FRAMEWORK!"
set "VMM=qemu"
if not "!UNIKERNEL_POD_VMM!"=="" set "VMM=!UNIKERNEL_POD_VMM!"
set "DAEMONS_CSV=redis"
if not "!LIBSCRIPT_POD_DAEMONS!"=="" set "DAEMONS_CSV=!LIBSCRIPT_POD_DAEMONS!"
if not "!UNIKERNEL_POD_DAEMONS!"=="" set "DAEMONS_CSV=!UNIKERNEL_POD_DAEMONS!"
set "TOPOLOGY_FILE=!UNIKERNEL_POD_TOPOLOGY!"
set "CLOUD_BOOT=none"
set "ALLOW_STUB=0"
if "!LIBSCRIPT_ALLOW_STUB!"=="1" set "ALLOW_STUB=1"
set "TARGET_SYSROOT=!LIBSCRIPT_ROOT_DIR!\build\target-sysroot"
if not "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "TARGET_SYSROOT=!LIBSCRIPT_TARGET_SYSROOT!"
set "POD_DIR=!TARGET_SYSROOT!\unikernel-pod"
if not "!UNIKERNEL_POD_OUT_DIR!"=="" set "POD_DIR=!UNIKERNEL_POD_OUT_DIR!"
call :parse_pod_args %*
goto :pod_args_done

REM ## parse_pod_args
REM Parses CLI flags for unikernel_pod setup_generic.cmd.
:parse_pod_args
if "%~1"=="" exit /b 0
set "_pa=%~1"
if /i "!_pa!"=="clean" (
    set "ACTION=clean"
) else if /i "!_pa!"=="uninstall" (
    set "ACTION=clean"
) else if /i "!_pa!"=="status" (
    set "ACTION=status"
) else if /i "!_pa!"=="assemble" (
    set "ACTION=assemble"
) else if /i "!_pa!"=="install" (
    set "ACTION=assemble"
) else if /i "!_pa!"=="--allow-stub" (
    set "ALLOW_STUB=1"
) else if /i "!_pa!"=="--allow-stub-sdk" (
    set "ALLOW_STUB=1"
) else if defined _pa (
    if /i "!_pa:~0,11!"=="--topology=" set "TOPOLOGY_FILE=!_pa:~11!"
    if /i "!_pa:~0,12!"=="--framework=" set "FRAMEWORK=!_pa:~12!"
    if /i "!_pa:~0,6!"=="--vmm=" set "VMM=!_pa:~6!"
    if /i "!_pa:~0,10!"=="--out-dir=" set "POD_DIR=!_pa:~10!"
    if /i "!_pa:~0,13!"=="--cloud-boot=" set "CLOUD_BOOT=!_pa:~13!"
)
shift
goto :parse_pod_args

REM ## pod_args_done
REM Executes clean, status, or multi-unikernel constellation assembly.
:pod_args_done
if /i "!ACTION!"=="clean" (
    if exist "!POD_DIR!" rmdir /s /q "!POD_DIR!" >nul 2>&1
    exit /b 0
)
if /i "!ACTION!"=="status" (
    if exist "!POD_DIR!\pod-manifest.json" type "!POD_DIR!\pod-manifest.json"
    exit /b 0
)

if not exist "!POD_DIR!\appliances" mkdir "!POD_DIR!\appliances"
set "_STUB_OPT="
if "!ALLOW_STUB!"=="1" set "_STUB_OPT=--allow-stub-sdk"

if not "!TOPOLOGY_FILE!"=="" if exist "!TOPOLOGY_FILE!" (
    for /f "usebackq tokens=1,2 delims=|" %%A in (`jq -r --arg sep "|" --arg vmm "!VMM!" ".node_groups[] | [(.name), (.vmm // $vmm)] | join($sep)" "!TOPOLOGY_FILE!"`) do (
        set "_GN=%%A"
        set "_GV=%%B"
        if not exist "!POD_DIR!\appliances\!_GN!\rootfs" mkdir "!POD_DIR!\appliances\!_GN!\rootfs"
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\unikernel_img.cmd" "--framework=!FRAMEWORK!" "--vmm=!_GV!" "--cloud-boot=!CLOUD_BOOT!" !_STUB_OPT! "!POD_DIR!\appliances\!_GN!\rootfs" "!POD_DIR!\appliances\!_GN!\!_GN!.unikernel.elf" >nul
    )
    jq -n --slurpfile t "!TOPOLOGY_FILE!" --arg pv "2.0.0" "{pod_version:$pv,topology:$t[0].name,appliances:[$t[0].node_groups[] | {name:.name,profile:.image_profile,vmm:.vmm}]}" > "!POD_DIR!\pod-manifest.json"
    echo [OK] Synthesized constellation pod manifest at !POD_DIR!\pod-manifest.json
    exit /b 0
)

echo {"pod_version":"2.0.0","framework":"!FRAMEWORK!","vmm":"!VMM!","daemons":"!DAEMONS_CSV!","appliances":[]}> "!POD_DIR!\pod-manifest.json"
echo [OK] Synthesized multi-unikernel pod manifest at !POD_DIR!\pod-manifest.json
exit /b 0
