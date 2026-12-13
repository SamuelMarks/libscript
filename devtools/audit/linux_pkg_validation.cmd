@echo off
REM # linux_pkg_validation.cmd
REM ## Overview
REM Structural and binary header validator on Windows for generated Linux `.deb`, `.rpm`, and `.apk`
REM packages using LibScript's ISO C11 packers (`ls-deb-pack.exe`, `ls-rpm-pack.exe`, `ls-apk-pack.exe`).
REM ## Usage
REM call devtools\audit\linux_pkg_validation.cmd <artifact.deb|artifact.rpm|artifact.apk> [--mode online|remote|offline|distro] [--expect-distro-deps <csv>] [--require-guards]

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
set "TARGET_FILE="
set "_LPV_HELP=0"
call :parse_args %*
if "!_LPV_HELP!"=="1" (
    call :show_help
    exit /b !errorlevel!
)
goto :dispatch_val

REM ## parse_args
REM Parses CLI options for Linux .deb, .rpm, and .apk validation on Windows.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
if /i "!_A!"=="--help" set "_LPV_HELP=1"
if /i "!_A!"=="-h" set "_LPV_HELP=1"
if /i "!_A!"=="/?" set "_LPV_HELP=1"
if "!_LPV_HELP!"=="1" exit /b 0
set "_LPV_SH=1"
if /i "!_A!"=="--mode" (
    set "_LPV_SH=2"
) else if /i "!_A!"=="--variant" (
    set "_LPV_SH=2"
) else if /i "!_A:~0,7!"=="--mode=" (
    set "_LPV_SH=1"
) else if /i "!_A:~0,10!"=="--variant=" (
    set "_LPV_SH=1"
) else if /i "!_A!"=="--expect-distro-deps" (
    set "_LPV_SH=2"
) else if /i "!_A:~0,21!"=="--expect-distro-deps=" (
    set "_LPV_SH=1"
) else if /i "!_A!"=="--forbid-libscript-comps" (
    set "_LPV_SH=2"
) else if /i "!_A:~0,25!"=="--forbid-libscript-comps=" (
    set "_LPV_SH=1"
) else if /i "!_A!"=="--require-guards" (
    set "_LPV_SH=1"
) else if /i "!_A!"=="--strict-offline-size" (
    set "_LPV_SH=1"
) else if "!TARGET_FILE!"=="" (
    set "TARGET_FILE=%~f1"
)
shift
if "!_LPV_SH!"=="2" shift
goto :parse_args

REM ## show_help
REM Prints usage syntax for linux_pkg_validation.cmd.
:show_help
echo Usage: %~nx0 ^<artifact.deb^|artifact.rpm^|artifact.apk^> [--mode online^|remote^|offline^|distro] [--expect-distro-deps ^<csv^>] [--require-guards]
exit /b 0

REM ## dispatch_val
REM Routes .deb, .rpm, or .apk validation according to file extension.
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

if /i "!TARGET_FILE:~-4!"==".rpm" (
    call :val_rpm
    exit /b !errorlevel!
)
if /i "!TARGET_FILE:~-4!"==".apk" (
    call :val_apk
    exit /b !errorlevel!
)
goto :val_deb

REM ## val_deb
REM Validates a Debian 2.0 ar .deb package using ls-deb-pack.exe --inspect.
:val_deb
echo [INFO] Validating Debian .deb binary package: !TARGET_FILE!
"!PACKER_DIR!\ls-deb-pack.exe" --inspect "!TARGET_FILE!" >nul
if errorlevel 1 (
    echo [FAIL] ls-deb-pack --inspect failed on !TARGET_FILE! 1>&2
    exit /b 1
)
echo [PASS] .deb validation passed: !TARGET_FILE!
exit /b 0

REM ## val_rpm
REM Validates an RPM v4 .rpm package using ls-rpm-pack.exe --inspect.
:val_rpm
echo [INFO] Validating RPM v4 .rpm binary package: !TARGET_FILE!
"!PACKER_DIR!\ls-rpm-pack.exe" --inspect "!TARGET_FILE!" >nul
if errorlevel 1 (
    echo [FAIL] ls-rpm-pack --inspect failed on !TARGET_FILE! 1>&2
    exit /b 1
)
echo [PASS] .rpm validation passed: !TARGET_FILE!
exit /b 0

REM ## val_apk
REM Validates a multi-stream APKv2 .apk package and SHA-256 datahash using ls-apk-pack.exe --inspect.
:val_apk
echo [INFO] Validating Alpine APKv2 .apk binary package: !TARGET_FILE!
"!PACKER_DIR!\ls-apk-pack.exe" --inspect "!TARGET_FILE!" >nul
if errorlevel 1 (
    echo [FAIL] ls-apk-pack --inspect failed on !TARGET_FILE! 1>&2
    exit /b 1
)
echo [PASS] .apk validation passed: !TARGET_FILE!
exit /b 0
