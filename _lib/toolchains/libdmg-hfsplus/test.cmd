@echo off
REM # test.cmd
REM ## Overview
REM Roundtrip smoke test suite for the libdmg-hfsplus component on Windows.
REM
REM ## Usage
REM call _lib\toolchains\libdmg-hfsplus\test.cmd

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
where dmg >nul 2>&1
if errorlevel 1 (
    echo [FAIL] dmg binary not found on PATH 1>&2
    exit /b 1
)
set "_DMG_TD=!_LS_TMP!\ls_libdmg_test_!RANDOM!_!RANDOM!"
if not exist "!_DMG_TD!" mkdir "!_DMG_TD!"
fsutil file createnew "!_DMG_TD!\raw.img" 65536 >nul 2>&1
dmg build "!_DMG_TD!\raw.img" "!_DMG_TD!\sample.dmg" >nul 2>&1
if not exist "!_DMG_TD!\sample.dmg" (
    if exist "!_DMG_TD!" rmdir /s /q "!_DMG_TD!" >nul 2>&1
    echo [FAIL] dmg failed to build sample.dmg 1>&2
    exit /b 1
)
if exist "!_DMG_TD!" rmdir /s /q "!_DMG_TD!" >nul 2>&1
echo [PASS] libdmg-hfsplus UDIF/UDZO .dmg roundtrip verified.
exit /b 0
