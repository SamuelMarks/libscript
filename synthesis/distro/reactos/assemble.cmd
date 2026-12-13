@echo off
REM # assemble.cmd
REM
REM ## Overview
REM Master ReactOS modular distribution synthesizer on Windows.
REM Orchestrates base, filesystem, unattend, config, pkg, users, init, display, desktop, and audio stages.
REM
REM ## Usage
REM synthesis\distro\reactos\assemble.cmd [profile_json_path] [target_sysroot]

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
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="
if "!REACTOS_BUILD_FROM_SOURCE!"=="" set "REACTOS_BUILD_FROM_SOURCE="

if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)

set "PROFILE=%~1"
if "!PROFILE!"=="" set "PROFILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\reactos\minimal-headless-i686.json"
set "SYSROOT=%~2"
if "!SYSROOT!"=="" set "SYSROOT=%LIBSCRIPT_TARGET_SYSROOT%"
if "!SYSROOT!"=="" set "SYSROOT=!LIBSCRIPT_ROOT_DIR!\build\reactos-sysroot"

if not exist "!PROFILE!" (
    echo [ERROR] ReactOS profile not found: !PROFILE! >&2
    exit /b 1
)

for %%F in ("!PROFILE!") do set "PROFILE_NAME=%%~nF"
set "STAMP_DIR=!SYSROOT!\.libscript-stamps"
set "STAMP_FILE=!STAMP_DIR!\reactos-assemble-!PROFILE_NAME!.stamp"

if exist "!STAMP_FILE!" (
    echo [SKIP]     ReactOS profile ^(!PROFILE_NAME!^) already assembled at !SYSROOT!
    exit /b 0
)
if not exist "!STAMP_DIR!" mkdir "!STAMP_DIR!"

set "REACTOS_VER=0.4.16"
set "ARCH=i686"
set "VARIANT=bootcd"
set "FS_TYPE=fat32"
set "SERIAL_DBG=true"
set "HOSTNAME_VAL=REACTOS-NODE"
set "RAPPS_CSV="
set "MSI_CSV="
set "COMP_CSV="
set "INIT_PROV=nt-scm"
set "SVC_EN=dhcp,eventlog,rpcss,umpnpmgr"
set "DISP_PROTO=win32-gdi"
set "DISP_DRV=vbemp"
set "DISP_RES=1024x768x32"
set "DESK_SHELL=explorer-classic"
set "DESK_THEME=classic"
set "AUTOLOGIN="
set "AUDIO_SUB=none"

where jq >nul 2>&1
if not errorlevel 1 (
    for /f "usebackq delims=" %%V in (`jq -r ".profile_name // empty" "!PROFILE!"`) do if not "%%V"=="" set "PROFILE_NAME=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".reactos_version // empty" "!PROFILE!"`) do if not "%%V"=="" set "REACTOS_VER=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".target.arch // empty" "!PROFILE!"`) do if not "%%V"=="" set "ARCH=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".storage.filesystem // empty" "!PROFILE!"`) do if not "%%V"=="" set "FS_TYPE=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".network.hostname // .unattend.computer_name // empty" "!PROFILE!"`) do if not "%%V"=="" set "HOSTNAME_VAL=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg comma "," "(.rapps_packages // []) | join($comma)" "!PROFILE!"`) do set "RAPPS_CSV=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg comma "," "(.msi_packages // []) | join($comma)" "!PROFILE!"`) do set "MSI_CSV=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg comma "," "((.components // []) + (.packages // [])) | unique | join($comma)" "!PROFILE!"`) do set "COMP_CSV=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".desktop.shell // empty" "!PROFILE!"`) do if not "%%V"=="" set "DESK_SHELL=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".desktop.theme // empty" "!PROFILE!"`) do if not "%%V"=="" set "DESK_THEME=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".desktop.autologin_user // empty" "!PROFILE!"`) do if not "%%V"=="" set "AUTOLOGIN=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".audio.subsystem // empty" "!PROFILE!"`) do if not "%%V"=="" set "AUDIO_SUB=%%V"
) else (
    findstr /I /C:"x86_64" "!PROFILE!" >nul 2>&1
    if not errorlevel 1 set "ARCH=x86_64"
    findstr /I /C:"nightly" "!PROFILE!" >nul 2>&1
    if not errorlevel 1 set "REACTOS_VER=nightly"
)
set "STAMP_FILE=!STAMP_DIR!\reactos-assemble-!PROFILE_NAME!.stamp"
if exist "!STAMP_FILE!" (
    echo [SKIP]     ReactOS profile ^(!PROFILE_NAME!^) already assembled at !SYSROOT!
    exit /b 0
)

