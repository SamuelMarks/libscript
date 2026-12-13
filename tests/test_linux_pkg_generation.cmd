@echo off
REM # test_linux_pkg_generation.cmd
REM ## Overview
REM End-to-end test suite on Windows for cross-OS Linux `.deb`, `.rpm`, and `.apk` generation across
REM `--online`, `--online-remote-repo`, and 4-way `--offline` modes using C11 packers (`ls-deb-pack.exe`, `ls-rpm-pack.exe`, `ls-apk-pack.exe`).
REM ## Usage
REM call tests\test_linux_pkg_generation.cmd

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
set "TEST_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_linux_pkg_gen_%RANDOM%"
if not exist "!TEST_TMP!" mkdir "!TEST_TMP!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1"
set "SPEC_JSON=!LIBSCRIPT_ROOT_DIR!\synthesis\linux\specs\gitea.packaging.json"
set "VAL_CMD=!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd"

for %%F in (deb rpm apk) do (
    if not exist "!TEST_TMP!\%%F_on" mkdir "!TEST_TMP!\%%F_on"
    if not exist "!TEST_TMP!\%%F_rm" mkdir "!TEST_TMP!\%%F_rm"
    if not exist "!TEST_TMP!\%%F_of" mkdir "!TEST_TMP!\%%F_of"
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_%%F.cmd" "!SPEC_JSON!" --online --monolithic --out "!TEST_TMP!\%%F_on\gitea.%%F" --fast-smoke
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )
    call "!VAL_CMD!" "!TEST_TMP!\%%F_on\gitea.%%F" --mode online
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )

    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_%%F.cmd" "!SPEC_JSON!" --online-remote-repo --repo-base-url https://pkgs.example.org/linux --monolithic --out "!TEST_TMP!\%%F_rm\gitea.%%F" --fast-smoke
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )
    call "!VAL_CMD!" "!TEST_TMP!\%%F_rm\gitea.%%F" --mode remote
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )

    call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\build_%%F.cmd" "!SPEC_JSON!" --offline --monolithic --out "!TEST_TMP!\%%F_of\gitea.%%F" --fast-smoke
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )
    call "!VAL_CMD!" "!TEST_TMP!\%%F_of\gitea.%%F" --mode offline
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )
)

rmdir /s /q "!TEST_TMP!" >nul 2>&1
echo [PASS] All Windows cross-OS Linux .deb, .rpm, and .apk generation checks succeeded.
exit /b 0
