@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for sysctl implementing the Version Manager Contract.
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
if "!LIBSCRIPT_GLOBAL_INSTALL_METHOD!"=="" set "LIBSCRIPT_GLOBAL_INSTALL_METHOD="
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="
if "!SYSCTL_CONF_NAME!"=="" set "SYSCTL_CONF_NAME="
if "!SYSCTL_DOWNLOAD_URL!"=="" set "SYSCTL_DOWNLOAD_URL="
if "!SYSCTL_PARAMS!"=="" set "SYSCTL_PARAMS="
if "!SYSCTL_RELEASES_URL!"=="" set "SYSCTL_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%SYSCTL_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"=="" (
        set "SYSCTL_INSTALL_METHOD=%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"
    ) else (
        set "SYSCTL_INSTALL_METHOD=libscript_native"
    )
)
if "%ACTION%"=="" set "ACTION=install"
if "%SYSCTL_VERSION%"=="" set "SYSCTL_VERSION=latest"

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
goto :action_other

REM ## action_ls
REM Lists locally installed versions of sysctl.
:action_ls
if "%SYSCTL_INSTALL_METHOD%"=="libscript_native" (
    if exist "%LIBSCRIPT_HOME%\sysctl" dir /b "%LIBSCRIPT_HOME%\sysctl"
) else (
    where sysctl >nul 2>&1 && sysctl --version
)
exit /b 0

REM ## action_ls_remote
REM Queries available remote versions of sysctl.
:action_ls_remote
set "RELEASES_URL=%SYSCTL_RELEASES_URL%"
if "!RELEASES_URL!"=="" set "RELEASES_URL=https://gitlab.com/procps-ng/procps/-/tags"
echo [ls-remote] Fetching available sysctl versions from !RELEASES_URL!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "!RELEASES_URL!"
exit /b 0

REM ## action_use
REM Activates a specific installed version of sysctl and updates alias junctions.
:action_use
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\sysctl\!EXACT_VERSION!"
if not exist "!TARGET_DIR!" (
    echo Version !EXACT_VERSION! not installed. Installing...
    set "ACTION=install"
    set "STACK="
    call "!THIS_FILE!"
)
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "sysctl" "%SYSCTL_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "sysctl" "default" "!EXACT_VERSION!"
exit /b 0

REM ## action_download
REM Downloads the sysctl release artifact to the local cache directory.
:action_download
call :resolve_version
set "URL=%SYSCTL_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://gitlab.com/procps-ng/procps/-/archive/v{VERSION}/procps-v{VERSION}.tar.gz"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
set "DL_DIR=!DL_DIR!\sysctl"
if not exist "!DL_DIR!" mkdir "!DL_DIR!"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
echo [download] Pre-downloading sysctl %SYSCTL_VERSION% from !URL! to !DL_DIR!\!ARCHIVE_NAME!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!DL_DIR!\!ARCHIVE_NAME!"
exit /b !errorlevel!

