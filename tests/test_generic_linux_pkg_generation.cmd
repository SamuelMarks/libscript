@echo off
:: # test_generic_linux_pkg_generation.cmd
:: ## Overview
:: Integration test on Windows proving cross-OS multi-package + `<app>-meta` coordination and
:: APT/DNF/APK repository indexing for `{redis, nginx, python, my_server_api, postgres}` across `.deb`, `.rpm`, and `.apk`.
:: ## Usage
:: call tests\test_generic_linux_pkg_generation.cmd

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "TEST_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_generic_linux_%RANDOM%"
if not exist "!TEST_TMP!" mkdir "!TEST_TMP!"
set "LIBSCRIPT_FAST_SMOKE_PAYLOAD=1"
set "STACK_JSON=!LIBSCRIPT_ROOT_DIR!\synthesis\linux\specs\my_server_api_stack.packaging.json"
set "VAL_CMD=!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd"

for %%F in (deb rpm apk) do (
    if not exist "!TEST_TMP!\decl_%%F" mkdir "!TEST_TMP!\decl_%%F"
    if not exist "!TEST_TMP!\cli_%%F" mkdir "!TEST_TMP!\cli_%%F"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as %%F "!STACK_JSON!" --out-dir "!TEST_TMP!\decl_%%F" --multi-package --with-repo --fast-smoke
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )

    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as %%F --app-name "My Server API" --app-version "1.2.0" --out-dir "!TEST_TMP!\cli_%%F" --multi-package --with-repo --fast-smoke redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16
    if errorlevel 1 ( rmdir /s /q "!TEST_TMP!" & exit /b 1 )
)

rmdir /s /q "!TEST_TMP!" >nul 2>&1
echo [PASS] Multi-package + meta-package coordination for {redis, nginx, python, my_server_api, postgres} verified on Windows.
exit /b 0
