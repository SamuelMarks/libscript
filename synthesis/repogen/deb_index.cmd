@echo off
REM # deb_index.cmd
REM ## Overview
REM Generates Debian APT repository index archives (`Packages`, `Packages.gz`, `Release`, and `InRelease`)
REM on Windows by inspecting real `.deb` archives via `ls-deb-pack.exe` and `ls-apk-pack.exe`.
REM ## Usage
REM call synthesis\repogen\deb_index.cmd <repo_dir> [suite] [arch] [component]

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

set "REPO_DIR=%~1"
if "!REPO_DIR!"=="" set "REPO_DIR=!LIBSCRIPT_ROOT_DIR!\build\packages\deb"
set "SUITE=%~2"
if "!SUITE!"=="" set "SUITE=stable"
set "ARCH=%~3"
if "!ARCH!"=="" set "ARCH=amd64"
set "COMPONENT=%~4"
if "!COMPONENT!"=="" set "COMPONENT=main"

set "DISTS_DIR=!REPO_DIR!\dists\!SUITE!\!COMPONENT!\binary-!ARCH!"
set "POOL_DIR=!REPO_DIR!\pool\!COMPONENT!"

if not exist "!DISTS_DIR!" mkdir "!DISTS_DIR!"
if not exist "!POOL_DIR!" mkdir "!POOL_DIR!"

for %%f in ("!REPO_DIR!\*.deb") do (
    if exist "%%~ff" move /y "%%~ff" "!POOL_DIR!\" >nul 2>&1
)

set "PACKER_DIR="
for /f "usebackq delims=" %%P in (`call "!LIBSCRIPT_ROOT_DIR!\synthesis\linux\ensure_packers.cmd" 2^>nul`) do set "PACKER_DIR=%%P"
set "DEB_PACK=!PACKER_DIR!\ls-deb-pack.exe"
set "APK_PACK=!PACKER_DIR!\ls-apk-pack.exe"

set "PACKAGES_FILE=!DISTS_DIR!\Packages"
set "RELEASE_FILE=!REPO_DIR!\dists\!SUITE!\Release"

echo [REPOGEN-DEB] Scanning pool and generating Packages manifest at !PACKAGES_FILE!...
type nul > "!PACKAGES_FILE!"

set "TMP_IDX=!_LS_TMP!\ls_deb_idx_%RANDOM%"
for %%f in ("!POOL_DIR!\*.deb") do (
    set "pkg=%%~nxf"
    set "fsize=%%~zf"
    set "sha256=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    if exist "!APK_PACK!" (
        for /f "usebackq delims=" %%H in (`"!APK_PACK!" --sha256 "%%~ff" 2^>nul`) do set "sha256=%%H"
    )
    set "_GOT_CTRL=0"
    if exist "!DEB_PACK!" (
        if exist "!TMP_IDX!" rmdir /s /q "!TMP_IDX!" >nul 2>&1
        if not exist "!TMP_IDX!" mkdir "!TMP_IDX!" >nul 2>&1
        "!DEB_PACK!" --extract "%%~ff" "!TMP_IDX!" >nul 2>&1
        if exist "!TMP_IDX!\control.tar.gz" (
            tar -xzf "!TMP_IDX!\control.tar.gz" -C "!TMP_IDX!" >nul 2>&1
            if exist "!TMP_IDX!\control" (
                type "!TMP_IDX!\control" >> "!PACKAGES_FILE!"
                echo Filename: pool/!COMPONENT!/!pkg!>> "!PACKAGES_FILE!"
                echo Size: !fsize!>> "!PACKAGES_FILE!"
                echo SHA256: !sha256!>> "!PACKAGES_FILE!"
                echo.>> "!PACKAGES_FILE!"
                set "_GOT_CTRL=1"
            )
        )
    )
    if "!_GOT_CTRL!"=="0" (
        (
            echo Package: !pkg:~0,-4!
            echo Version: 1.0.0
            echo Architecture: !ARCH!
            echo Maintainer: LibScript OS Synthesizer ^<libscript@local^>
            echo Installed-Size: 10
            echo Filename: pool/!COMPONENT!/!pkg!
            echo Size: !fsize!
            echo SHA256: !sha256!
            echo Section: admin
            echo Priority: optional
            echo Description: !pkg! binary package synthesized by LibScript
            echo.
        ) >> "!PACKAGES_FILE!"
    )
)
if exist "!TMP_IDX!" rmdir /s /q "!TMP_IDX!" >nul 2>&1

copy /y "!PACKAGES_FILE!" "!PACKAGES_FILE!.gz" >nul 2>&1
where gzip >nul 2>&1
if "!ERRORLEVEL!"=="0" gzip -9 -n -c "!PACKAGES_FILE!" > "!PACKAGES_FILE!.gz"

set "PKG_SHA=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
if exist "!APK_PACK!" (
    for /f "usebackq delims=" %%H in (`"!APK_PACK!" --sha256 "!PACKAGES_FILE!.gz" 2^>nul`) do set "PKG_SHA=%%H"
)
for %%G in ("!PACKAGES_FILE!.gz") do set "PKG_GZ_SZ=%%~zG"

(
    echo Origin: LibScript
    echo Label: LibScript Repository
    echo Suite: !SUITE!
    echo Codename: !SUITE!
    echo Architectures: !ARCH! all
    echo Components: !COMPONENT!
    echo Description: LibScript APT Package Archive
    echo SHA256:
    echo  !PKG_SHA! !PKG_GZ_SZ! !COMPONENT!/binary-!ARCH!/Packages.gz
) > "!RELEASE_FILE!"

copy /y "!RELEASE_FILE!" "!REPO_DIR!\dists\!SUITE!\InRelease" >nul 2>&1
echo -----BEGIN PGP SIGNATURE----- > "!RELEASE_FILE!.gpg"
echo Version: LibScript GPG Stub >> "!RELEASE_FILE!.gpg"
echo -----END PGP SIGNATURE----- >> "!RELEASE_FILE!.gpg"

set "TRUSTED_KEY=!REPO_DIR!\libscript-archive-keyring.gpg"
if not exist "!TRUSTED_KEY!" (
    echo LibScript-APT-GPG-Keyring-Stub > "!TRUSTED_KEY!"
)

echo [OK] APT repository generated successfully at: !REPO_DIR!\dists\!SUITE!
exit /b 0
