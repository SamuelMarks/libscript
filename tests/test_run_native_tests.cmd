@echo off
REM # test_run_native_tests.cmd
REM ## Overview
REM Validates run_native_tests.cmd execution, verifying CLI options, OS detection, dry-run mode, manifest filtering, and output artifact creation.
REM ## Usage
REM test_run_native_tests.cmd tests/test_run_native_tests.cmd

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


set "THIS_DIR=!SCRIPT_DIR!\"
if "%THIS_DIR:~-1%"=="\" set "THIS_DIR=%THIS_DIR:~0,-1%"
set "REPO_ROOT=%THIS_DIR%\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"

set "TEST_TMP=!_LS_TMP!\test_run_native_%RANDOM%"
if not exist "%TEST_TMP%" mkdir "%TEST_TMP%" >nul 2>&1
if not exist "%TEST_TMP%\_lib\catA\compA" mkdir "%TEST_TMP%\_lib\catA\compA" >nul 2>&1
if not exist "%TEST_TMP%\_lib\catB\compB" mkdir "%TEST_TMP%\_lib\catB\compB" >nul 2>&1
if not exist "%TEST_TMP%\engine\common" mkdir "%TEST_TMP%\engine\common" >nul 2>&1
if not exist "%TEST_TMP%\tests" mkdir "%TEST_TMP%\tests" >nul 2>&1

type nul > "%TEST_TMP%\libscript.cmd"

> "%TEST_TMP%\_lib\catA\compA\manifest.json" (
    echo {
    echo   "name": "compA",
    echo   "os_whitelist": ["all"],
    echo   "os_blacklist": []
    echo }
)

> "%TEST_TMP%\_lib\catB\compB\manifest.json" (
    echo {
    echo   "name": "compB",
    echo   "os_whitelist": ["all"],
    echo   "os_blacklist": ["windows"]
    echo }
)

copy /Y "%REPO_ROOT%\tests\run_native_tests.cmd" "%TEST_TMP%\tests\run_native_tests.cmd" >nul
if exist "%REPO_ROOT%\tests\update_results.cmd" (
    copy /Y "%REPO_ROOT%\tests\update_results.cmd" "%TEST_TMP%\tests\update_results.cmd" >nul
)

set "_MD_PIPE=|"
> "%TEST_TMP%\README.md" (
    echo # Mock Project
    echo.
    echo ## Supported Components
    echo.
    echo !_MD_PIPE! Component !_MD_PIPE! Linux ^(apk^) !_MD_PIPE! Linux ^(deb^) !_MD_PIPE! Linux ^(rpm^) !_MD_PIPE! Windows !_MD_PIPE! SunOS !_MD_PIPE! FreeBSD !_MD_PIPE!
    echo !_MD_PIPE!---!_MD_PIPE!---!_MD_PIPE!---!_MD_PIPE!---!_MD_PIPE!---!_MD_PIPE!---!_MD_PIPE!
    echo !_MD_PIPE! `compA` !_MD_PIPE! ❓ !_MD_PIPE! ❓ !_MD_PIPE! ❓ !_MD_PIPE! - !_MD_PIPE! - !_MD_PIPE! - !_MD_PIPE!
    echo !_MD_PIPE! `compB` !_MD_PIPE! ❓ !_MD_PIPE! ❓ !_MD_PIPE! ❓ !_MD_PIPE! - !_MD_PIPE! - !_MD_PIPE! - !_MD_PIPE!
    echo.
    echo ## License
    echo MIT
)

REM Test 1: Dry run with compA
pushd "%TEST_TMP%"
call "%TEST_TMP%\tests\run_native_tests.cmd" --dry-run compA
popd

if not exist "%TEST_TMP%\tests_tmp\compA.windows.success" (
    echo [ERROR] compA.windows.success was not created
    rmdir /s /q "%TEST_TMP%" >nul 2>&1
    exit /b 1
)

REM Test 2: Dry run with category flag
pushd "%TEST_TMP%"
call "%TEST_TMP%\tests\run_native_tests.cmd" --dry-run --category catA
popd

if not exist "%TEST_TMP%\tests_tmp\compA.windows.stdout" (
    echo [ERROR] compA.windows.stdout was not created from category run
    rmdir /s /q "%TEST_TMP%" >nul 2>&1
    exit /b 1
)

rmdir /s /q "%TEST_TMP%" >nul 2>&1
echo run_native_tests.cmd tests passed successfully.
goto :eof
