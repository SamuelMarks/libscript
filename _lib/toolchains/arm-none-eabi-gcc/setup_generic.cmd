@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for arm-none-eabi-gcc implementing the Version Manager Contract.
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
if "!ARM_NONE_EABI_GCC_DOWNLOAD_URL!"=="" set "ARM_NONE_EABI_GCC_DOWNLOAD_URL="
if "!ARM_NONE_EABI_GCC_RELEASES_URL!"=="" set "ARM_NONE_EABI_GCC_RELEASES_URL="
if "!DOWNLOAD_DIR!"=="" set "DOWNLOAD_DIR="
if "!FORCE_REINSTALL!"=="" set "FORCE_REINSTALL="
if "!LIBSCRIPT_GLOBAL_INSTALL_METHOD!"=="" set "LIBSCRIPT_GLOBAL_INSTALL_METHOD="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%ARM_NONE_EABI_GCC_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"=="" (
        set "ARM_NONE_EABI_GCC_INSTALL_METHOD=%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"
    ) else (
        set "ARM_NONE_EABI_GCC_INSTALL_METHOD=system"
    )
)
if "%ACTION%"=="" set "ACTION=install"
if "%ARM_NONE_EABI_GCC_VERSION%"=="" set "ARM_NONE_EABI_GCC_VERSION=13.3.1"

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
goto :action_other

REM ## action_ls
REM Lists locally installed versions of arm-none-eabi-gcc.
:action_ls
if "%ARM_NONE_EABI_GCC_INSTALL_METHOD%"=="libscript_native" (
    if exist "%LIBSCRIPT_HOME%\arm-none-eabi-gcc" dir /b "%LIBSCRIPT_HOME%\arm-none-eabi-gcc"
) else (
    where arm-none-eabi-gcc >nul 2>&1 && arm-none-eabi-gcc --version
)
exit /b 0

REM ## action_ls_remote
REM Queries available remote versions of arm-none-eabi-gcc.
:action_ls_remote
set "RELEASES_URL=%ARM_NONE_EABI_GCC_RELEASES_URL%"
if "!RELEASES_URL!"=="" set "RELEASES_URL=https://example.com/releases"
echo [ls-remote] Fetching available arm-none-eabi-gcc versions from !RELEASES_URL!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "!RELEASES_URL!"
exit /b 0

REM ## action_use
REM Activates a specific installed version of arm-none-eabi-gcc and updates alias junctions.
:action_use
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\arm-none-eabi-gcc\!EXACT_VERSION!"
if not exist "!TARGET_DIR!" (
    echo Version !EXACT_VERSION! not installed. Installing...
    set "ACTION=install"
    set "STACK="
    call "!THIS_FILE!"
)
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "arm-none-eabi-gcc" "%ARM_NONE_EABI_GCC_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "arm-none-eabi-gcc" "default" "!EXACT_VERSION!"
exit /b 0

REM ## action_download
REM Downloads the arm-none-eabi-gcc release artifact to the local cache directory.
:action_download
call :resolve_version
set "URL=%ARM_NONE_EABI_GCC_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://developer.arm.com/-/media/Files/downloads/gnu/13.3.rel1/binrel/arm-gnu-toolchain-13.3.rel1-mingw-w64-i686-arm-none-eabi.zip"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
set "DL_DIR=!DL_DIR!\arm-none-eabi-gcc"
if not exist "!DL_DIR!" mkdir "!DL_DIR!"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
echo [download] Pre-downloading arm-none-eabi-gcc %ARM_NONE_EABI_GCC_VERSION% from !URL! to !DL_DIR!\!ARCHIVE_NAME!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!DL_DIR!\!ARCHIVE_NAME!"
exit /b !errorlevel!

