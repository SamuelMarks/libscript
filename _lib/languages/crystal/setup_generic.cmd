@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for crystal implementing the Version Manager Contract.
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
if "!CRYSTAL_DOWNLOAD_URL!"=="" set "CRYSTAL_DOWNLOAD_URL="
if "!CRYSTAL_RELEASES_URL!"=="" set "CRYSTAL_RELEASES_URL="
if "!DOWNLOAD_DIR!"=="" set "DOWNLOAD_DIR="
if "!FORCE_REINSTALL!"=="" set "FORCE_REINSTALL="
if "!LIBSCRIPT_GLOBAL_INSTALL_METHOD!"=="" set "LIBSCRIPT_GLOBAL_INSTALL_METHOD="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%CRYSTAL_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"=="" (
        set "CRYSTAL_INSTALL_METHOD=%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"
    ) else (
        set "CRYSTAL_INSTALL_METHOD=libscript_native"
    )
)
if "%ACTION%"=="" set "ACTION=install"
if "%CRYSTAL_VERSION%"=="" set "CRYSTAL_VERSION=latest"

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
goto :action_other

REM ## action_ls
REM Lists locally installed versions of crystal.
:action_ls
if "%CRYSTAL_INSTALL_METHOD%"=="libscript_native" (
    if exist "%LIBSCRIPT_HOME%\crystal" dir /b "%LIBSCRIPT_HOME%\crystal"
) else (
    where crystal >nul 2>&1 && crystal --version
)
exit /b 0

REM ## action_ls_remote
REM Queries available remote versions of crystal.
:action_ls_remote
set "RELEASES_URL=%CRYSTAL_RELEASES_URL%"
if "!RELEASES_URL!"=="" set "RELEASES_URL=https://api.github.com/repos/crystal-lang/crystal/releases"
echo [ls-remote] Fetching available crystal versions from !RELEASES_URL!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "!RELEASES_URL!"
exit /b 0

REM ## action_use
REM Activates a specific installed version of crystal and updates alias junctions.
:action_use
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\crystal\!EXACT_VERSION!"
if not exist "!TARGET_DIR!" (
    echo Version !EXACT_VERSION! not installed. Installing...
    set "ACTION=install"
    set "STACK="
    call "!THIS_FILE!"
)
if exist "%LIBSCRIPT_HOME%\crystal\%CRYSTAL_VERSION%" rmdir "%LIBSCRIPT_HOME%\crystal\%CRYSTAL_VERSION%" 2>nul
mklink /J "%LIBSCRIPT_HOME%\crystal\%CRYSTAL_VERSION%" "!TARGET_DIR!" >nul
if exist "%LIBSCRIPT_HOME%\crystal\default" rmdir "%LIBSCRIPT_HOME%\crystal\default" 2>nul
mklink /J "%LIBSCRIPT_HOME%\crystal\default" "!TARGET_DIR!" >nul
exit /b 0

REM ## action_download
REM Downloads the crystal release artifact to the local cache directory.
:action_download
call :resolve_version
set "URL=%CRYSTAL_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://github.com/crystal-lang/crystal/releases/download/{VERSION}/crystal-{VERSION}-windows-x86_64-msvc-unsupported.zip"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
set "DL_DIR=!DL_DIR!\crystal"
if not exist "!DL_DIR!" mkdir "!DL_DIR!"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
echo [download] Pre-downloading crystal %CRYSTAL_VERSION% from !URL! to !DL_DIR!\!ARCHIVE_NAME!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!DL_DIR!\!ARCHIVE_NAME!"
exit /b !errorlevel!