echo [ASSEMBLE] Synthesizing ReactOS !REACTOS_VER! ^(!ARCH!^) for profile !PROFILE_NAME!...
if "%REACTOS_BUILD_FROM_SOURCE%"=="1" (
    set "LIBSCRIPT_TARGET_SYSROOT=!SYSROOT!"
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_TARGET_ARCH=!ARCH!"
    REM wincheck disable=CMD2013
    set "REACTOS_VERSION=!REACTOS_VER!"
    set "STACK=" & call "!LIBSCRIPT_ROOT_DIR!\synthesis\distro\reactos-base\setup.cmd" --allow-stub --from-source install
    if errorlevel 1 exit /b 1
) else (
    set "STACK=" & call "!SCRIPT_DIR!\base.cmd" --allow-stub "!SYSROOT!" "!REACTOS_VER!" "!ARCH!" "!VARIANT!"
    if errorlevel 1 exit /b 1
)
set "STACK=" & call "!SCRIPT_DIR!\filesystem.cmd" "!SYSROOT!" "!FS_TYPE!" "!SERIAL_DBG!"
set "STACK=" & call "!SCRIPT_DIR!\unattend.cmd" "!SYSROOT!" "!HOSTNAME_VAL!" "" "00000409" "85" "!FS_TYPE!"
set "STACK=" & call "!SCRIPT_DIR!\config.cmd" "!SYSROOT!" "!HOSTNAME_VAL!" "true" "1.1.1.1,8.8.8.8"
set "STACK=" & call "!SCRIPT_DIR!\pkg.cmd" "!SYSROOT!" "!ARCH!" "!RAPPS_CSV!" "!MSI_CSV!" "!COMP_CSV!"
set "STACK=" & call "!SCRIPT_DIR!\users.cmd" "!SYSROOT!" "admin" "vagrant" "true" "!AUTOLOGIN!"
set "STACK=" & call "!SCRIPT_DIR!\init.cmd" "!SYSROOT!" "!INIT_PROV!" "!SVC_EN!"
set "STACK=" & call "!SCRIPT_DIR!\display.cmd" "!SYSROOT!" "!DISP_PROTO!" "!DISP_DRV!" "!DISP_RES!"
set "STACK=" & call "!SCRIPT_DIR!\desktop.cmd" "!SYSROOT!" "!DESK_SHELL!" "!DESK_THEME!"
set "STACK=" & call "!SCRIPT_DIR!\audio.cmd" "!SYSROOT!" "!AUDIO_SUB!"

set "_FB_OUT=!SYSROOT!\iso_root\libscript\firstboot.cmd"
setlocal DisableDelayedExpansion
set "_B=!"
echo echo done^> "%_B%_SD%_B%\libscript\.firstboot.done">> "%_FB_OUT%"
endlocal
echo echo [LIBSCRIPT-FIRSTBOOT-READY] ReactOS provisioning complete.>> "!SYSROOT!\iso_root\libscript\firstboot.cmd"
echo exit /b 0>> "!SYSROOT!\iso_root\libscript\firstboot.cmd"

echo assembled> "!STAMP_FILE!"
echo [OK]       ReactOS distribution assembly complete for !PROFILE_NAME!.
exit /b 0

REM ## show_help
REM Displays usage instructions for assemble.cmd.
:show_help
echo Usage: %~nx0 [profile_json_path] [target_sysroot]
exit /b 0