REM ## action_install
REM Installs sysctl via from-source, system package manager, or libscript_native isolation.
:action_install
call :stage_sysctl_sysroot
if /i "%SYSCTL_INSTALL_METHOD%"=="from-source" (
    call :resolve_version
    set "TARGET_DIR=%LIBSCRIPT_HOME%\sysctl\!EXACT_VERSION!"
    set "SRC_URL=%SYSCTL_DOWNLOAD_URL%"
    if "!SRC_URL!"=="" set "SRC_URL=https://gitlab.com/procps-ng/procps/-/archive/v{VERSION}/procps-v{VERSION}.tar.gz"
    call set "SRC_URL=%%SRC_URL:{VERSION}=!EXACT_VERSION!%%"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\source_builder.cmd" :libscript_build_component_from_source "sysctl" "!EXACT_VERSION!" "sysctl" "c" "autotools" "!SRC_URL!"
    exit /b !errorlevel!
)
if "%SYSCTL_INSTALL_METHOD%"=="system" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends sysctl
    exit /b !errorlevel!
)
if /i "%SYSCTL_INSTALL_METHOD%"=="winget" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via winget sysctl
    exit /b !errorlevel!
)
if /i "%SYSCTL_INSTALL_METHOD%"=="choco" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via choco sysctl
    exit /b !errorlevel!
)
if /i "%SYSCTL_INSTALL_METHOD%"=="scoop" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via scoop sysctl
    exit /b !errorlevel!
)
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\sysctl\!EXACT_VERSION!"
set "_BIN_FOUND=0"
if exist "!TARGET_DIR!\bin\sysctl.exe" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\sysctl.cmd" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\sysctl.bat" set "_BIN_FOUND=1"
if "!_BIN_FOUND!"=="1" (
    if not "%FORCE_REINSTALL%"=="1" (
        echo [INFO] sysctl !EXACT_VERSION! is already installed at !TARGET_DIR!.
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "sysctl" "%SYSCTL_VERSION%" "!EXACT_VERSION!"
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "sysctl" "default" "!EXACT_VERSION!"
        exit /b 0
    )
)
set "URL=%SYSCTL_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://gitlab.com/procps-ng/procps/-/archive/v{VERSION}/procps-v{VERSION}.tar.gz"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
if "!URL!"=="" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends sysctl
    exit /b !errorlevel!
)
if not exist "!TARGET_DIR!\bin" mkdir "!TARGET_DIR!\bin"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
set "CACHED_DL=!DL_DIR!\sysctl\!ARCHIVE_NAME!"
if exist "!CACHED_DL!" (
    echo [install] Using cached archive !CACHED_DL!...
    set "TMP_FILE=!CACHED_DL!"
) else (
    set "TMP_FILE=!_LS_TMP!\sysctl-!RANDOM!.archive"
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
            if exist "%%~fD\bin\sysctl.exe" set "_DO_FLAT=1"
            if exist "%%~fD\bin\sysctl.bat" set "_DO_FLAT=1"
            if exist "%%~fD\bin\sysctl.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\sysctl.exe" set "_DO_FLAT=1"
            if exist "%%~fD\sysctl.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\sysctl.bat" set "_DO_FLAT=1"
            if "!_DO_FLAT!"=="1" (
                move /y "%%~fD" "!TARGET_DIR!_flat" >nul
                xcopy /E /I /Y "!TARGET_DIR!_flat\*" "!TARGET_DIR!" >nul
                if exist "!TARGET_DIR!_flat" rmdir /s /q "!TARGET_DIR!_flat" >nul 2>&1
            )
        )
    )
    if not exist "!TARGET_DIR!\bin\sysctl.exe" (
        if exist "!TARGET_DIR!\sysctl.exe" (
            copy /y "!TARGET_DIR!\sysctl.exe" "!TARGET_DIR!\bin\sysctl.exe" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\sysctl.cmd" (
        if exist "!TARGET_DIR!\sysctl.cmd" (
            copy /y "!TARGET_DIR!\sysctl.cmd" "!TARGET_DIR!\bin\sysctl.cmd" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\sysctl.bat" (
        if exist "!TARGET_DIR!\sysctl.bat" (
            copy /y "!TARGET_DIR!\sysctl.bat" "!TARGET_DIR!\bin\sysctl.bat" >nul
        )
    )
) else (
    copy /y "!TMP_FILE!" "!TARGET_DIR!\bin\sysctl.exe" >nul
)
if not "!TMP_FILE!"=="!CACHED_DL!" del /f /q "!TMP_FILE!" 2>nul
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "sysctl" "%SYSCTL_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "sysctl" "default" "!EXACT_VERSION!"
exit /b 0

REM ## resolve_version
REM Resolves latest or lts version alias into EXACT_VERSION.
:resolve_version
if /i "%SYSCTL_VERSION%"=="latest" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%SYSCTL_VERSION%"=="lts" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%SYSCTL_VERSION%"=="stable" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
set "EXACT_VERSION=%SYSCTL_VERSION%"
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
if "!EXACT_VERSION!"=="" set "EXACT_VERSION=4.0.5"
exit /b 0

REM ## stage_sysctl_sysroot
REM Renders declarative kernel parameters into LIBSCRIPT_TARGET_SYSROOT\etc\sysctl.d.
:stage_sysctl_sysroot
if "%LIBSCRIPT_TARGET_SYSROOT%"=="" exit /b 0
set "_CONF_NAME=%SYSCTL_CONF_NAME%"
if "!_CONF_NAME!"=="" set "_CONF_NAME=99-libscript.conf"
set "_PARAMS=%SYSCTL_PARAMS%"
if "!_PARAMS!"=="" set "_PARAMS=net.ipv4.ip_forward=1"
if not exist "%LIBSCRIPT_TARGET_SYSROOT%\etc\sysctl.d" mkdir "%LIBSCRIPT_TARGET_SYSROOT%\etc\sysctl.d"
if not exist "%LIBSCRIPT_TARGET_SYSROOT%\var\lib\libscript\stamps" mkdir "%LIBSCRIPT_TARGET_SYSROOT%\var\lib\libscript\stamps"
> "%LIBSCRIPT_TARGET_SYSROOT%\etc\sysctl.d\!_CONF_NAME!" echo # Managed by LibScript base-system/sysctl
for %%P in ("!_PARAMS:,=" "!") do (
    >> "%LIBSCRIPT_TARGET_SYSROOT%\etc\sysctl.d\!_CONF_NAME!" echo %%~P
)
> "%LIBSCRIPT_TARGET_SYSROOT%\var\lib\libscript\stamps\.stamp.sysctl" echo staged
exit /b 0

REM ## action_other
REM Delegates service and lifecycle actions to setup_base.cmd.
:action_other
call "%LIBSCRIPT_ROOT_DIR%\engine\common\setup_base.cmd" :libscript_handle_generic_action "sysctl" "%ACTION%" "%SYSCTL_VERSION%" "%SYSCTL_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\sysctl\%SYSCTL_VERSION%\bin\sysctl.exe" "%LIBSCRIPT_HOME%\sysctl\%SYSCTL_VERSION%"
exit /b !errorlevel!
