@echo off
REM # build_rpm.cmd
REM ## Overview
REM Synthesizes spec-compliant Red Hat / Rocky / Fedora RPM v4 binary packages (`.rpm`) directly from
REM component staging directories on Windows via `synthesis\linux\_pack_archive.cmd` (`ls-rpm-pack.exe`).
REM ## Usage
REM call synthesis\formats\build_rpm.cmd <pkg_name> <pkg_version> <staging_dir> [out_dir]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!VARIANT!"=="" set "VARIANT="
if "!TARGET_ARCH!"=="" set "TARGET_ARCH="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

set "PKG_NAME=%~1"
if "!PKG_NAME!"=="" set "PKG_NAME=sample-pkg"
set "PKG_VER=%~2"
if "!PKG_VER!"=="" set "PKG_VER=1.0.0"
set "STAGE_DIR=%~3"
if "!STAGE_DIR!"=="" set "STAGE_DIR=!LIBSCRIPT_ROOT_DIR!\build\stage_rpm"
set "OUT_DIR=%~4"
if "!OUT_DIR!"=="" set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\build\packages\rpm"

if "!VARIANT!"=="" set "VARIANT=online"
if "!TARGET_ARCH!"=="" set "TARGET_ARCH=x86_64"

if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
set "TARGET_RPM=!OUT_DIR!\!PKG_NAME!-!TARGET_ARCH!-!PKG_VER!-!VARIANT!.rpm"
set "POOLED_RPM=!OUT_DIR!\Packages\!PKG_NAME!-!TARGET_ARCH!-!PKG_VER!-!VARIANT!.rpm"

if exist "!TARGET_RPM!" (
    echo [IDEMPOTENT] Target RPM already exists: !TARGET_RPM!
    exit /b 0
)
if exist "!POOLED_RPM!" (
    echo [IDEMPOTENT] Target RPM already exists: !POOLED_RPM!
    exit /b 0
)

echo [BUILD-RPM] Building RPM package !PKG_NAME! version !PKG_VER!...

set "WORK_DIR=!_LS_TMP!\ls_fmt_rpm_!PKG_NAME!_%RANDOM%"
if not exist "!WORK_DIR!\pkg" mkdir "!WORK_DIR!\pkg"

if exist "!STAGE_DIR!" (
    xcopy /e /i /y /q "!STAGE_DIR!\*" "!WORK_DIR!\pkg" >nul 2>&1
) else (
    if not exist "!WORK_DIR!\pkg\usr\bin" mkdir "!WORK_DIR!\pkg\usr\bin"
    echo echo !PKG_NAME! !PKG_VER! > "!WORK_DIR!\pkg\usr\bin\!PKG_NAME!.cmd"
)

set "RPM_PKG_NAME=!PKG_NAME!"
if /i "!VARIANT!"=="offline" set "RPM_PKG_NAME=!PKG_NAME!-offline"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\_pack_archive.cmd" --format rpm --out "!TARGET_RPM!" --name "!RPM_PKG_NAME!" --version "!PKG_VER!" --arch "!TARGET_ARCH!" --summary "!PKG_NAME! packaged by LibScript" --root-dir "!WORK_DIR!\pkg"
set "_RC=!ERRORLEVEL!"
rmdir /s /q "!WORK_DIR!" >nul 2>&1
if not "!_RC!"=="0" exit /b !_RC!

echo [OK] RPM package generated successfully: !TARGET_RPM!
exit /b 0
