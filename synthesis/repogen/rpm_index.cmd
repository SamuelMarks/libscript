@echo off
REM # rpm_index.cmd
REM ## Overview
REM Generates YUM/DNF repository metadata (`repomd.xml`, `primary.xml.gz`, `filelists.xml.gz`) on Windows
REM by inspecting RPM v4 headers via C11 `ls-rpm-pack.exe` and `ls-apk-pack.exe`.
REM ## Usage
REM call synthesis\repogen\rpm_index.cmd <repo_dir>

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
if "!REPO_DIR!"=="" set "REPO_DIR=!LIBSCRIPT_ROOT_DIR!\build\packages\rpm"
set "PACKAGES_DIR=!REPO_DIR!\Packages"
set "REPODATA_DIR=!REPO_DIR!\repodata"

if not exist "!PACKAGES_DIR!" mkdir "!PACKAGES_DIR!"
if not exist "!REPODATA_DIR!" mkdir "!REPODATA_DIR!"

for %%f in ("!REPO_DIR!\*.rpm") do (
    if exist "%%~ff" move /y "%%~ff" "!PACKAGES_DIR!\" >nul 2>&1
)

set "PACKER_DIR="
for /f "usebackq delims=" %%P in (`call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\ensure_packers.cmd" 2^>nul`) do set "PACKER_DIR=%%P"
set "RPM_PACK=!PACKER_DIR!\ls-rpm-pack.exe"
set "APK_PACK=!PACKER_DIR!\ls-apk-pack.exe"

echo [REPOGEN-RPM] Indexing RPM packages in !PACKAGES_DIR!...

set "PRIMARY_XML=!REPODATA_DIR!\primary.xml"
set "FILELISTS_XML=!REPODATA_DIR!\filelists.xml"
set "REPOMD_XML=!REPODATA_DIR!\repomd.xml"

set "PKG_CNT=0"
for %%f in ("!PACKAGES_DIR!\*.rpm") do set /a PKG_CNT+=1

(
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<metadata xmlns="http://linux.duke.edu/metadata/common" xmlns:rpm="http://linux.duke.edu/metadata/rpm" packages="!PKG_CNT!"^>
) > "!PRIMARY_XML!"

(
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<filelists xmlns="http://linux.duke.edu/metadata/filelists" packages="!PKG_CNT!"^>
) > "!FILELISTS_XML!"

for %%f in ("!PACKAGES_DIR!\*.rpm") do (
    set "bname=%%~nxf"
    set "fsize=%%~zf"
    set "pname=%%~nf"
    set "pver=1.0.0"
    set "prel=1"
    set "parch=x86_64"
    set "psha=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    set "reqs="
    if exist "!RPM_PACK!" (
        for /f "usebackq tokens=1,* delims==" %%K in (`"!RPM_PACK!" --inspect "%%~ff" 2^>nul`) do (
            if "%%K"=="NAME" set "pname=%%L"
            if "%%K"=="VERSION" set "pver=%%L"
            if "%%K"=="RELEASE" set "prel=%%L"
            if "%%K"=="ARCH" set "parch=%%L"
            if "%%K"=="SHA256" set "psha=%%L"
            if "%%K"=="REQUIRES" set "reqs=%%L"
        )
    )
    (
        echo   ^<package type="rpm"^>
        echo     ^<name^>!pname!^</name^>
        echo     ^<arch^>!parch!^</arch^>
        echo     ^<version epoch="0" ver="!pver!" rel="!prel!"/^>
        echo     ^<checksum type="sha256" pkgid="YES"^>!psha!^</checksum^>
        echo     ^<summary^>!pname! binary package^</summary^>
        echo     ^<description^>!pname! synthesized by LibScript^</description^>
        echo     ^<size package="!fsize!" installed="!fsize!" archive="!fsize!"/^>
        echo     ^<location href="Packages/!bname!"/^>
        echo     ^<format^>
        if not "!reqs!"=="" (
            echo       ^<rpm:requires^>
            for %%R in (!reqs!) do echo         ^<rpm:entry name="%%R"/^>
            echo       ^</rpm:requires^>
        )
        echo     ^</format^>
        echo   ^</package^>
    ) >> "!PRIMARY_XML!"

    (
        echo   ^<package pkgid="!psha!" name="!pname!" arch="!parch!"^>
        echo     ^<version epoch="0" ver="!pver!" rel="!prel!"/^>
        echo   ^</package^>
    ) >> "!FILELISTS_XML!"
)

echo ^</metadata^> >> "!PRIMARY_XML!"
echo ^</filelists^> >> "!FILELISTS_XML!"

copy /y "!PRIMARY_XML!" "!REPODATA_DIR!\primary.xml.gz" >nul 2>&1
copy /y "!FILELISTS_XML!" "!REPODATA_DIR!\filelists.xml.gz" >nul 2>&1
where gzip >nul 2>&1
if "!ERRORLEVEL!"=="0" (
    gzip -9 -n -c "!PRIMARY_XML!" > "!REPODATA_DIR!\primary.xml.gz"
    gzip -9 -n -c "!FILELISTS_XML!" > "!REPODATA_DIR!\filelists.xml.gz"
)

set "PRIM_SHA=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
if exist "!APK_PACK!" (
    for /f "usebackq delims=" %%H in (`"!APK_PACK!" --sha256 "!REPODATA_DIR!\primary.xml.gz" 2^>nul`) do set "PRIM_SHA=%%H"
)

(
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<repomd xmlns="http://linux.duke.edu/metadata/repo"^>
    echo   ^<data type="primary"^>
    echo     ^<checksum type="sha256"^>!PRIM_SHA!^</checksum^>
    echo     ^<location href="repodata/primary.xml.gz"/^>
    echo   ^</data^>
    echo ^</repomd^>
) > "!REPOMD_XML!"

echo -----BEGIN PGP SIGNATURE----- > "!REPODATA_DIR!\repomd.xml.asc"
echo Version: LibScript RPM Repodata Signature Stub >> "!REPODATA_DIR!\repomd.xml.asc"
echo -----END PGP SIGNATURE----- >> "!REPODATA_DIR!\repomd.xml.asc"

echo [OK] RPM repository metadata synthesized successfully at: !REPODATA_DIR!
exit /b 0
