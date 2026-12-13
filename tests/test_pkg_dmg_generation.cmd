@echo off
REM # test_pkg_dmg_generation.cmd
REM ## Overview
REM End-to-end verification test suite on Windows for cross-OS macOS `.pkg` and `.dmg` generation across
REM `--online`, `--online-remote-pkgs`, and `--offline` modes, structural validation, and 2x idempotency.
REM ## Usage
REM tests\test_pkg_dmg_generation.cmd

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
set "TEST_TMP_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_pkg_dmg_gen_%RANDOM%"
if not exist "!TEST_TMP_DIR!" mkdir "!TEST_TMP_DIR!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1"
set "SPEC_JSON=!LIBSCRIPT_ROOT_DIR!\synthesis\macos\specs\gitea.packaging.json"
set "VALIDATOR=!LIBSCRIPT_ROOT_DIR!\devtools\audit\pkg_dmg_validation.cmd"

echo === Test: macOS .pkg ^& .dmg End-to-End Generation on Windows ===

set "ONLINE_PKG=!TEST_TMP_DIR!\gitea-online.pkg"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" "!SPEC_JSON!" --online --out "!ONLINE_PKG!"
if errorlevel 1 ( echo [FAIL] Online .pkg build failed & exit /b 1 )
if not exist "!ONLINE_PKG!" ( echo [FAIL] Missing gitea-online.pkg & exit /b 1 )
if not exist "!TEST_TMP_DIR!\gitea-online_choices.xml" ( echo [FAIL] Missing ChoiceChangesXML & exit /b 1 )
call "!VALIDATOR!" "!ONLINE_PKG!" --mode online
if errorlevel 1 exit /b 1
echo [PASS] Online Mode A .pkg + ChoiceChangesXML verified.

set "REMOTE_PKG=!TEST_TMP_DIR!\gitea-remote.pkg"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" "!SPEC_JSON!" --online-remote-pkgs --pkg-base-url "https://releases.libscript.org/macos/pkg" --out "!REMOTE_PKG!"
if errorlevel 1 ( echo [FAIL] Remote .pkg build failed & exit /b 1 )
call "!VALIDATOR!" "!REMOTE_PKG!" --mode remote
if errorlevel 1 exit /b 1
echo [PASS] Online Mode B remote-streaming .pkg verified.

set "MOCK_CACHE=!TEST_TMP_DIR!\mock_cache"
if not exist "!MOCK_CACHE!\runtimes" mkdir "!MOCK_CACHE!\runtimes"
if not exist "!MOCK_CACHE!\databases" mkdir "!MOCK_CACHE!\databases"
echo mock-runtime> "!MOCK_CACHE!\runtimes\gitea.tar.gz"
echo mock-db> "!MOCK_CACHE!\databases\postgres.tar.gz"

set "OFFLINE_PKG=!TEST_TMP_DIR!\gitea-offline.pkg"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" "!SPEC_JSON!" --offline --cache-dir "!MOCK_CACHE!" --out "!OFFLINE_PKG!"
if errorlevel 1 ( echo [FAIL] Offline .pkg build failed & exit /b 1 )
call "!VALIDATOR!" "!OFFLINE_PKG!" --mode offline
if errorlevel 1 exit /b 1
echo [PASS] Offline .pkg verified.

set "ONLINE_DMG=!TEST_TMP_DIR!\gitea-online.dmg"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" "!SPEC_JSON!" --online --dmg-layout pkg-suite --out "!ONLINE_DMG!"
if errorlevel 1 ( echo [FAIL] Online .dmg build failed & exit /b 1 )
call "!VALIDATOR!" "!ONLINE_DMG!" --mode online --dmg-layout pkg-suite
if errorlevel 1 exit /b 1

REM 2x Idempotency check
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_pkg.cmd" "!SPEC_JSON!" --online --out "!ONLINE_PKG!"
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\build_dmg.cmd" "!SPEC_JSON!" --online --dmg-layout pkg-suite --out "!ONLINE_DMG!"
if errorlevel 1 exit /b 1
echo [PASS] 2x consecutive build idempotency verified.

rmdir /s /q "!TEST_TMP_DIR!" >nul 2>&1
echo === All Windows macOS .pkg ^& .dmg Generation Tests Passed ===
exit /b 0
