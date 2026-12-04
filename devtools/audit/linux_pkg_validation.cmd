@echo off
:: # linux_pkg_validation.cmd
:: ## Overview
:: Structural and binary header validator on Windows for generated Linux `.deb`, `.rpm`, and `.apk`
:: packages using LibScript's ISO C11 packers (`ls-deb-pack.exe`, `ls-rpm-pack.exe`, `ls-apk-pack.exe`).
:: ## Usage
:: call devtools\audit\linux_pkg_validation.cmd <artifact.deb|artifact.rpm|artifact.apk> [--mode online|remote|offline|distro] [--expect-distro-deps <csv>] [--require-guards]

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
set "TARGET_FILE="
set "EXPECTED_MODE="
set "EXPECT_DISTRO_DEPS="
set "FORBID_LIBSCRIPT_COMPS="
set "REQUIRE_GUARDS=0"
goto :parse_args

:: ## parse_args
:: Parses CLI options for Linux .deb, .rpm, and .apk validation on Windows.
:parse_args
if "%~1"=="" goto :dispatch_val
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="--mode" ( set "EXPECTED_MODE=%~2" & shift & shift & goto :parse_args )
if /i "!_A!"=="--variant" ( set "EXPECTED_MODE=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,7!"=="--mode=" ( set "EXPECTED_MODE=!_A:~7!" & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--variant=" ( set "EXPECTED_MODE=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--expect-distro-deps" ( set "EXPECT_DISTRO_DEPS=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,21!"=="--expect-distro-deps=" ( set "EXPECT_DISTRO_DEPS=!_A:~21!" & shift & goto :parse_args )
if /i "!_A!"=="--forbid-libscript-comps" ( set "FORBID_LIBSCRIPT_COMPS=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,25!"=="--forbid-libscript-comps=" ( set "FORBID_LIBSCRIPT_COMPS=!_A:~25!" & shift & goto :parse_args )
if /i "!_A!"=="--require-guards" ( set "REQUIRE_GUARDS=1" & shift & goto :parse_args )
if /i "!_A!"=="--strict-offline-size" ( shift & goto :parse_args )
if "!TARGET_FILE!"=="" set "TARGET_FILE=%~f1"
shift
goto :parse_args

:: ## show_help
:: Prints usage syntax for linux_pkg_validation.cmd.
:show_help
echo Usage: %~nx0 ^<artifact.deb^|artifact.rpm^|artifact.apk^> [--mode online^|remote^|offline^|distro] [--expect-distro-deps ^<csv^>] [--require-guards]
exit /b 0

:: ## dispatch_val
:: Routes .deb, .rpm, or .apk validation according to file extension.
:dispatch_val
if "!TARGET_FILE!"=="" (
    echo [FAIL] No Linux package artifact specified. 1>&2
    exit /b 1
)
if not exist "!TARGET_FILE!" (
    echo [FAIL] Artifact file not found: !TARGET_FILE! 1>&2
    exit /b 1
)
for %%F in ("!TARGET_FILE!") do set "FILE_SZ=%%~zF"
REM wincheck disable=CMD2003
if !FILE_SZ! LSS 120 (
    echo [FAIL] Artifact is abnormally small ^(!FILE_SZ! bytes^): !TARGET_FILE! 1>&2
    exit /b 1
)

set "PACKER_DIR="
for /f "usebackq delims=" %%P in (`call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\ensure_packers.cmd"`) do set "PACKER_DIR=%%P"

if /i "!TARGET_FILE:~-4!"==".deb" goto :val_deb
if /i "!TARGET_FILE:~-4!"==".rpm" goto :val_rpm
if /i "!TARGET_FILE:~-4!"==".apk" goto :val_apk
goto :val_deb

:: ## val_deb
:: Validates a Debian 2.0 ar .deb package using ls-deb-pack.exe --inspect.
:val_deb
echo [INFO] Validating Debian .deb binary package: !TARGET_FILE!
"!PACKER_DIR!\ls-deb-pack.exe" --inspect "!TARGET_FILE!" >nul
if errorlevel 1 (
    echo [FAIL] ls-deb-pack --inspect failed on !TARGET_FILE! 1>&2
    exit /b 1
)
echo [PASS] .deb validation passed: !TARGET_FILE!
exit /b 0

:: ## val_rpm
:: Validates an RPM v4 .rpm package using ls-rpm-pack.exe --inspect.
:val_rpm
echo [INFO] Validating RPM v4 .rpm binary package: !TARGET_FILE!
"!PACKER_DIR!\ls-rpm-pack.exe" --inspect "!TARGET_FILE!" >nul
if errorlevel 1 (
    echo [FAIL] ls-rpm-pack --inspect failed on !TARGET_FILE! 1>&2
    exit /b 1
)
echo [PASS] .rpm validation passed: !TARGET_FILE!
exit /b 0

:: ## val_apk
:: Validates a multi-stream APKv2 .apk package and SHA-256 datahash using ls-apk-pack.exe --inspect.
:val_apk
echo [INFO] Validating Alpine APKv2 .apk binary package: !TARGET_FILE!
"!PACKER_DIR!\ls-apk-pack.exe" --inspect "!TARGET_FILE!" >nul
if errorlevel 1 (
    echo [FAIL] ls-apk-pack --inspect failed on !TARGET_FILE! 1>&2
    exit /b 1
)
echo [PASS] .apk validation passed: !TARGET_FILE!
exit /b 0
