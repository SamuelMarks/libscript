@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for gcc-torture implementing the Version Manager Contract.
REM
REM ## Usage
REM Managed by libscript. Provides download, install, ls, ls-remote, use capabilities.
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
if "!DOWNLOAD_DIR!"=="" set "DOWNLOAD_DIR="
if "!FORCE_REINSTALL!"=="" set "FORCE_REINSTALL="
if "!GCC_TORTURE_DOWNLOAD_URL!"=="" set "GCC_TORTURE_DOWNLOAD_URL="
if "!GCC_TORTURE_RELEASES_URL!"=="" set "GCC_TORTURE_RELEASES_URL="
if "!LIBSCRIPT_GLOBAL_INSTALL_METHOD!"=="" set "LIBSCRIPT_GLOBAL_INSTALL_METHOD="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%GCC_TORTURE_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"=="" (
        set "GCC_TORTURE_INSTALL_METHOD=%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"
    ) else (
        set "GCC_TORTURE_INSTALL_METHOD=libscript_native"
    )
)
if "%ACTION%"=="" set "ACTION=install"
if "%GCC_TORTURE_VERSION%"=="" set "GCC_TORTURE_VERSION=14.2.0"

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
goto :action_other

REM ## action_ls
REM Lists locally installed versions of gcc-torture.
:action_ls
if "%GCC_TORTURE_INSTALL_METHOD%"=="libscript_native" (
    if exist "%LIBSCRIPT_HOME%\gcc-torture" dir /b "%LIBSCRIPT_HOME%\gcc-torture"
) else (
    where gcc-torture-list >nul 2>&1 && gcc-torture-list --version
)
exit /b 0

REM ## action_ls_remote
REM Queries available remote versions of gcc-torture.
:action_ls_remote
set "RELEASES_URL=%GCC_TORTURE_RELEASES_URL%"
if "!RELEASES_URL!"=="" set "RELEASES_URL=https://example.com/releases"
echo [ls-remote] Fetching available gcc-torture versions from !RELEASES_URL!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "!RELEASES_URL!"
exit /b 0

REM ## action_use
REM Activates a specific installed version of gcc-torture and updates alias junctions.
:action_use
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\gcc-torture\!EXACT_VERSION!"
if not exist "!TARGET_DIR!" (
    echo Version !EXACT_VERSION! not installed. Installing...
    set "ACTION=install"
    set "STACK="
    call "!THIS_FILE!"
)
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "gcc-torture" "%GCC_TORTURE_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "gcc-torture" "default" "!EXACT_VERSION!"
exit /b 0

REM ## action_download
REM Downloads the gcc-torture release artifact to the local cache directory.
:action_download
call :resolve_version
set "URL=%GCC_TORTURE_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://ftp.gnu.org/gnu/gcc/gcc-{VERSION}/gcc-{VERSION}.tar.xz"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
set "DL_DIR=!DL_DIR!\gcc-torture"
if not exist "!DL_DIR!" mkdir "!DL_DIR!"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
echo [download] Pre-downloading gcc-torture %GCC_TORTURE_VERSION% from !URL! to !DL_DIR!\!ARCHIVE_NAME!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!DL_DIR!\!ARCHIVE_NAME!"
exit /b !errorlevel!

