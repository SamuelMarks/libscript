@echo off
REM # test_variant_resolver.cmd
REM
REM ## Overview
REM Unit and integration test suite on Windows for the T0 8-level variant resolver, version policies, exit code 65, config variant CLI, and 2x idempotency.
REM
REM ## Usage
REM call tests\test_variant_resolver.cmd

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
REM Executes all variant precedence, version policy, and config CLI tests on Windows.
:root_found
set "WORK_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\test_vr_!RANDOM!_!RANDOM!"
if not exist "!WORK_DIR!" mkdir "!WORK_DIR!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_PREFERENCES_FILE=!WORK_DIR!\preferences.json"
REM wincheck disable=CMD2013
set "LIBSCRIPT_TARGET_OS=windows"
REM wincheck disable=CMD2013
set "LIBSCRIPT_CLI_VARIANT="
REM wincheck disable=CMD2013
set "LIBSCRIPT_VARIANT="
REM wincheck disable=CMD2013
set "LIBSCRIPT_DISTRO_COMPONENTS="
REM wincheck disable=CMD2013
set "LIBSCRIPT_LIBSCRIPT_COMPONENTS="
REM wincheck disable=CMD2013
set "NODEJS_VARIANT="
REM wincheck disable=CMD2013
set "POSTGRES_VARIANT="
set "LIBSCRIPT_WINNING_VARIANT="

echo === 1. 8-Level Precedence Chain ===
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "nodejs" "22" "cli" >nul
call :assert_eq "libscript" "!LIBSCRIPT_WINNING_VARIANT!" "Level 8 built-in CLI default is libscript"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "postgres" "16" "docker-compose" >nul
call :assert_eq "distro" "!LIBSCRIPT_WINNING_VARIANT!" "Level 8 docker-compose backing service is distro"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

REM wincheck disable=CMD2013
set "LIBSCRIPT_VARIANT=distro"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "nodejs" "22" "cli" >nul
call :assert_eq "distro" "!LIBSCRIPT_WINNING_VARIANT!" "Level 6 LIBSCRIPT_VARIANT=distro"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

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
if errorlevel 1 (call :fail & exit /b !errorlevel!)

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "nodejs" "22" "manifest" >nul
call :assert_eq "libscript" "!LIBSCRIPT_WINNING_VARIANT!" "Level 5 variant_policy.per_platform.windows=distro-backing -> nodejs=libscript"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

REM wincheck disable=CMD2013
set "LIBSCRIPT_CLI_VARIANT=distro"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "redis" "7.2" "manifest" >nul
call :assert_eq "libscript" "!LIBSCRIPT_WINNING_VARIANT!" "Level 3 deps.redis.variant=libscript overrides Level 4 --variant=distro"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

REM wincheck disable=CMD2013
set "REDIS_VARIANT=vendor-repo"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "redis" "7.2" "manifest" >nul
call :assert_eq "vendor-repo" "!LIBSCRIPT_WINNING_VARIANT!" "Level 2 REDIS_VARIANT overrides Level 3"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

REM wincheck disable=CMD2013
set "LIBSCRIPT_DISTRO_COMPONENTS=redis"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "redis" "7.2" "manifest" >nul
call :assert_eq "distro" "!LIBSCRIPT_WINNING_VARIANT!" "Level 1 --distro-components overrides Level 2"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === 2. Strict Variant Exit Code 65 ===
REM wincheck disable=CMD2013
set "LIBSCRIPT_DISTRO_COMPONENTS="
REM wincheck disable=CMD2013
set "REDIS_VARIANT="
REM wincheck disable=CMD2013
set "LIBSCRIPT_CLI_VARIANT="
REM wincheck disable=CMD2013
set "LIBSCRIPT_VARIANT="
set "LIBSCRIPT_MANIFEST_FILE="
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_check_version_policy "nodejs" "22" "18.19.1" "major" "error" >nul 2>&1
set "_STRICT_RC=!ERRORLEVEL!"
call :assert_eq "65" "!_STRICT_RC!" "Strict version mismatch exits with code 65"
if errorlevel 1 (call :fail & exit /b !errorlevel!)

echo === 3. Config Variant CLI ^& 2x Idempotency ===
REM wincheck disable=CMD2013
set "LIBSCRIPT_CONFIG_DIR=!WORK_DIR!\cfg"
REM wincheck disable=CMD2013
set "LIBSCRIPT_PREFERENCES_FILE="
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" config variant set distro-backing >nul
if errorlevel 1 (call :fail & exit /b !errorlevel!)
copy /y "!WORK_DIR!\cfg\preferences.json" "!WORK_DIR!\p1.json" >nul
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" config variant set distro-backing >nul
if errorlevel 1 (call :fail & exit /b !errorlevel!)
fc /b "!WORK_DIR!\cfg\preferences.json" "!WORK_DIR!\p1.json" >nul 2>&1
if errorlevel 1 (call :fail & exit /b !errorlevel!)
echo [PASS] 2x config variant set idempotent

set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" config variant explain postgres 16 > "!WORK_DIR!\explain.txt"
if errorlevel 1 (call :fail & exit /b !errorlevel!)
findstr /C:"PostgreSQL.PostgreSQL.16" "!WORK_DIR!\explain.txt" >nul 2>&1
if errorlevel 1 (call :fail & exit /b !errorlevel!)
echo [PASS] config variant explain resolved WinGet PostgreSQL.PostgreSQL.16

if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
echo === All Windows Variant Resolver Tests Passed ===
exit /b 0

REM ## assert_eq
REM Verifies %1 equals %2 and prints diagnostic %3.
:assert_eq
if not "%~1"=="%~2" (
    echo [FAIL] %~3: expected "%~1", got "%~2" 1>&2
    exit /b 1
)
echo [PASS] %~3 ^(%~2^)
exit /b 0

REM ## fail
REM Cleans temporary workspace and exits 1.
:fail
if exist "!WORK_DIR!" rd /s /q "!WORK_DIR!" >nul 2>&1
exit /b 1