REM ## action_install
REM Installs crystal via from-source, system package manager, or libscript_native isolation.
:action_install
if /i "%CRYSTAL_INSTALL_METHOD%"=="from-source" (
    call :resolve_version
    set "TARGET_DIR=%LIBSCRIPT_HOME%\crystal\!EXACT_VERSION!"
    set "SRC_URL=%CRYSTAL_DOWNLOAD_URL%"
    if "!SRC_URL!"=="" set "SRC_URL=https://github.com/crystal-lang/crystal/archive/refs/tags/{VERSION}.tar.gz"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\source_builder.cmd" :libscript_build_component_from_source "crystal" "!EXACT_VERSION!" "crystal" "c"
    exit /b !errorlevel!
)
if "%CRYSTAL_INSTALL_METHOD%"=="system" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends crystal
    exit /b !errorlevel!
)
if /i "%CRYSTAL_INSTALL_METHOD%"=="winget" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via winget crystal
    exit /b !errorlevel!
)
if /i "%CRYSTAL_INSTALL_METHOD%"=="choco" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via choco crystal
    exit /b !errorlevel!
)
if /i "%CRYSTAL_INSTALL_METHOD%"=="scoop" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via scoop crystal
    exit /b !errorlevel!
)
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\crystal\!EXACT_VERSION!"
set "_BIN_FOUND=0"
if exist "!TARGET_DIR!\bin\crystal.exe" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\crystal.cmd" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\crystal.bat" set "_BIN_FOUND=1"
if "!_BIN_FOUND!"=="1" (
    if not "%FORCE_REINSTALL%"=="1" (
        echo [INFO] crystal !EXACT_VERSION! is already installed at !TARGET_DIR!.
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "crystal" "%CRYSTAL_VERSION%" "!EXACT_VERSION!"
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "crystal" "default" "!EXACT_VERSION!"
        exit /b 0
    )
)
set "URL=%CRYSTAL_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://github.com/crystal-lang/crystal/releases/download/{VERSION}/crystal-{VERSION}-windows-x86_64-msvc-unsupported.zip"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
if "!URL!"=="" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends crystal
    exit /b !errorlevel!
)
if not exist "!TARGET_DIR!\bin" mkdir "!TARGET_DIR!\bin"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
set "CACHED_DL=!DL_DIR!\crystal\!ARCHIVE_NAME!"
if exist "!CACHED_DL!" (
    echo [install] Using cached archive !CACHED_DL!...
    set "TMP_FILE=!CACHED_DL!"
) else (
    set "TMP_FILE=!_LS_TMP!\crystal-!RANDOM!.archive"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!TMP_FILE!"
    if errorlevel 1 exit /b 1
)
if /i "!URL:~-4!"==".zip" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_extract_archive "!TMP_FILE!" "!TARGET_DIR!"
    for /d %%D in ("!TARGET_DIR!\*") do (
        if /i not "%%~nxD"=="bin" (
            set "_DO_FLAT=0"
            if exist "%%~fD\bin\crystal.exe" set "_DO_FLAT=1"
            if exist "%%~fD\bin\crystal.bat" set "_DO_FLAT=1"
            if exist "%%~fD\bin\crystal.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\crystal.exe" set "_DO_FLAT=1"
            if exist "%%~fD\crystal.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\crystal.bat" set "_DO_FLAT=1"
            if "!_DO_FLAT!"=="1" (
                move /y "%%~fD" "!TARGET_DIR!_flat" >nul
                xcopy /E /I /Y "!TARGET_DIR!_flat\*" "!TARGET_DIR!" >nul
                if exist "!TARGET_DIR!_flat" rmdir /s /q "!TARGET_DIR!_flat" >nul 2>&1
            )
        )
    )
    if not exist "!TARGET_DIR!\bin\crystal.exe" (
        if exist "!TARGET_DIR!\crystal.exe" (
            copy /y "!TARGET_DIR!\crystal.exe" "!TARGET_DIR!\bin\crystal.exe" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\crystal.cmd" (
        if exist "!TARGET_DIR!\crystal.cmd" (
            copy /y "!TARGET_DIR!\crystal.cmd" "!TARGET_DIR!\bin\crystal.cmd" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\crystal.bat" (
        if exist "!TARGET_DIR!\crystal.bat" (
            copy /y "!TARGET_DIR!\crystal.bat" "!TARGET_DIR!\bin\crystal.bat" >nul
        )
    )
) else (
    copy /y "!TMP_FILE!" "!TARGET_DIR!\bin\crystal.exe" >nul
)
if not "!TMP_FILE!"=="!CACHED_DL!" del /f /q "!TMP_FILE!" 2>nul
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "crystal" "%CRYSTAL_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "crystal" "default" "!EXACT_VERSION!"
exit /b 0

REM ## resolve_version
REM Resolves latest or lts version alias into EXACT_VERSION.
:resolve_version
if /i "%CRYSTAL_VERSION%"=="latest" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%CRYSTAL_VERSION%"=="lts" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%CRYSTAL_VERSION%"=="stable" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
set "EXACT_VERSION=%CRYSTAL_VERSION%"
exit /b 0

REM ## resolve_remote_gh_tag
REM Queries GitHub Releases API for the latest tag with offline fallback.
:resolve_remote_gh_tag
set "EXACT_VERSION="
if not "crystal-lang/crystal" == "" (
    for /f "delims=" %%T in ('call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_resolve_github_tag "https://api.github.com/repos/crystal-lang/crystal/releases/latest"') do (
        set "EXACT_VERSION=%%T"
    )
)
if not "" == "" (
    if not "!EXACT_VERSION!"=="" set "EXACT_VERSION=!EXACT_VERSION:=!"
)
if "!EXACT_VERSION!"=="" set "EXACT_VERSION=1.15.1"
exit /b 0

REM ## action_other
REM Delegates service and lifecycle actions to setup_base.cmd.
:action_other
call "%LIBSCRIPT_ROOT_DIR%\engine\common\setup_base.cmd" :libscript_handle_generic_action "crystal" "%ACTION%" "%CRYSTAL_VERSION%" "%CRYSTAL_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\crystal\%CRYSTAL_VERSION%\bin\crystal.exe" "%LIBSCRIPT_HOME%\crystal\%CRYSTAL_VERSION%"
exit /b !errorlevel!