REM ## action_install
REM Installs gcc-torture via from-source, system package manager, or libscript_native isolation.
:action_install
if /i "%GCC_TORTURE_INSTALL_METHOD%"=="from-source" (
    call :resolve_version
    set "TARGET_DIR=%LIBSCRIPT_HOME%\gcc-torture\!EXACT_VERSION!"
    set "SRC_URL=%GCC_TORTURE_DOWNLOAD_URL%"
    if "!SRC_URL!"=="" set "SRC_URL=https://ftp.gnu.org/gnu/gcc/gcc-{VERSION}/gcc-{VERSION}.tar.xz"
    call set "SRC_URL=%%SRC_URL:{VERSION}=!EXACT_VERSION!%%"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\source_builder.cmd" :libscript_build_component_from_source "gcc-torture" "!EXACT_VERSION!" "gcc-torture-list" "c" "autotools" "!SRC_URL!"
    exit /b !errorlevel!
)
if "%GCC_TORTURE_INSTALL_METHOD%"=="system" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends gcc-torture
    exit /b !errorlevel!
)
if /i "%GCC_TORTURE_INSTALL_METHOD%"=="winget" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via winget gcc-torture
    exit /b !errorlevel!
)
if /i "%GCC_TORTURE_INSTALL_METHOD%"=="choco" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via choco gcc-torture
    exit /b !errorlevel!
)
if /i "%GCC_TORTURE_INSTALL_METHOD%"=="scoop" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via scoop gcc-torture
    exit /b !errorlevel!
)
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\gcc-torture\!EXACT_VERSION!"
set "_BIN_FOUND=0"
if exist "!TARGET_DIR!\bin\gcc-torture-list.exe" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\gcc-torture-list.cmd" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\gcc-torture-list.bat" set "_BIN_FOUND=1"
if "!_BIN_FOUND!"=="1" (
    if not "%FORCE_REINSTALL%"=="1" (
        echo [INFO] gcc-torture !EXACT_VERSION! is already installed at !TARGET_DIR!.
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "gcc-torture" "%GCC_TORTURE_VERSION%" "!EXACT_VERSION!"
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "gcc-torture" "default" "!EXACT_VERSION!"
        exit /b 0
    )
)
set "URL=%GCC_TORTURE_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://ftp.gnu.org/gnu/gcc/gcc-{VERSION}/gcc-{VERSION}.tar.xz"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
if "!URL!"=="" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends gcc-torture
    exit /b !errorlevel!
)
if not exist "!TARGET_DIR!\bin" mkdir "!TARGET_DIR!\bin"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
set "CACHED_DL=!DL_DIR!\gcc-torture\!ARCHIVE_NAME!"
if exist "!CACHED_DL!" (
    echo [install] Using cached archive !CACHED_DL!...
    set "TMP_FILE=!CACHED_DL!"
) else (
    set "TMP_FILE=!_LS_TMP!\gcc-torture-!RANDOM!.archive"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!TMP_FILE!"
    if errorlevel 1 exit /b 1
)
set "_IS_ARCHIVE=0"
if /i "!URL:~-4!"==".zip" set "_IS_ARCHIVE=zip"
if /i "!URL:~-7!"==".tar.gz" set "_IS_ARCHIVE=tar"
if /i "!URL:~-4!"==".tgz" set "_IS_ARCHIVE=tar"
if /i "!URL:~-7!"==".tar.xz" set "_IS_ARCHIVE=tar"
if /i "!URL:~-4!"==".txz" set "_IS_ARCHIVE=tar"
if /i "!URL:~-8!"==".tar.bz2" set "_IS_ARCHIVE=tar"
if /i "!URL:~-5!"==".tbz2" set "_IS_ARCHIVE=tar"
if not "!_IS_ARCHIVE!"=="0" (
    if "!_IS_ARCHIVE!"=="zip" (
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_extract_archive "!TMP_FILE!" "!TARGET_DIR!"
    ) else (
        tar -xf "!TMP_FILE!" -C "!TARGET_DIR!" "--strip-components=1" 2>nul || tar -xf "!TMP_FILE!" -C "!TARGET_DIR!"
    )
    for /d %%D in ("!TARGET_DIR!\*") do (
        if /i not "%%~nxD"=="bin" (
            set "_DO_FLAT=0"
            if exist "%%~fD\bin\gcc-torture-list.exe" set "_DO_FLAT=1"
            if exist "%%~fD\bin\gcc-torture-list.bat" set "_DO_FLAT=1"
            if exist "%%~fD\bin\gcc-torture-list.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\gcc-torture-list.exe" set "_DO_FLAT=1"
            if exist "%%~fD\gcc-torture-list.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\gcc-torture-list.bat" set "_DO_FLAT=1"
            if "!_DO_FLAT!"=="1" (
                move /y "%%~fD" "!TARGET_DIR!_flat" >nul
                xcopy /E /I /Y "!TARGET_DIR!_flat\*" "!TARGET_DIR!" >nul
                if exist "!TARGET_DIR!_flat" rmdir /s /q "!TARGET_DIR!_flat" >nul 2>&1
            )
        )
    )
    if not exist "!TARGET_DIR!\bin\gcc-torture-list.exe" (
        if exist "!TARGET_DIR!\gcc-torture-list.exe" (
            copy /y "!TARGET_DIR!\gcc-torture-list.exe" "!TARGET_DIR!\bin\gcc-torture-list.exe" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\gcc-torture-list.cmd" (
        if exist "!TARGET_DIR!\gcc-torture-list.cmd" (
            copy /y "!TARGET_DIR!\gcc-torture-list.cmd" "!TARGET_DIR!\bin\gcc-torture-list.cmd" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\gcc-torture-list.bat" (
        if exist "!TARGET_DIR!\gcc-torture-list.bat" (
            copy /y "!TARGET_DIR!\gcc-torture-list.bat" "!TARGET_DIR!\bin\gcc-torture-list.bat" >nul
        )
    )
) else (
    copy /y "!TMP_FILE!" "!TARGET_DIR!\bin\gcc-torture-list.exe" >nul
)
if not "!TMP_FILE!"=="!CACHED_DL!" del /f /q "!TMP_FILE!" 2>nul
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "gcc-torture" "%GCC_TORTURE_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "gcc-torture" "default" "!EXACT_VERSION!"
exit /b 0

REM ## resolve_version
REM Resolves latest or lts version alias into EXACT_VERSION.
:resolve_version
if /i "%GCC_TORTURE_VERSION%"=="latest" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%GCC_TORTURE_VERSION%"=="lts" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%GCC_TORTURE_VERSION%"=="stable" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
set "EXACT_VERSION=%GCC_TORTURE_VERSION%"
exit /b 0

REM ## resolve_remote_gh_tag
REM Queries GitHub Releases API for the latest tag with offline fallback.
:resolve_remote_gh_tag
set "EXACT_VERSION="
if not "" == "" (
    for /f "delims=" %%T in ('call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_resolve_github_tag "https://api.github.com/repos//releases/latest"') do (
        set "EXACT_VERSION=%%T"
    )
)
if not "v" == "" (
    if not "!EXACT_VERSION!"=="" set "EXACT_VERSION=!EXACT_VERSION:v=!"
)
if "!EXACT_VERSION!"=="" set "EXACT_VERSION=1.0.0"
exit /b 0

REM ## action_other
REM Delegates service and lifecycle actions to setup_base.cmd.
:action_other
call "%LIBSCRIPT_ROOT_DIR%\engine\common\setup_base.cmd" :libscript_handle_generic_action "gcc-torture" "%ACTION%" "%GCC_TORTURE_VERSION%" "%GCC_TORTURE_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\gcc-torture\%GCC_TORTURE_VERSION%\bin\gcc-torture-list.exe" "%LIBSCRIPT_HOME%\gcc-torture\%GCC_TORTURE_VERSION%"
exit /b !errorlevel!
