@echo off
REM # _pack_archive.cmd
REM
REM ## Overview
REM Unified low-level Linux binary archive assembler on Windows compiling a staged FHS root
REM directory, hooks, and metadata into spec-compliant `.deb`, `.rpm`, or `.apk` packages via
REM LibScript's zero-dependency ISO C11 cross-OS packers (`ls-deb-pack.exe`, `ls-rpm-pack.exe`, `ls-apk-pack.exe`).
REM
REM ## Usage
REM call synthesis\linux\_pack_archive.cmd --format <deb|rpm|apk> --out <file> --name <pkg> --version <ver> --root-dir <dir> [OPTIONS]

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "FMT="
set "OUT_PATH="
set "PKG_NAME=libscript-pkg"
set "RAW_VER=1.0.0"
set "PKG_REL=1"
set "ARCH_IN=x86_64"
set "SUMMARY=LibScript Synthesized Package"
set "MAINTAINER=LibScript Packager <libscript@local>"
set "LICENSE_STR=MIT"
set "URL_STR=https://github.com/SamuelMarks/libscript"
set "DEPENDS_STR="
set "PROVIDES_STR="
set "RECOMMENDS_STR="
set "CONFLICTS_STR="
set "ROOT_DIR="
set "HOOKS_DIR="
set "DEBCONF_DIR="
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :run_pack
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI options for _pack_archive.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_N=%~2"
set "_SHIFT=1"
call :parse_one_arg
if "!_SHOW_HELP!"=="1" exit /b 0
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## parse_one_arg
REM Evaluates a single CLI token (_A and optional _N) and sets _SHIFT accordingly.
:parse_one_arg
if not defined _A exit /b 0
if /i "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /i "!_A!"=="--format" ( set "FMT=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--out" ( set "OUT_PATH=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--output" ( set "OUT_PATH=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--name" ( set "PKG_NAME=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--version" ( set "RAW_VER=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--release" ( set "PKG_REL=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--arch" ( set "ARCH_IN=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--summary" ( set "SUMMARY=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--maintainer" ( set "MAINTAINER=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--license" ( set "LICENSE_STR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--url" ( set "URL_STR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--depends" ( set "DEPENDS_STR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--provides" ( set "PROVIDES_STR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--recommends" ( set "RECOMMENDS_STR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--conflicts" ( set "CONFLICTS_STR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--root-dir" ( set "ROOT_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--hooks-dir" ( set "HOOKS_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--debconf-dir" ( set "DEBCONF_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /i "!_A!"=="--force-cross" exit /b 0
exit /b 0

REM ## show_help
REM Prints usage instructions for _pack_archive.cmd.
:show_help
echo Usage: %~nx0 --format ^<deb^|rpm^|apk^> --out ^<file^> --name ^<pkg^> --version ^<ver^> --root-dir ^<dir^>
exit /b 0

REM ## run_pack
REM Dispatches to DEB, RPM, or APK binary assembly via C11 packers and gzip/tar.
:run_pack
if "!FMT!"=="" ( echo [ERROR] --format is required. 1>&2 & exit /b 1 )
if "!OUT_PATH!"=="" ( echo [ERROR] --out is required. 1>&2 & exit /b 1 )
if "!ROOT_DIR!"=="" ( echo [ERROR] --root-dir is required. 1>&2 & exit /b 1 )

for /f "usebackq delims=" %%B in (`call "!SCRIPT_DIR!\ensure_packers.cmd"`) do set "PACKER_BIN=%%B"
set "DEB_PACK=!PACKER_BIN!\ls-deb-pack.exe"
set "RPM_PACK=!PACKER_BIN!\ls-rpm-pack.exe"
set "APK_PACK=!PACKER_BIN!\ls-apk-pack.exe"

for %%O in ("!OUT_PATH!") do if not exist "%%~dpO" mkdir "%%~dpO"
set "WORK_TMP=!_LS_TMP!\ls_pack_!FMT!_!RANDOM!_!RANDOM!"
if not exist "!WORK_TMP!" mkdir "!WORK_TMP!"

set "CLEAN_VER=1.0.0"
if defined RAW_VER set "CLEAN_VER=!RAW_VER:-=.!"
if /i "!FMT!"=="deb" (
    call :pack_deb
    exit /b !ERRORLEVEL!
)
if /i "!FMT!"=="rpm" (
    call :pack_rpm
    exit /b !ERRORLEVEL!
)
if /i "!FMT!"=="apk" (
    call :pack_apk
    exit /b !ERRORLEVEL!
)
rmdir /s /q "!WORK_TMP!" 2>nul
echo [ERROR] Unsupported format: !FMT! 1>&2
exit /b 1

