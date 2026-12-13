@echo off
REM # test_msi_multi_license.cmd
REM ## Overview
REM Validates WiX Windows Installer (.msi) multi-license dialog sequence generation on Windows.
REM ## Usage
REM .\tests\test_msi_multi_license.cmd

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

if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
goto :main

REM ## show_help
REM Displays usage instructions and available options.
:show_help
echo Usage: %~nx0
echo Validates WiX Windows Installer (.msi) multi-license dialog sequence generation.
exit /b 0

REM ## main
REM Executes the WiX MSI multi-license manifest verification suite on Windows.
:main
set "TMP_BASE=!_LS_TMP!\test_msi_multi_license_%RANDOM%"
if not exist "!TMP_BASE!" mkdir "!TMP_BASE!"
set "OUT_PREFIX=!TMP_BASE!\wordpress-multi-lic-test"
set "WXS_FILE=!OUT_PREFIX!.wxs"

echo === Generating WordPress .wxs Manifest via synthesis\msi\build_msi.cmd ===
call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\build_msi.cmd" "workloads\apps\wordpress" --online --out "!OUT_PREFIX!" >nul 2>&1

if not exist "!WXS_FILE!" (
    echo [FAIL] WiX source file was not generated at !WXS_FILE! >&2
    rmdir /s /q "!TMP_BASE!" >nul 2>&1
    exit /b 1
)

call :assert_wxs "Dialog Id=.Dlg_License." "Top-level EULA Dialog exists" || (call :fail & exit /b !errorlevel!)
call :assert_wxs "Property=.LICENSE_ACCEPTED." "License acceptance property configured" || (call :fail & exit /b !errorlevel!)
call :assert_wxs "Text=.I Agree." "Button text is I Agree instead of Next>" || (call :fail & exit /b !errorlevel!)
call :assert_wxs "<Show Dialog=.Dlg_Welcome. After=.CostFinalize.>NOT Installed</Show>" "Welcome dialog shown after CostFinalize" || (call :fail & exit /b !errorlevel!)
call :assert_wxs "<Publish Event=.NewDialog. Value=.Dlg_License.>1</Publish>" "License dialog routed from Welcome Next button" || (call :fail & exit /b !errorlevel!)
call :assert_wxs "<Publish Event=.NewDialog. Value=.Dlg_SetupType.>1</Publish>" "SetupType dialog routed directly from License I Agree button" || (call :fail & exit /b !errorlevel!)
call :assert_wxs "CustomAction Id=.CA_AbortNoLicense." "Unattended install license validation custom action" || (call :fail & exit /b !errorlevel!)
call :assert_wxs "AGREE_ALL_LICENSES=.1." "Blanket opt-in property AGREE_ALL_LICENSES supported" || (call :fail & exit /b !errorlevel!)
call :assert_wxs "<Custom Action=.CA_AbortNoLicense. Before=.InstallInitialize.>" "License agreement check scheduled before InstallInitialize" || (call :fail & exit /b !errorlevel!)

rmdir /s /q "!TMP_BASE!" >nul 2>&1
echo === All WiX MSI multi-license tests passed successfully^^! ===
exit /b 0

REM ## assert_wxs
REM Asserts that the generated .wxs manifest contains the expected XML pattern.
:assert_wxs
set "_NEEDLE=%~1"
set "_DESC=%~2"
findstr /I /R /C:"!_NEEDLE!" "!WXS_FILE!" >nul 2>&1
if errorlevel 1 (
    echo [FAIL] Missing expected WiX element ^(!_DESC!^): !_NEEDLE! >&2
    exit /b 1
)
echo [PASS] !_DESC!
exit /b 0

REM ## fail
REM Cleans up temporary build directory and exits with failure status.
:fail
if exist "!TMP_BASE!" rmdir /s /q "!TMP_BASE!" >nul 2>&1
exit /b 1
