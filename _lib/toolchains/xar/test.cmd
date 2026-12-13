@echo off
REM # test.cmd
REM ## Overview
REM Roundtrip smoke test suite for the xar component on Windows.
REM
REM ## Usage
REM call _lib\toolchains\xar\test.cmd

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

call "!SCRIPT_DIR!\env.cmd"
set "_XAR_TD=!_LS_TMP!\ls_xar_test_!RANDOM!_!RANDOM!"
if not exist "!_XAR_TD!\src" mkdir "!_XAR_TD!\src"
if not exist "!_XAR_TD!\out" mkdir "!_XAR_TD!\out"
> "!_XAR_TD!\src\Distribution" echo ^<installer-gui-script minSpecVersion="2"/^>
> "!_XAR_TD!\src\PackageInfo" echo ^<pkg-info format-version="2" identifier="org.libscript.xar.test" version="1.0.0"/^>
pushd "!_XAR_TD!\src"
xar -cf "!_XAR_TD!\sample.pkg" Distribution PackageInfo
set "_XAR_RC=!errorlevel!"
popd
if not "!_XAR_RC!"=="0" (
    if exist "!_XAR_TD!" rmdir /s /q "!_XAR_TD!" >nul 2>&1
    echo [FAIL] xar failed to create sample.pkg 1>&2
    exit /b 1
)
pushd "!_XAR_TD!\out"
xar -xf "!_XAR_TD!\sample.pkg"
popd
if not exist "!_XAR_TD!\out\PackageInfo" (
    if exist "!_XAR_TD!" rmdir /s /q "!_XAR_TD!" >nul 2>&1
    echo [FAIL] xar failed to extract PackageInfo 1>&2
    exit /b 1
)
if exist "!_XAR_TD!" rmdir /s /q "!_XAR_TD!" >nul 2>&1
echo [PASS] xar flat .pkg roundtrip verified.
exit /b 0