REM ## action_install
REM Installs arm-none-eabi-gcc via from-source, system package manager, or libscript_native isolation.
:action_install
if /i "%ARM_NONE_EABI_GCC_INSTALL_METHOD%"=="from-source" (
    call :resolve_version
    set "TARGET_DIR=%LIBSCRIPT_HOME%\arm-none-eabi-gcc\!EXACT_VERSION!"
    set "SRC_URL=%ARM_NONE_EABI_GCC_DOWNLOAD_URL%"
    if "!SRC_URL!"=="" set "SRC_URL=https://developer.arm.com/-/media/Files/downloads/gnu/13.3.rel1/binrel/arm-gnu-toolchain-13.3.rel1-x86_64-arm-none-eabi.tar.xz"
    call set "SRC_URL=%%SRC_URL:{VERSION}=!EXACT_VERSION!%%"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\source_builder.cmd" :libscript_build_component_from_source "arm-none-eabi-gcc" "!EXACT_VERSION!" "arm-none-eabi-gcc" "c" "autotools" "!SRC_URL!"
    exit /b !errorlevel!
)
if "%ARM_NONE_EABI_GCC_INSTALL_METHOD%"=="system" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends arm-none-eabi-gcc
    exit /b !errorlevel!
)
if /i "%ARM_NONE_EABI_GCC_INSTALL_METHOD%"=="winget" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via winget arm-none-eabi-gcc
    exit /b !errorlevel!
)
if /i "%ARM_NONE_EABI_GCC_INSTALL_METHOD%"=="choco" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via choco arm-none-eabi-gcc
    exit /b !errorlevel!
)
if /i "%ARM_NONE_EABI_GCC_INSTALL_METHOD%"=="scoop" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via scoop arm-none-eabi-gcc
    exit /b !errorlevel!
)
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\arm-none-eabi-gcc\!EXACT_VERSION!"
set "_BIN_FOUND=0"
if exist "!TARGET_DIR!\bin\arm-none-eabi-gcc.exe" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\arm-none-eabi-gcc.cmd" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\arm-none-eabi-gcc.bat" set "_BIN_FOUND=1"
if "!_BIN_FOUND!"=="1" (
    if not "%FORCE_REINSTALL%"=="1" (
        echo [INFO] arm-none-eabi-gcc !EXACT_VERSION! is already installed at !TARGET_DIR!.
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "arm-none-eabi-gcc" "%ARM_NONE_EABI_GCC_VERSION%" "!EXACT_VERSION!"
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "arm-none-eabi-gcc" "default" "!EXACT_VERSION!"
        exit /b 0
    )
)
set "URL=%ARM_NONE_EABI_GCC_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://developer.arm.com/-/media/Files/downloads/gnu/13.3.rel1/binrel/arm-gnu-toolchain-13.3.rel1-mingw-w64-i686-arm-none-eabi.zip"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
if "!URL!"=="" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends arm-none-eabi-gcc
    exit /b !errorlevel!
)
if not exist "!TARGET_DIR!\bin" mkdir "!TARGET_DIR!\bin"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
set "CACHED_DL=!DL_DIR!\arm-none-eabi-gcc\!ARCHIVE_NAME!"
if exist "!CACHED_DL!" (
    echo [install] Using cached archive !CACHED_DL!...
    set "TMP_FILE=!CACHED_DL!"
) else (
    set "TMP_FILE=!_LS_TMP!\arm-none-eabi-gcc-!RANDOM!.archive"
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
            if exist "%%~fD\bin\arm-none-eabi-gcc.exe" set "_DO_FLAT=1"
            if exist "%%~fD\bin\arm-none-eabi-gcc.bat" set "_DO_FLAT=1"
            if exist "%%~fD\bin\arm-none-eabi-gcc.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\arm-none-eabi-gcc.exe" set "_DO_FLAT=1"
            if exist "%%~fD\arm-none-eabi-gcc.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\arm-none-eabi-gcc.bat" set "_DO_FLAT=1"
            if "!_DO_FLAT!"=="1" (
                move /y "%%~fD" "!TARGET_DIR!_flat" >nul
                xcopy /E /I /Y "!TARGET_DIR!_flat\*" "!TARGET_DIR!" >nul
                if exist "!TARGET_DIR!_flat" rmdir /s /q "!TARGET_DIR!_flat" >nul 2>&1
            )
        )
    )
    if not exist "!TARGET_DIR!\bin\arm-none-eabi-gcc.exe" (
        if exist "!TARGET_DIR!\arm-none-eabi-gcc.exe" (
            copy /y "!TARGET_DIR!\arm-none-eabi-gcc.exe" "!TARGET_DIR!\bin\arm-none-eabi-gcc.exe" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\arm-none-eabi-gcc.cmd" (
        if exist "!TARGET_DIR!\arm-none-eabi-gcc.cmd" (
            copy /y "!TARGET_DIR!\arm-none-eabi-gcc.cmd" "!TARGET_DIR!\bin\arm-none-eabi-gcc.cmd" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\arm-none-eabi-gcc.bat" (
        if exist "!TARGET_DIR!\arm-none-eabi-gcc.bat" (
            copy /y "!TARGET_DIR!\arm-none-eabi-gcc.bat" "!TARGET_DIR!\bin\arm-none-eabi-gcc.bat" >nul
        )
    )
) else (
    copy /y "!TMP_FILE!" "!TARGET_DIR!\bin\arm-none-eabi-gcc.exe" >nul
)
if not "!TMP_FILE!"=="!CACHED_DL!" del /f /q "!TMP_FILE!" 2>nul
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "arm-none-eabi-gcc" "%ARM_NONE_EABI_GCC_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "arm-none-eabi-gcc" "default" "!EXACT_VERSION!"
exit /b 0

REM ## resolve_version
REM Resolves latest or lts version alias into EXACT_VERSION.
:resolve_version
if /i "%ARM_NONE_EABI_GCC_VERSION%"=="latest" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%ARM_NONE_EABI_GCC_VERSION%"=="lts" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%ARM_NONE_EABI_GCC_VERSION%"=="stable" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
set "EXACT_VERSION=%ARM_NONE_EABI_GCC_VERSION%"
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
call "%LIBSCRIPT_ROOT_DIR%\engine\common\setup_base.cmd" :libscript_handle_generic_action "arm-none-eabi-gcc" "%ACTION%" "%ARM_NONE_EABI_GCC_VERSION%" "%ARM_NONE_EABI_GCC_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\arm-none-eabi-gcc\%ARM_NONE_EABI_GCC_VERSION%\bin\arm-none-eabi-gcc.exe" "%LIBSCRIPT_HOME%\arm-none-eabi-gcc\%ARM_NONE_EABI_GCC_VERSION%"
exit /b !errorlevel!
