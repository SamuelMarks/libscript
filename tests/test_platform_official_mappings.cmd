@echo off
REM # test_platform_official_mappings.cmd
REM
REM ## Overview
REM Automated Windows Batch test suite simulating all 7 primary OS platforms (macOS, Windows, Alpine,
REM Debian/Ubuntu, Rocky, OmniOS, FreeBSD) across Tier-1 recipes and verifying `2x` idempotency.
REM
REM ## Usage
REM call tests\test_platform_official_mappings.cmd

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
set "TEST_ROOT=!_LS_TMP!\ls_test_plat_map_%RANDOM%"
if not exist "!TEST_ROOT!" mkdir "!TEST_ROOT!"
set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"

echo === Running 7-Platform Official Mapping Suite ^(Pass 1/2^) ===
call :run_suite 1
if errorlevel 1 (call :fail_cleanup & exit /b !errorlevel!)

echo === Running 7-Platform Official Mapping Suite ^(Pass 2/2 - Idempotency^) ===
call :run_suite 2
if errorlevel 1 (call :fail_cleanup & exit /b !errorlevel!)

rmdir /s /q "!TEST_ROOT!" >nul 2>&1
echo [PASS] All 7-platform official mappings and offline caches verified ^(2x idempotent^).
exit /b 0

REM ## run_suite
REM Executes one full pass of 7-platform official package resolution and offline hydration assertions.
:run_suite
call :assert_spec "nodejs" "22" "macos" "brew" "node@22"
if errorlevel 1 exit /b 1
call :assert_spec "postgres" "16" "macos" "brew" "postgresql@16"
if errorlevel 1 exit /b 1
call :assert_spec "nodejs" "22" "windows" "winget" "OpenJS.NodeJS.22"
if errorlevel 1 exit /b 1
call :assert_spec "postgres" "16" "windows" "winget" "PostgreSQL.PostgreSQL.16"
if errorlevel 1 exit /b 1
call :assert_spec "nodejs" "22" "alpine" "apk" "nodejs"
if errorlevel 1 exit /b 1
call :assert_spec "postgres" "16" "alpine" "apk" "postgresql16"
if errorlevel 1 exit /b 1
call :assert_spec "nodejs" "20" "debian" "apt-get" "nodejs"
if errorlevel 1 exit /b 1
call :assert_spec "python" "3.12" "rocky" "dnf" "python3.12"
if errorlevel 1 exit /b 1
call :assert_spec "nodejs" "22" "omnios" "pkg-ips" "ooce/runtime/node-22"
if errorlevel 1 exit /b 1
call :assert_spec "postgres" "16" "omnios" "pkg-ips" "ooce/database/postgresql-16"
if errorlevel 1 exit /b 1
call :assert_spec "nodejs" "22" "freebsd" "pkg-freebsd" "node22"
if errorlevel 1 exit /b 1
call :assert_spec "postgres" "16" "freebsd" "pkg-freebsd" "postgresql16-server"
if errorlevel 1 exit /b 1

call "!LIBSCRIPT_ROOT_DIR!\synthesis\common\hydrate_distro_cache.cmd" --platform windows --variant distro --include-oci --mock-hydrate --cache-dir "!TEST_ROOT!\cache" nodejs 22 postgres 16 >nul
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\synthesis\common\hydrate_distro_cache.cmd" --platform windows --variant distro --include-oci --verify-only --cache-dir "!TEST_ROOT!\cache" nodejs 22 postgres 16 >nul
if errorlevel 1 exit /b 1
exit /b 0

REM ## assert_spec
REM Verifies that libscript_resolve_distro_pkg_spec (%1,%2,%3,%4) contains substring (%5).
:assert_spec
set "RESOLVED_DISTRO_PKGS="
call "!VR_CMD!" :libscript_resolve_distro_pkg_spec "%~1" "%~2" "%~3" "%~4"
(echo.!RESOLVED_DISTRO_PKGS!) > "!TEST_ROOT!\res_pkg.txt"
findstr /I /C:"%~5" "!TEST_ROOT!\res_pkg.txt" >nul 2>&1
if errorlevel 1 (
    echo [FAIL] Expected '%~5' for %~1 %~2 on %~3/%~4, got '!RESOLVED_DISTRO_PKGS!' 1>&2
    exit /b 1
)
exit /b 0

REM ## fail_cleanup
REM Removes temporary workspace and exits with code 1.
:fail_cleanup
rmdir /s /q "!TEST_ROOT!" >nul 2>&1
exit /b 1
