@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for step-ca implementing the Version Manager Contract.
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
if "!STEP_CA_DOWNLOAD_URL!"=="" set "STEP_CA_DOWNLOAD_URL="
if "!STEP_CA_RELEASES_URL!"=="" set "STEP_CA_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%STEP_CA_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"=="" (
        set "STEP_CA_INSTALL_METHOD=%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"
    ) else (
        set "STEP_CA_INSTALL_METHOD=libscript_native"
    )
)
if "%ACTION%"=="" set "ACTION=install"
if "%STEP_CA_VERSION%"=="" set "STEP_CA_VERSION=latest"

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
goto :action_other

REM ## action_ls
REM Lists locally installed versions of step-ca.
:action_ls
if "%STEP_CA_INSTALL_METHOD%"=="libscript_native" (
    if exist "%LIBSCRIPT_HOME%\step-ca" dir /b "%LIBSCRIPT_HOME%\step-ca"
) else (
    where step-ca >nul 2>&1 && step-ca --version
)
exit /b 0

REM ## action_ls_remote
REM Queries available remote versions of step-ca.
:action_ls_remote
set "RELEASES_URL=%STEP_CA_RELEASES_URL%"
if "!RELEASES_URL!"=="" set "RELEASES_URL=https://api.github.com/repos/smallstep/certificates/releases/latest"
echo [ls-remote] Fetching available step-ca versions from !RELEASES_URL!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "!RELEASES_URL!"
exit /b 0

REM ## action_use
REM Activates a specific installed version of step-ca and updates alias junctions.
:action_use
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\step-ca\!EXACT_VERSION!"
if not exist "!TARGET_DIR!" (
    echo Version !EXACT_VERSION! not installed. Installing...
    set "ACTION=install"
    set "STACK="
    call "!THIS_FILE!"
)
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "step-ca" "%STEP_CA_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "step-ca" "default" "!EXACT_VERSION!"
exit /b 0

REM ## action_download
REM Downloads the step-ca release artifact to the local cache directory.
:action_download
call :resolve_version
set "URL=%STEP_CA_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://github.com/smallstep/certificates/releases/download/v{VERSION}/step-ca_windows_{VERSION}_amd64.zip"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
set "DL_DIR=!DL_DIR!\step-ca"
if not exist "!DL_DIR!" mkdir "!DL_DIR!"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
echo [download] Pre-downloading step-ca %STEP_CA_VERSION% from !URL! to !DL_DIR!\!ARCHIVE_NAME!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!DL_DIR!\!ARCHIVE_NAME!"
exit /b !errorlevel!

