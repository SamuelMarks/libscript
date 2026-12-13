@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for freertos-plus-tcp implementing the Version Manager Contract.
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
if "!FREERTOS_PLUS_TCP_DOWNLOAD_URL!"=="" set "FREERTOS_PLUS_TCP_DOWNLOAD_URL="
if "!FREERTOS_PLUS_TCP_RELEASES_URL!"=="" set "FREERTOS_PLUS_TCP_RELEASES_URL="
if "!LIBSCRIPT_GLOBAL_INSTALL_METHOD!"=="" set "LIBSCRIPT_GLOBAL_INSTALL_METHOD="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%FREERTOS_PLUS_TCP_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"=="" (
        set "FREERTOS_PLUS_TCP_INSTALL_METHOD=%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"
    ) else (
        set "FREERTOS_PLUS_TCP_INSTALL_METHOD=libscript_native"
    )
)
if "%ACTION%"=="" set "ACTION=install"
if "%FREERTOS_PLUS_TCP_VERSION%"=="" set "FREERTOS_PLUS_TCP_VERSION=4.2.2"

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
goto :action_other

REM ## action_ls
REM Lists locally installed versions of freertos-plus-tcp.
:action_ls
if "%FREERTOS_PLUS_TCP_INSTALL_METHOD%"=="libscript_native" (
    if exist "%LIBSCRIPT_HOME%\freertos-plus-tcp" dir /b "%LIBSCRIPT_HOME%\freertos-plus-tcp"
) else (
    where freertos-plus-tcp-config >nul 2>&1 && freertos-plus-tcp-config --version
)
exit /b 0

REM ## action_ls_remote
REM Queries available remote versions of freertos-plus-tcp.
:action_ls_remote
set "RELEASES_URL=%FREERTOS_PLUS_TCP_RELEASES_URL%"
if "!RELEASES_URL!"=="" set "RELEASES_URL=https://api.github.com/repos/FreeRTOS/FreeRTOS-Plus-TCP/releases/latest"
echo [ls-remote] Fetching available freertos-plus-tcp versions from !RELEASES_URL!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "!RELEASES_URL!"
exit /b 0

REM ## action_use
REM Activates a specific installed version of freertos-plus-tcp and updates alias junctions.
:action_use
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\freertos-plus-tcp\!EXACT_VERSION!"
if not exist "!TARGET_DIR!" (
    echo Version !EXACT_VERSION! not installed. Installing...
    set "ACTION=install"
    set "STACK="
    call "!THIS_FILE!"
)
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "freertos-plus-tcp" "%FREERTOS_PLUS_TCP_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "freertos-plus-tcp" "default" "!EXACT_VERSION!"
exit /b 0

REM ## action_download
REM Downloads the freertos-plus-tcp release artifact to the local cache directory.
:action_download
call :resolve_version
set "URL=%FREERTOS_PLUS_TCP_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://github.com/FreeRTOS/FreeRTOS-Plus-TCP/archive/refs/tags/V4.2.2.zip"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
set "DL_DIR=!DL_DIR!\freertos-plus-tcp"
if not exist "!DL_DIR!" mkdir "!DL_DIR!"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
echo [download] Pre-downloading freertos-plus-tcp %FREERTOS_PLUS_TCP_VERSION% from !URL! to !DL_DIR!\!ARCHIVE_NAME!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!DL_DIR!\!ARCHIVE_NAME!"
exit /b !errorlevel!

