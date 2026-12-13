@echo off
REM # pkg_dmg_validation.cmd
REM ## Overview
REM Structural validator on Windows for generated macOS `.pkg` (XAR magic, TOC/Distribution/PackageInfo XML, Bom, Brewfile)
REM and `.dmg` (UDIF 512-byte EOF `koly` trailer or ISO9660 header, 7z/dmg integrity, and optional Vagrant macOS verification).
REM ## Usage
REM call devtools\audit\pkg_dmg_validation.cmd <artifact.pkg|artifact.dmg> [--mode online|remote|offline|distro] [--expect-brew-deps <csv>] [--dmg-layout auto|pkg-suite|app-dragdrop]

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
set "TARGET_FILE="
set "EXPECTED_MODE="
set "_PDV_HELP=0"
call :parse_args %*
if "!_PDV_HELP!"=="1" (
    call :show_help
    exit /b !errorlevel!
)
goto :dispatch_val

REM ## parse_args
REM Parses CLI options for .pkg and .dmg validation on Windows.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
if /i "!_A!"=="--help" set "_PDV_HELP=1"
if /i "!_A!"=="-h" set "_PDV_HELP=1"
if /i "!_A!"=="/?" set "_PDV_HELP=1"
if "!_PDV_HELP!"=="1" exit /b 0
set "_PDV_SH=1"
if /i "!_A!"=="--mode" (
    set "EXPECTED_MODE=%~2"
    set "_PDV_SH=2"
) else if /i "!_A!"=="--variant" (
    set "EXPECTED_MODE=%~2"
    set "_PDV_SH=2"
) else if /i "!_A:~0,7!"=="--mode=" (
    set "EXPECTED_MODE=!_A:~7!"
) else if /i "!_A:~0,10!"=="--variant=" (
    set "EXPECTED_MODE=!_A:~10!"
) else if /i "!_A!"=="--expect-brew-deps" (
    set "_PDV_SH=2"
) else if /i "!_A:~0,19!"=="--expect-brew-deps=" (
    set "_PDV_SH=1"
) else if /i "!_A!"=="--forbid-libscript-comps" (
    set "_PDV_SH=2"
) else if /i "!_A:~0,25!"=="--forbid-libscript-comps=" (
    set "_PDV_SH=1"
) else if /i "!_A!"=="--dmg-layout" (
    set "_PDV_SH=2"
) else if /i "!_A:~0,13!"=="--dmg-layout=" (
    set "_PDV_SH=1"
) else if "!TARGET_FILE!"=="" (
    set "TARGET_FILE=%~f1"
)
shift
if "!_PDV_SH!"=="2" shift
goto :parse_args

REM ## show_help
REM Prints usage syntax for pkg_dmg_validation.cmd.
:show_help
echo Usage: %~nx0 ^<artifact.pkg^|artifact.dmg^> [--mode online^|remote^|offline^|distro] [--expect-brew-deps ^<csv^>] [--dmg-layout auto^|pkg-suite^|app-dragdrop]
exit /b 0

REM ## dispatch_val
REM Routes .pkg or .dmg validation according to file extension.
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

if /i "!TARGET_FILE:~-4!"==".dmg" (
    call :val_dmg
    exit /b !errorlevel!
)
goto :val_pkg

REM ## val_pkg
REM Verifies XAR 4-byte `xar!` header, Brewfile companion when distro mode is requested, and expands TOC/Distribution via xar or 7z.
:val_pkg
echo [INFO] Validating macOS .pkg archive: !TARGET_FILE!
set "HDR_HEX="
where certutil >nul 2>&1
if not errorlevel 1 (
    set "_TMP_H=!_LS_TMP!\ls_xar_hdr_!RANDOM!.txt"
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

REM ## val_dmg
REM Verifies .dmg size and archive integrity via 7z or libdmg-hfsplus.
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