REM ## pack_deb
REM Builds a Debian 2.0 ar binary archive on Windows.
:pack_deb
set "DEB_ARCH=amd64"
if /i "!ARCH_IN!"=="all" set "DEB_ARCH=all"
if /i "!ARCH_IN!"=="noarch" set "DEB_ARCH=all"
if /i "!ARCH_IN!"=="arm64" set "DEB_ARCH=arm64"
if /i "!ARCH_IN!"=="aarch64" set "DEB_ARCH=arm64"

if not exist "!WORK_TMP!\control" mkdir "!WORK_TMP!\control"
(
    echo Package: !PKG_NAME!
    echo Version: !CLEAN_VER!-!PKG_REL!
    echo Section: admin
    echo Priority: optional
    echo Architecture: !DEB_ARCH!
    if not "!DEPENDS_STR!"=="" echo Depends: !DEPENDS_STR!
    if not "!RECOMMENDS_STR!"=="" echo Recommends: !RECOMMENDS_STR!
    if not "!PROVIDES_STR!"=="" echo Provides: !PROVIDES_STR!
    if not "!CONFLICTS_STR!"=="" echo Conflicts: !CONFLICTS_STR!
    echo Maintainer: !MAINTAINER!
    echo Homepage: !URL_STR!
    echo Description: !SUMMARY!
) > "!WORK_TMP!\control\control"

if not "!HOOKS_DIR!"=="" if exist "!HOOKS_DIR!" (
    for %%H in (preinst postinst prerm postrm) do (
        if exist "!HOOKS_DIR!\%%H" copy /Y "!HOOKS_DIR!\%%H" "!WORK_TMP!\control\%%H" >nul
    )
)
if not "!DEBCONF_DIR!"=="" if exist "!DEBCONF_DIR!" (
    for %%D in (config templates) do (
        if exist "!DEBCONF_DIR!\%%D" copy /Y "!DEBCONF_DIR!\%%D" "!WORK_TMP!\control\%%D" >nul
    )
)

echo 2.0> "!WORK_TMP!\debian-binary"
"!APK_PACK!" --make-tar "!WORK_TMP!\control" "!WORK_TMP!\control.tar"
gzip -9 -n -c "!WORK_TMP!\control.tar" > "!WORK_TMP!\control.tar.gz"
"!APK_PACK!" --make-tar "!ROOT_DIR!" "!WORK_TMP!\data.tar"
gzip -9 -n -c "!WORK_TMP!\data.tar" > "!WORK_TMP!\data.tar.gz"
"!DEB_PACK!" --pack "!OUT_PATH!" "!WORK_TMP!\debian-binary" "!WORK_TMP!\control.tar.gz" "!WORK_TMP!\data.tar.gz"
set "_RC=!ERRORLEVEL!"
rmdir /s /q "!WORK_TMP!" 2>nul
exit /b !_RC!

REM ## pack_rpm
REM Builds an RPM v4 binary archive on Windows.
:pack_rpm
set "RPM_ARCH=x86_64"
if /i "!ARCH_IN!"=="all" set "RPM_ARCH=noarch"
if /i "!ARCH_IN!"=="noarch" set "RPM_ARCH=noarch"
if /i "!ARCH_IN!"=="arm64" set "RPM_ARCH=aarch64"
if /i "!ARCH_IN!"=="aarch64" set "RPM_ARCH=aarch64"

