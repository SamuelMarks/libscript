@echo off
REM # build.cmd
REM
REM ## Overview
REM Compiles online and offline Windows Installer (.msi) packages for Open edX using native Windows Batch and WiX candle.exe/light.exe without PowerShell.
REM
REM ## Usage
REM build.cmd [--out-dir <dir>] [--online-only | --offline-only]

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
if "!LIBSCRIPT_BUILD_DIR!"=="" set "LIBSCRIPT_BUILD_DIR="
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="

set "OUT_DIR=!LIBSCRIPT_BUILD_DIR!"
if "!OUT_DIR!"=="" set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\build\msi"
set "MODE=all"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :args_done

REM ## parse_args
REM Parses CLI flags for MSI compilation.
:parse_args
if "%~1"=="" exit /b 0
set "_BA=%~1"
set "_SHIFT=1"
if /I "!_BA!"=="--help" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /I "!_BA!"=="-h" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /I "!_BA!"=="/?" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /I "!_BA!"=="-?" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /I "!_BA!"=="--out-dir" (
    set "OUT_DIR=%~2"
    set "_SHIFT=2"
) else if /I "!_BA:~0,10!"=="--out-dir=" (
    set "OUT_DIR=!_BA:~10!"
) else if /I "!_BA!"=="--online-only" (
    set "MODE=online"
) else if /I "!_BA!"=="--offline-only" (
    set "MODE=offline"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions for the MSI build script.
:show_help
echo Usage: %~nx0 [--out-dir ^<dir^>] [--online-only ^| --offline-only]
echo Compiles OpenEdX-Setup.msi and OpenEdX-Setup-Offline.msi via WiX Toolset.
exit /b 0

REM ## args_done
REM Configures msi-rs / WiX PATH isolation and dispatches online/offline compilation.
:args_done
set "_LS_HOME=%LIBSCRIPT_HOME%"
if "!_LS_HOME!"=="" set "_LS_HOME=%USERPROFILE%\.libscript"
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" >nul 2>&1
)
if exist "!_LS_HOME!\msi-rs\default\bin" set "PATH=!_LS_HOME!\msi-rs\default\bin;!PATH!"
set "WIX_HOME=!_LS_HOME!\wix\3.14\bin"
if exist "!WIX_HOME!" set "PATH=!PATH!;!WIX_HOME!"

where candle.exe >nul 2>&1
if errorlevel 1 where wix.exe >nul 2>&1
if errorlevel 1 if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install msi-rs v0.0.1 >nul 2>&1
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" >nul 2>&1
)

if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
for %%D in ("!OUT_DIR!") do set "OUT_DIR=%%~fD"

if /I "!MODE!"=="all" (
    call :compile_wxs_pair "OpenEdX-Setup" || exit /b 1
    call :compile_wxs_pair "OpenEdX-Setup-Offline" || exit /b 1
) else if /I "!MODE!"=="online" (
    call :compile_wxs_pair "OpenEdX-Setup" || exit /b 1
) else if /I "!MODE!"=="offline" (
    call :compile_wxs_pair "OpenEdX-Setup-Offline" || exit /b 1
)

echo [OK] MSI compilation workflow completed in !OUT_DIR!
exit /b 0

REM ## compile_wxs_pair
REM Compiles a main and payload WiX source pair into an MSI installer package.
:compile_wxs_pair
set "BASE_NAME=%~1"
set "MAIN_WXS=!SCRIPT_DIR!\!BASE_NAME!.wxs"
set "PAYLOAD_WXS=!SCRIPT_DIR!\!BASE_NAME!_payload.wxs"
set "OUT_MSI=!OUT_DIR!\!BASE_NAME!.msi"
set "MAIN_WIXOBJ=!OUT_DIR!\!BASE_NAME!.wixobj"
set "PAYLOAD_WIXOBJ=!OUT_DIR!\!BASE_NAME!_payload.wixobj"

if not exist "!MAIN_WXS!" (
    echo [INFO] Source !MAIN_WXS! not present; delegating to build_msi.cmd...
    if /I "!BASE_NAME!"=="OpenEdX-Setup-Offline" (
        call "!SCRIPT_DIR!\build_msi.cmd" --offline --out "!OUT_DIR!\!BASE_NAME!"
        exit /b !ERRORLEVEL!
    ) else (
        call "!SCRIPT_DIR!\build_msi.cmd" --online --out "!OUT_DIR!\!BASE_NAME!"
        exit /b !ERRORLEVEL!
    )
)

where candle.exe >nul 2>&1
if errorlevel 1 (
    where wix.exe >nul 2>&1
    if not errorlevel 1 (
        pushd "!SCRIPT_DIR!"
        echo [INFO] Building !OUT_MSI! via msi-rs wix.exe...
        if exist "!PAYLOAD_WXS!" (
            wix.exe build -out "!OUT_MSI!" "!BASE_NAME!.wxs" "!BASE_NAME!_payload.wxs"
        ) else (
            wix.exe build -out "!OUT_MSI!" "!BASE_NAME!.wxs"
        )
        set "BUILD_RC=!ERRORLEVEL!"
        popd
        exit /b !BUILD_RC!
    )
    echo [ERROR] Neither msi-rs ^(candle.exe/wix.exe^) nor WiX found on PATH. Install via libscript.cmd install msi-rs. 1>&2
    exit /b 1
)

pushd "!SCRIPT_DIR!"
echo [INFO] Building !OUT_MSI!...
candle.exe -nologo -out "!MAIN_WIXOBJ!" "!BASE_NAME!.wxs"
if errorlevel 1 (
    popd
    exit /b 1
)
if exist "!PAYLOAD_WXS!" (
    candle.exe -nologo -out "!PAYLOAD_WIXOBJ!" "!BASE_NAME!_payload.wxs"
    if errorlevel 1 (
        popd
        exit /b 1
    )
    light.exe -nologo -sval -ext WixUIExtension -out "!OUT_MSI!" "!MAIN_WIXOBJ!" "!PAYLOAD_WIXOBJ!"
) else (
    light.exe -nologo -sval -ext WixUIExtension -out "!OUT_MSI!" "!MAIN_WIXOBJ!"
)
set "BUILD_RC=!ERRORLEVEL!"
popd
exit /b !BUILD_RC!
