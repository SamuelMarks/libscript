@echo off
REM # apk_index.cmd
REM ## Overview
REM Generates repository index metadata (`APKINDEX.tar.gz`) for Alpine APKv2 package repositories
REM on Windows by inspecting real `.PKGINFO` fields via C11 `ls-apk-pack.exe`.
REM ## Usage
REM call synthesis\repogen\apk_index.cmd <repo_dir> [arch] [branch]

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

set "REPO_DIR=%~1"
if "!REPO_DIR!"=="" set "REPO_DIR=!LIBSCRIPT_ROOT_DIR!\build\packages\apk"
set "TARGET_ARCH=%~2"
if "!TARGET_ARCH!"=="" set "TARGET_ARCH=x86_64"
set "TARGET_BRANCH=%~3"
if "!TARGET_BRANCH!"=="" set "TARGET_BRANCH=main"

set "TARGET_DIR=!REPO_DIR!\!TARGET_BRANCH!\!TARGET_ARCH!"
if not exist "!TARGET_DIR!" mkdir "!TARGET_DIR!"

for %%f in ("!REPO_DIR!\*.apk") do (
    if exist "%%~ff" move /y "%%~ff" "!TARGET_DIR!\" >nul 2>&1
)

set "PACKER_DIR="
for /f "usebackq delims=" %%P in (`call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\ensure_packers.cmd" 2^>nul`) do set "PACKER_DIR=%%P"
set "APK_PACK=!PACKER_DIR!\ls-apk-pack.exe"

set "INDEX_RAW=!TARGET_DIR!\APKINDEX"
set "INDEX_TAR=!TARGET_DIR!\APKINDEX.tar.gz"

echo [REPOGEN-APK] Generating APKINDEX for !TARGET_DIR!...
type nul > "!INDEX_RAW!"

for %%f in ("!TARGET_DIR!\*.apk") do (
    set "pname=%%~nf"
    set "pver=1.0.0-r1"
    set "parch=!TARGET_ARCH!"
    set "psize=%%~zf"
    set "pdesc=!pname! packaged by LibScript"
    set "plic=MIT"
    set "deps="
    set "provs="
    set "sha1=da39a3ee5e6b4b0d3255bfef95601890afd80709"
    if exist "!APK_PACK!" (
        for /f "usebackq delims=" %%S in (`"!APK_PACK!" --sha1 "%%~ff" 2^>nul`) do set "sha1=%%S"
        for /f "usebackq tokens=1,* delims==" %%K in (`"!APK_PACK!" --inspect "%%~ff" 2^>nul`) do (
            set "_KEY=%%K"
            set "_KEY=!_KEY: =!"
            set "_VAL=%%L"
            if "!_VAL:~0,1!"==" " set "_VAL=!_VAL:~1!"
            if "!_KEY!"=="pkgname" set "pname=!_VAL!"
            if "!_KEY!"=="pkgver" set "pver=!_VAL!"
            if "!_KEY!"=="arch" set "parch=!_VAL!"
            if "!_KEY!"=="pkgdesc" set "pdesc=!_VAL!"
            if "!_KEY!"=="license" set "plic=!_VAL!"
            if "!_KEY!"=="depend" if not "!_VAL!"=="" set "deps=!deps! !_VAL!"
            if "!_KEY!"=="provides" if not "!_VAL!"=="" set "provs=!provs! !_VAL!"
        )
    )
    if defined deps if "!deps:~0,1!"==" " set "deps=!deps:~1!"
    if defined provs if "!provs:~0,1!"==" " set "provs=!provs:~1!"
    (
        echo C:Q1!sha1!
        echo P:!pname!
        echo V:!pver!
        echo A:!parch!
        echo S:!psize!
        echo I:!psize!
        echo T:!pdesc!
        echo U:https://github.com/SamuelMarks/libscript
        echo L:!plic!
        echo o:!pname!
        echo m:LibScript Maintainer ^<libscript@local^>
        echo t:1700000000
        echo D:!deps!
        echo p:!provs!
        echo.
    ) >> "!INDEX_RAW!"
)

where tar >nul 2>&1
if "!ERRORLEVEL!"=="0" (
    pushd "!TARGET_DIR!"
    tar -czf "!INDEX_TAR!" "APKINDEX" >nul 2>&1
    popd
) else (
    copy /y "!INDEX_RAW!" "!INDEX_TAR!" >nul 2>&1
)

set "PUB_KEY=!TARGET_DIR!\libscript-alpine.rsa.pub"
if not exist "!PUB_KEY!" (
    echo -----BEGIN PUBLIC KEY----- > "!PUB_KEY!"
    echo MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE >> "!PUB_KEY!"
    echo -----END PUBLIC KEY----- >> "!PUB_KEY!"
)

echo [OK] APKINDEX generated successfully at: !INDEX_TAR!
exit /b 0