"!RPM_PACK!" --make-cpio "!ROOT_DIR!" "!WORK_TMP!\payload.cpio"
gzip -9 -n -c "!WORK_TMP!\payload.cpio" > "!WORK_TMP!\payload.cpio.gz"
echo(!SUMMARY!> "!WORK_TMP!\desc.txt"
type nul > "!WORK_TMP!\requires.kv"
if not "!DEPENDS_STR!"=="" (
    for %%T in (!DEPENDS_STR:,^= !) do echo %%T^|^|>> "!WORK_TMP!\requires.kv"
)
(
    echo NAME=!PKG_NAME!
    echo VERSION=!CLEAN_VER!
    echo RELEASE=!PKG_REL!
    echo SUMMARY=!SUMMARY!
    echo LICENSE=!LICENSE_STR!
    echo URL=!URL_STR!
    echo ARCH=!RPM_ARCH!
    echo DESCRIPTION_FILE=!WORK_TMP!\desc.txt
    echo REQUIRES_FILE=!WORK_TMP!\requires.kv
    if not "!HOOKS_DIR!"=="" (
        if exist "!HOOKS_DIR!\preinst" echo PREIN_FILE=!HOOKS_DIR!\preinst
        if exist "!HOOKS_DIR!\postinst" echo POSTIN_FILE=!HOOKS_DIR!\postinst
        if exist "!HOOKS_DIR!\prerm" echo PREUN_FILE=!HOOKS_DIR!\prerm
        if exist "!HOOKS_DIR!\postrm" echo POSTUN_FILE=!HOOKS_DIR!\postrm
    )
) > "!WORK_TMP!\manifest.kv"
"!RPM_PACK!" --pack "!OUT_PATH!" "!WORK_TMP!\manifest.kv" "!ROOT_DIR!" "!WORK_TMP!\payload.cpio.gz"
set "_RC=!ERRORLEVEL!"
rmdir /s /q "!WORK_TMP!" 2>nul
exit /b !_RC!

REM ## pack_apk
REM Builds a multi-stream Alpine APKv2 binary archive on Windows.
:pack_apk
set "APK_ARCH=x86_64"
if /i "!ARCH_IN!"=="all" set "APK_ARCH=noarch"
if /i "!ARCH_IN!"=="noarch" set "APK_ARCH=noarch"
if /i "!ARCH_IN!"=="arm64" set "APK_ARCH=aarch64"
if /i "!ARCH_IN!"=="aarch64" set "APK_ARCH=aarch64"

if not exist "!WORK_TMP!\apk_ctrl" mkdir "!WORK_TMP!\apk_ctrl"
"!APK_PACK!" --make-tar "!ROOT_DIR!" "!WORK_TMP!\data.tar"
gzip -9 -n -c "!WORK_TMP!\data.tar" > "!WORK_TMP!\data.tar.gz"
for /f "usebackq delims=" %%H in (`""!APK_PACK!" --sha256 "!WORK_TMP!\data.tar.gz""`) do set "DATA_HASH=%%H"

if not "!HOOKS_DIR!"=="" if exist "!HOOKS_DIR!" (
    if exist "!HOOKS_DIR!\preinst" copy /Y "!HOOKS_DIR!\preinst" "!WORK_TMP!\apk_ctrl\.pre-install" >nul
    if exist "!HOOKS_DIR!\postinst" copy /Y "!HOOKS_DIR!\postinst" "!WORK_TMP!\apk_ctrl\.post-install" >nul
    if exist "!HOOKS_DIR!\prerm" copy /Y "!HOOKS_DIR!\prerm" "!WORK_TMP!\apk_ctrl\.pre-deinstall" >nul
    if exist "!HOOKS_DIR!\postrm" copy /Y "!HOOKS_DIR!\postrm" "!WORK_TMP!\apk_ctrl\.post-deinstall" >nul
)

(
    echo # Generated by LibScript APKv2 Builder
    echo pkgname = !PKG_NAME!
    echo pkgver = !CLEAN_VER!-r!PKG_REL!
    echo pkgdesc = !SUMMARY!
    echo url = !URL_STR!
    echo builddate = 1700000000
    echo packager = !MAINTAINER!
    echo size = 4096
    echo arch = !APK_ARCH!
    echo license = !LICENSE_STR!
    if not "!DEPENDS_STR!"=="" (
        for %%T in (!DEPENDS_STR:,^= !) do echo depend = %%T
    )
    echo datahash = !DATA_HASH!
) > "!WORK_TMP!\apk_ctrl\.PKGINFO"

"!APK_PACK!" --make-tar "!WORK_TMP!\apk_ctrl" "!WORK_TMP!\control.tar" --no-eof
gzip -9 -n -c "!WORK_TMP!\control.tar" > "!WORK_TMP!\control.tar.gz"
"!APK_PACK!" --concat "!OUT_PATH!" "!WORK_TMP!\control.tar.gz" "!WORK_TMP!\data.tar.gz"
set "_RC=!ERRORLEVEL!"
rmdir /s /q "!WORK_TMP!" 2>nul
exit /b !_RC!