REM ## action_install
REM Installs step-ca via from-source, system package manager, or libscript_native isolation.
:action_install
if /i "%STEP_CA_INSTALL_METHOD%"=="from-source" (
    call :resolve_version
    set "TARGET_DIR=%LIBSCRIPT_HOME%\step-ca\!EXACT_VERSION!"
    set "SRC_URL=%STEP_CA_DOWNLOAD_URL%"
    if "!SRC_URL!"=="" set "SRC_URL=https://github.com/smallstep/certificates/archive/refs/tags/v{VERSION}.tar.gz"
    call set "SRC_URL=%%SRC_URL:{VERSION}=!EXACT_VERSION!%%"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\source_builder.cmd" :libscript_build_component_from_source "step-ca" "!EXACT_VERSION!" "step-ca" "go" "go" "!SRC_URL!"
    exit /b !errorlevel!
)
if "%STEP_CA_INSTALL_METHOD%"=="system" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends step-ca
    exit /b !errorlevel!
)
if /i "%STEP_CA_INSTALL_METHOD%"=="winget" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via winget step-ca
    exit /b !errorlevel!
)
if /i "%STEP_CA_INSTALL_METHOD%"=="choco" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via choco step-ca
    exit /b !errorlevel!
)
if /i "%STEP_CA_INSTALL_METHOD%"=="scoop" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via scoop step-ca
    exit /b !errorlevel!
)
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\step-ca\!EXACT_VERSION!"
set "_BIN_FOUND=0"
if exist "!TARGET_DIR!\bin\step-ca.exe" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\step-ca.cmd" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\step-ca.bat" set "_BIN_FOUND=1"
if "!_BIN_FOUND!"=="1" (
    if not "%FORCE_REINSTALL%"=="1" (
        echo [INFO] step-ca !EXACT_VERSION! is already installed at !TARGET_DIR!.
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "step-ca" "%STEP_CA_VERSION%" "!EXACT_VERSION!"
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "step-ca" "default" "!EXACT_VERSION!"
        exit /b 0
    )
)
set "URL=%STEP_CA_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://github.com/smallstep/certificates/releases/download/v{VERSION}/step-ca_windows_{VERSION}_amd64.zip"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
if "!URL!"=="" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends step-ca
    exit /b !errorlevel!
)
if not exist "!TARGET_DIR!\bin" mkdir "!TARGET_DIR!\bin"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
set "CACHED_DL=!DL_DIR!\step-ca\!ARCHIVE_NAME!"
if exist "!CACHED_DL!" (
    echo [install] Using cached archive !CACHED_DL!...
    set "TMP_FILE=!CACHED_DL!"
) else (
    set "TMP_FILE=!_LS_TMP!\step-ca-!RANDOM!.archive"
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
            if exist "%%~fD\bin\step-ca.exe" set "_DO_FLAT=1"
            if exist "%%~fD\bin\step-ca.bat" set "_DO_FLAT=1"
            if exist "%%~fD\bin\step-ca.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\step-ca.exe" set "_DO_FLAT=1"
            if exist "%%~fD\step-ca.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\step-ca.bat" set "_DO_FLAT=1"
            if "!_DO_FLAT!"=="1" (
                move /y "%%~fD" "!TARGET_DIR!_flat" >nul
                xcopy /E /I /Y "!TARGET_DIR!_flat\*" "!TARGET_DIR!" >nul
                if exist "!TARGET_DIR!_flat" rmdir /s /q "!TARGET_DIR!_flat" >nul 2>&1
            )
        )
    )
    if not exist "!TARGET_DIR!\bin\step-ca.exe" (
        if exist "!TARGET_DIR!\step-ca.exe" (
            copy /y "!TARGET_DIR!\step-ca.exe" "!TARGET_DIR!\bin\step-ca.exe" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\step-ca.cmd" (
        if exist "!TARGET_DIR!\step-ca.cmd" (
            copy /y "!TARGET_DIR!\step-ca.cmd" "!TARGET_DIR!\bin\step-ca.cmd" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\step-ca.bat" (
        if exist "!TARGET_DIR!\step-ca.bat" (
            copy /y "!TARGET_DIR!\step-ca.bat" "!TARGET_DIR!\bin\step-ca.bat" >nul
        )
    )
) else (
    copy /y "!TMP_FILE!" "!TARGET_DIR!\bin\step-ca.exe" >nul
)
if not "!TMP_FILE!"=="!CACHED_DL!" del /f /q "!TMP_FILE!" 2>nul
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "step-ca" "%STEP_CA_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "step-ca" "default" "!EXACT_VERSION!"
exit /b 0

REM ## resolve_version
REM Resolves latest or lts version alias into EXACT_VERSION.
:resolve_version
if /i "%STEP_CA_VERSION%"=="latest" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%STEP_CA_VERSION%"=="lts" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%STEP_CA_VERSION%"=="stable" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
set "EXACT_VERSION=%STEP_CA_VERSION%"
exit /b 0

REM ## resolve_remote_gh_tag
REM Queries GitHub Releases API for the latest tag with offline fallback.
:resolve_remote_gh_tag
set "EXACT_VERSION="
if not "smallstep/certificates" == "" (
    for /f "delims=" %%T in ('call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_resolve_github_tag "https://api.github.com/repos/smallstep/certificates/releases/latest"') do (
        set "EXACT_VERSION=%%T"
    )
)
if not "v" == "" (
    if not "!EXACT_VERSION!"=="" set "EXACT_VERSION=!EXACT_VERSION:v=!"
)
if "!EXACT_VERSION!"=="" set "EXACT_VERSION=0.27.5"
exit /b 0

REM ## action_other
REM Delegates service and lifecycle actions to setup_base.cmd.
:action_other
call "%LIBSCRIPT_ROOT_DIR%\engine\common\setup_base.cmd" :libscript_handle_generic_action "step-ca" "%ACTION%" "%STEP_CA_VERSION%" "%STEP_CA_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\step-ca\%STEP_CA_VERSION%\bin\step-ca.exe" "%LIBSCRIPT_HOME%\step-ca\%STEP_CA_VERSION%"
exit /b !errorlevel!
