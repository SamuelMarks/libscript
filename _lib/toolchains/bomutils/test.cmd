@echo off
REM # test.cmd
REM ## Overview
REM Roundtrip smoke test suite for the bomutils component (mkbom & lsbom) on Windows.
REM
REM ## Usage
REM call _lib\toolchains\bomutils\test.cmd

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
set "_BOM_TD=!_LS_TMP!\ls_bom_test_!RANDOM!_!RANDOM!"
if not exist "!_BOM_TD!\root\opt\demo" mkdir "!_BOM_TD!\root\opt\demo"
> "!_BOM_TD!\root\opt\demo\hello.txt" echo bom-payload-ok
mkbom "!_BOM_TD!\root" "!_BOM_TD!\Package.bom"
if errorlevel 1 (
    if exist "!_BOM_TD!" rmdir /s /q "!_BOM_TD!" >nul 2>&1
    echo [FAIL] mkbom failed to generate Package.bom 1>&2
    exit /b 1
)
lsbom "!_BOM_TD!\Package.bom" > "!_BOM_TD!\lsbom.out"
findstr /I /C:"hello.txt" "!_BOM_TD!\lsbom.out" >nul 2>&1
if errorlevel 1 (
    if exist "!_BOM_TD!" rmdir /s /q "!_BOM_TD!" >nul 2>&1
    echo [FAIL] lsbom output missing hello.txt 1>&2
    exit /b 1
)
if exist "!_BOM_TD!" rmdir /s /q "!_BOM_TD!" >nul 2>&1
echo [PASS] bomutils roundtrip ^(mkbom + lsbom^) verified.
exit /b 0
