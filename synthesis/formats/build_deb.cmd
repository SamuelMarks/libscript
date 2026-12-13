@echo off
REM # build_deb.cmd
REM ## Overview
REM Synthesizes spec-compliant Debian 2.0 `ar` binary packages (`.deb`) directly from component staging
REM directories on Windows via `synthesis\linux\_pack_archive.cmd` (`ls-deb-pack.exe`).
REM ## Usage
REM call synthesis\formats\build_deb.cmd <pkg_name> <pkg_version> <staging_dir> [out_dir]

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
if "!STAGE_DIR!"=="" set "STAGE_DIR=!LIBSCRIPT_ROOT_DIR!\build\stage_deb"
set "OUT_DIR=%~4"
if "!OUT_DIR!"=="" set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\build\packages\deb"

if "!VARIANT!"=="" set "VARIANT=online"
if "!TARGET_ARCH!"=="" set "TARGET_ARCH=amd64"

if not exist "!OUT_DIR!" mkdir "!OUT_DIR!"
set "DEBIAN_PKG_NAME=!PKG_NAME!"
if /i "!VARIANT!"=="offline" set "DEBIAN_PKG_NAME=!PKG_NAME!-offline"
set "TARGET_DEB=!OUT_DIR!\!DEBIAN_PKG_NAME!_!PKG_VER!_!TARGET_ARCH!.deb"
set "POOLED_DEB=!OUT_DIR!\pool\main\!DEBIAN_PKG_NAME!_!PKG_VER!_!TARGET_ARCH!.deb"

if exist "!TARGET_DEB!" (
    echo [IDEMPOTENT] Target DEB already exists: !TARGET_DEB!
    exit /b 0
)
if exist "!POOLED_DEB!" (
    echo [IDEMPOTENT] Target DEB already exists: !POOLED_DEB!
    exit /b 0
)

echo [BUILD-DEB] Building Debian package !PKG_NAME! version !PKG_VER!...

set "WORK_DIR=!_LS_TMP!\ls_fmt_deb_!PKG_NAME!_%RANDOM%"
if not exist "!WORK_DIR!\data" mkdir "!WORK_DIR!\data"

if exist "!STAGE_DIR!" (
    xcopy /e /i /y /q "!STAGE_DIR!\*" "!WORK_DIR!\data" >nul 2>&1
) else (
    if not exist "!WORK_DIR!\data\usr\bin" mkdir "!WORK_DIR!\data\usr\bin"
    echo echo !PKG_NAME! !PKG_VER! > "!WORK_DIR!\data\usr\bin\!PKG_NAME!.cmd"
)

call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\_pack_archive.cmd" --format deb --out "!TARGET_DEB!" --name "!DEBIAN_PKG_NAME!" --version "!PKG_VER!" --arch "!TARGET_ARCH!" --summary "!PKG_NAME! synthesized by LibScript" --root-dir "!WORK_DIR!\data"
set "_RC=!ERRORLEVEL!"
rmdir /s /q "!WORK_DIR!" >nul 2>&1
if not "!_RC!"=="0" exit /b !_RC!

echo [OK] Debian package generated successfully: !TARGET_DEB!
exit /b 0