REM ## action_install
REM Installs freertos-plus-tcp via from-source, system package manager, or libscript_native isolation.
:action_install
if /i "%FREERTOS_PLUS_TCP_INSTALL_METHOD%"=="from-source" (
    call :resolve_version
    set "TARGET_DIR=%LIBSCRIPT_HOME%\freertos-plus-tcp\!EXACT_VERSION!"
    set "SRC_URL=%FREERTOS_PLUS_TCP_DOWNLOAD_URL%"
    if "!SRC_URL!"=="" set "SRC_URL=https://github.com/FreeRTOS/FreeRTOS-Plus-TCP/archive/refs/tags/V4.2.2.tar.gz"
    call set "SRC_URL=%%SRC_URL:{VERSION}=!EXACT_VERSION!%%"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\source_builder.cmd" :libscript_build_component_from_source "freertos-plus-tcp" "!EXACT_VERSION!" "freertos-plus-tcp-config" "c" "autotools" "!SRC_URL!"
    exit /b !errorlevel!
)
if "%FREERTOS_PLUS_TCP_INSTALL_METHOD%"=="system" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends freertos-plus-tcp
    exit /b !errorlevel!
)
if /i "%FREERTOS_PLUS_TCP_INSTALL_METHOD%"=="winget" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via winget freertos-plus-tcp
    exit /b !errorlevel!
)
if /i "%FREERTOS_PLUS_TCP_INSTALL_METHOD%"=="choco" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via choco freertos-plus-tcp
    exit /b !errorlevel!
)
if /i "%FREERTOS_PLUS_TCP_INSTALL_METHOD%"=="scoop" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via scoop freertos-plus-tcp
    exit /b !errorlevel!
)
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\freertos-plus-tcp\!EXACT_VERSION!"
set "_BIN_FOUND=0"
if exist "!TARGET_DIR!\bin\freertos-plus-tcp-config.exe" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\freertos-plus-tcp-config.cmd" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\freertos-plus-tcp-config.bat" set "_BIN_FOUND=1"
if "!_BIN_FOUND!"=="1" (
    if not "%FORCE_REINSTALL%"=="1" (
        echo [INFO] freertos-plus-tcp !EXACT_VERSION! is already installed at !TARGET_DIR!.
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "freertos-plus-tcp" "%FREERTOS_PLUS_TCP_VERSION%" "!EXACT_VERSION!"
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "freertos-plus-tcp" "default" "!EXACT_VERSION!"
        exit /b 0
    )
)
set "URL=%FREERTOS_PLUS_TCP_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://github.com/FreeRTOS/FreeRTOS-Plus-TCP/archive/refs/tags/V4.2.2.zip"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
if "!URL!"=="" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends freertos-plus-tcp
    exit /b !errorlevel!
)
if not exist "!TARGET_DIR!\bin" mkdir "!TARGET_DIR!\bin"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
set "CACHED_DL=!DL_DIR!\freertos-plus-tcp\!ARCHIVE_NAME!"
if exist "!CACHED_DL!" (
    echo [install] Using cached archive !CACHED_DL!...
    set "TMP_FILE=!CACHED_DL!"
) else (
    set "TMP_FILE=!_LS_TMP!\freertos-plus-tcp-!RANDOM!.archive"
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
            if exist "%%~fD\bin\freertos-plus-tcp-config.exe" set "_DO_FLAT=1"
            if exist "%%~fD\bin\freertos-plus-tcp-config.bat" set "_DO_FLAT=1"
            if exist "%%~fD\bin\freertos-plus-tcp-config.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\freertos-plus-tcp-config.exe" set "_DO_FLAT=1"
            if exist "%%~fD\freertos-plus-tcp-config.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\freertos-plus-tcp-config.bat" set "_DO_FLAT=1"
            if "!_DO_FLAT!"=="1" (
                move /y "%%~fD" "!TARGET_DIR!_flat" >nul
                xcopy /E /I /Y "!TARGET_DIR!_flat\*" "!TARGET_DIR!" >nul
                if exist "!TARGET_DIR!_flat" rmdir /s /q "!TARGET_DIR!_flat" >nul 2>&1
            )
        )
    )
    if not exist "!TARGET_DIR!\bin\freertos-plus-tcp-config.exe" (
        if exist "!TARGET_DIR!\freertos-plus-tcp-config.exe" (
            copy /y "!TARGET_DIR!\freertos-plus-tcp-config.exe" "!TARGET_DIR!\bin\freertos-plus-tcp-config.exe" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\freertos-plus-tcp-config.cmd" (
        if exist "!TARGET_DIR!\freertos-plus-tcp-config.cmd" (
            copy /y "!TARGET_DIR!\freertos-plus-tcp-config.cmd" "!TARGET_DIR!\bin\freertos-plus-tcp-config.cmd" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\freertos-plus-tcp-config.bat" (
        if exist "!TARGET_DIR!\freertos-plus-tcp-config.bat" (
            copy /y "!TARGET_DIR!\freertos-plus-tcp-config.bat" "!TARGET_DIR!\bin\freertos-plus-tcp-config.bat" >nul
        )
    )
) else (
    copy /y "!TMP_FILE!" "!TARGET_DIR!\bin\freertos-plus-tcp-config.exe" >nul
)
if not "!TMP_FILE!"=="!CACHED_DL!" del /f /q "!TMP_FILE!" 2>nul
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "freertos-plus-tcp" "%FREERTOS_PLUS_TCP_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "freertos-plus-tcp" "default" "!EXACT_VERSION!"
exit /b 0

REM ## resolve_version
REM Resolves latest or lts version alias into EXACT_VERSION.
:resolve_version
if /i "%FREERTOS_PLUS_TCP_VERSION%"=="latest" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%FREERTOS_PLUS_TCP_VERSION%"=="lts" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%FREERTOS_PLUS_TCP_VERSION%"=="stable" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
set "EXACT_VERSION=%FREERTOS_PLUS_TCP_VERSION%"
exit /b 0

REM ## resolve_remote_gh_tag
REM Queries GitHub Releases API for the latest tag with offline fallback.
:resolve_remote_gh_tag
set "EXACT_VERSION="
if not "FreeRTOS/FreeRTOS-Plus-TCP" == "" (
    for /f "delims=" %%T in ('call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_resolve_github_tag "https://api.github.com/repos/FreeRTOS/FreeRTOS-Plus-TCP/releases/latest"') do (
        set "EXACT_VERSION=%%T"
    )
)
if not "V" == "" (
    if not "!EXACT_VERSION!"=="" set "EXACT_VERSION=!EXACT_VERSION:V=!"
)
if "!EXACT_VERSION!"=="" set "EXACT_VERSION=1.0.0"
exit /b 0

REM ## action_other
REM Delegates service and lifecycle actions to setup_base.cmd.
:action_other
call "%LIBSCRIPT_ROOT_DIR%\engine\common\setup_base.cmd" :libscript_handle_generic_action "freertos-plus-tcp" "%ACTION%" "%FREERTOS_PLUS_TCP_VERSION%" "%FREERTOS_PLUS_TCP_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\freertos-plus-tcp\%FREERTOS_PLUS_TCP_VERSION%\bin\freertos-plus-tcp-config.exe" "%LIBSCRIPT_HOME%\freertos-plus-tcp\%FREERTOS_PLUS_TCP_VERSION%"
exit /b !errorlevel!
