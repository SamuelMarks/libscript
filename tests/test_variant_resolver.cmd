@echo off
:: # test_variant_resolver.cmd
::
:: ## Overview
:: Unit and integration test suite on Windows for the T0 8-level variant resolver, version policies, exit code 65, config variant CLI, and 2x idempotency.
::
:: ## Usage
:: call tests\test_variant_resolver.cmd

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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
:: Executes all variant precedence, version policy, and config CLI tests on Windows.
:root_found
set "WORK_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_vr_!RANDOM!_!RANDOM!"
if not exist "!WORK_DIR!" mkdir "!WORK_DIR!"
set "LIBSCRIPT_PREFERENCES_FILE=!WORK_DIR!\preferences.json"
set "LIBSCRIPT_TARGET_OS=windows"
set "LIBSCRIPT_CLI_VARIANT="
set "LIBSCRIPT_VARIANT="
set "LIBSCRIPT_DISTRO_COMPONENTS="
set "LIBSCRIPT_LIBSCRIPT_COMPONENTS="
set "NODEJS_VARIANT="
set "POSTGRES_VARIANT="

echo === 1. 8-Level Precedence Chain ===
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "nodejs" "22" "cli" >nul
call :assert_eq "libscript" "!LIBSCRIPT_WINNING_VARIANT!" "Level 8 built-in CLI default is libscript"
if errorlevel 1 goto :fail

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "postgres" "16" "docker-compose" >nul
call :assert_eq "distro" "!LIBSCRIPT_WINNING_VARIANT!" "Level 8 docker-compose backing service is distro"
if errorlevel 1 goto :fail

set "LIBSCRIPT_VARIANT=distro"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "nodejs" "22" "cli" >nul
call :assert_eq "distro" "!LIBSCRIPT_WINNING_VARIANT!" "Level 6 LIBSCRIPT_VARIANT=distro"
if errorlevel 1 goto :fail

set "LIBSCRIPT_MANIFEST_FILE=!WORK_DIR!\libscript.json"
(
    echo {
    echo   "name": "win-stack",
    echo   "variant_policy": {
    echo     "default_variant": "libscript",
    echo     "per_platform": { "windows": "distro-backing" }
    echo   },
    echo   "deps": {
    echo     "postgres": "16",
    echo     "nodejs": "22",
    echo     "redis": { "version": "7.2", "variant": "libscript" }
    echo   }
    echo }
) > "!LIBSCRIPT_MANIFEST_FILE!"

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "postgres" "16" "manifest" >nul
call :assert_eq "distro" "!LIBSCRIPT_WINNING_VARIANT!" "Level 5 variant_policy.per_platform.windows=distro-backing -> postgres=distro"
if errorlevel 1 goto :fail

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "nodejs" "22" "manifest" >nul
call :assert_eq "libscript" "!LIBSCRIPT_WINNING_VARIANT!" "Level 5 variant_policy.per_platform.windows=distro-backing -> nodejs=libscript"
if errorlevel 1 goto :fail

set "LIBSCRIPT_CLI_VARIANT=distro"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "redis" "7.2" "manifest" >nul
call :assert_eq "libscript" "!LIBSCRIPT_WINNING_VARIANT!" "Level 3 deps.redis.variant=libscript overrides Level 4 --variant=distro"
if errorlevel 1 goto :fail

set "REDIS_VARIANT=vendor-repo"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "redis" "7.2" "manifest" >nul
call :assert_eq "vendor-repo" "!LIBSCRIPT_WINNING_VARIANT!" "Level 2 REDIS_VARIANT overrides Level 3"
if errorlevel 1 goto :fail

set "LIBSCRIPT_DISTRO_COMPONENTS=redis"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "redis" "7.2" "manifest" >nul
call :assert_eq "distro" "!LIBSCRIPT_WINNING_VARIANT!" "Level 1 --distro-components overrides Level 2"
if errorlevel 1 goto :fail

echo === 2. Strict Variant Exit Code 65 ===
set "LIBSCRIPT_DISTRO_COMPONENTS="
set "REDIS_VARIANT="
set "LIBSCRIPT_CLI_VARIANT="
set "LIBSCRIPT_VARIANT="
set "LIBSCRIPT_MANIFEST_FILE="
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_check_version_policy "nodejs" "22" "18.19.1" "major" "error" >nul 2>&1
set "_STRICT_RC=!ERRORLEVEL!"
call :assert_eq "65" "!_STRICT_RC!" "Strict version mismatch exits with code 65"
if errorlevel 1 goto :fail

echo === 3. Config Variant CLI ^& 2x Idempotency ===
set "LIBSCRIPT_CONFIG_DIR=!WORK_DIR!\cfg"
set "LIBSCRIPT_PREFERENCES_FILE="
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" config variant set distro-backing >nul
if errorlevel 1 goto :fail
copy /y "!WORK_DIR!\cfg\preferences.json" "!WORK_DIR!\p1.json" >nul
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" config variant set distro-backing >nul
if errorlevel 1 goto :fail
fc /b "!WORK_DIR!\cfg\preferences.json" "!WORK_DIR!\p1.json" >nul 2>&1
if errorlevel 1 goto :fail
echo [PASS] 2x config variant set idempotent

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" config variant explain postgres 16 > "!WORK_DIR!\explain.txt"
if errorlevel 1 goto :fail
findstr /C:"PostgreSQL.PostgreSQL.16" "!WORK_DIR!\explain.txt" >nul 2>&1
if errorlevel 1 goto :fail
echo [PASS] config variant explain resolved WinGet PostgreSQL.PostgreSQL.16

if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
echo === All Windows Variant Resolver Tests Passed ===
exit /b 0

:: ## assert_eq
:: Verifies %1 equals %2 and prints diagnostic %3.
:assert_eq
if not "%~1"=="%~2" (
    echo [FAIL] %~3: expected "%~1", got "%~2" 1>&2
    exit /b 1
)
echo [PASS] %~3 ^(%~2^)
exit /b 0

:: ## fail
:: Cleans temporary workspace and exits 1.
:fail
if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
exit /b 1
