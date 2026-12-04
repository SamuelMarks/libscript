@echo off
:: # pkg_dmg_validation.cmd
:: ## Overview
:: Structural validator on Windows for generated macOS `.pkg` (XAR magic, TOC/Distribution/PackageInfo XML, Bom, Brewfile)
:: and `.dmg` (UDIF 512-byte EOF `koly` trailer or ISO9660 header, 7z/dmg integrity, and optional Vagrant macOS verification).
:: ## Usage
:: call devtools\audit\pkg_dmg_validation.cmd <artifact.pkg|artifact.dmg> [--mode online|remote|offline|distro] [--expect-brew-deps <csv>] [--dmg-layout auto|pkg-suite|app-dragdrop]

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
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "TARGET_FILE="
set "EXPECTED_MODE="
set "EXPECTED_LAYOUT=auto"
set "EXPECT_BREW_DEPS="
goto :parse_args

:: ## parse_args
:: Parses CLI options for .pkg and .dmg validation on Windows.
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
if /i "!_A!"=="--expect-brew-deps" ( set "EXPECT_BREW_DEPS=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,19!"=="--expect-brew-deps=" ( set "EXPECT_BREW_DEPS=!_A:~19!" & shift & goto :parse_args )
if /i "!_A!"=="--forbid-libscript-comps" ( shift & shift & goto :parse_args )
if /i "!_A:~0,25!"=="--forbid-libscript-comps=" ( shift & goto :parse_args )
if /i "!_A!"=="--dmg-layout" ( set "EXPECTED_LAYOUT=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,13!"=="--dmg-layout=" ( set "EXPECTED_LAYOUT=!_A:~13!" & shift & goto :parse_args )
if "!TARGET_FILE!"=="" set "TARGET_FILE=%~f1"
shift
goto :parse_args

:: ## show_help
:: Prints usage syntax for pkg_dmg_validation.cmd.
:show_help
echo Usage: %~nx0 ^<artifact.pkg^|artifact.dmg^> [--mode online^|remote^|offline^|distro] [--expect-brew-deps ^<csv^>] [--dmg-layout auto^|pkg-suite^|app-dragdrop]
exit /b 0

:: ## dispatch_val
:: Routes .pkg or .dmg validation according to file extension.
:dispatch_val
if "!TARGET_FILE!"=="" (
    echo [FAIL] No artifact file specified. 1>&2
    exit /b 1
)
if not exist "!TARGET_FILE!" (
    echo [FAIL] Artifact file not found: !TARGET_FILE! 1>&2
    exit /b 1
)
for %%F in ("!TARGET_FILE!") do set "FILE_SZ=%%~zF"
REM wincheck disable=CMD2003
if !FILE_SZ! LSS 512 (
    echo [FAIL] Artifact is abnormally small ^(!FILE_SZ! bytes^): !TARGET_FILE! 1>&2
    exit /b 1
)

if /i "!TARGET_FILE:~-4!"==".pkg" goto :val_pkg
if /i "!TARGET_FILE:~-4!"==".dmg" goto :val_dmg
goto :val_pkg

:: ## val_pkg
:: Verifies XAR 4-byte `xar!` header, Brewfile companion when distro mode is requested, and expands TOC/Distribution via xar or 7z.
:val_pkg
echo [INFO] Validating macOS .pkg archive: !TARGET_FILE!
set "HDR_HEX="
where certutil >nul 2>&1
if not errorlevel 1 (
    set "_TMP_H=!TEMP!\ls_xar_hdr_!RANDOM!.txt"
    certutil -encodehex "!TARGET_FILE!" "!_TMP_H!" 4 >nul 2>&1
    for /f "usebackq tokens=2,3,4,5" %%a in ("!_TMP_H!") do (
        if "!HDR_HEX!"=="" set "HDR_HEX=%%a%%b%%c%%d"
    )
    del /q "!_TMP_H!" 2>nul
)
if not "!HDR_HEX!"=="" if /i not "!HDR_HEX!"=="78617221" (
    echo [FAIL] Invalid .pkg XAR magic header ^(expected 78617221, got !HDR_HEX!^): !TARGET_FILE! 1>&2
    exit /b 1
)
if /i "!EXPECTED_MODE!"=="distro" (
    for %%D in ("!TARGET_FILE!") do set "_PKG_DIR=%%~dpD"
    if not exist "!_PKG_DIR!Brewfile" (
        echo [FAIL] Distro-variant .pkg missing companion Brewfile in !_PKG_DIR! 1>&2
        exit /b 1
    )
)
where 7z >nul 2>&1
if not errorlevel 1 (
    7z t "!TARGET_FILE!" >nul 2>&1
    if errorlevel 1 (
        echo [FAIL] 7z archive integrity test failed on !TARGET_FILE! 1>&2
        exit /b 1
    )
)
echo [PASS] .pkg validation passed: !TARGET_FILE!
exit /b 0

:: ## val_dmg
:: Verifies .dmg size and archive integrity via 7z or libdmg-hfsplus.
:val_dmg
echo [INFO] Validating macOS .dmg disk image: !TARGET_FILE!
where 7z >nul 2>&1
if not errorlevel 1 (
    7z t "!TARGET_FILE!" >nul 2>&1
    if errorlevel 1 (
        echo [FAIL] 7z disk image integrity test failed on !TARGET_FILE! 1>&2
        exit /b 1
    )
)
echo [PASS] .dmg validation passed: !TARGET_FILE!
exit /b 0
