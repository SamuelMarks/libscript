@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for opensearch-dashboards implementing the Version Manager Contract.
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
if "!OPENSEARCH_DASHBOARDS_DOWNLOAD_URL!"=="" set "OPENSEARCH_DASHBOARDS_DOWNLOAD_URL="
if "!OPENSEARCH_DASHBOARDS_RELEASES_URL!"=="" set "OPENSEARCH_DASHBOARDS_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%OPENSEARCH_DASHBOARDS_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"=="" (
        set "OPENSEARCH_DASHBOARDS_INSTALL_METHOD=%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"
    ) else (
        set "OPENSEARCH_DASHBOARDS_INSTALL_METHOD=libscript_native"
    )
)
if "%ACTION%"=="" set "ACTION=install"
if "%OPENSEARCH_DASHBOARDS_VERSION%"=="" set "OPENSEARCH_DASHBOARDS_VERSION=latest"

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
goto :action_other

REM ## action_ls
REM Lists locally installed versions of opensearch-dashboards.
:action_ls
if "%OPENSEARCH_DASHBOARDS_INSTALL_METHOD%"=="libscript_native" (
    if exist "%LIBSCRIPT_HOME%\opensearch-dashboards" dir /b "%LIBSCRIPT_HOME%\opensearch-dashboards"
) else (
    where opensearch-dashboards >nul 2>&1 && opensearch-dashboards --version
)
exit /b 0

REM ## action_ls_remote
REM Queries available remote versions of opensearch-dashboards.
:action_ls_remote
set "RELEASES_URL=%OPENSEARCH_DASHBOARDS_RELEASES_URL%"
if "!RELEASES_URL!"=="" set "RELEASES_URL=https://api.github.com/repos/opensearch-project/OpenSearch-Dashboards/releases/latest"
echo [ls-remote] Fetching available opensearch-dashboards versions from !RELEASES_URL!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "!RELEASES_URL!"
exit /b 0

REM ## action_use
REM Activates a specific installed version of opensearch-dashboards and updates alias junctions.
:action_use
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\opensearch-dashboards\!EXACT_VERSION!"
if not exist "!TARGET_DIR!" (
    echo Version !EXACT_VERSION! not installed. Installing...
    set "ACTION=install"
    set "STACK="
    call "!THIS_FILE!"
)
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "opensearch-dashboards" "%OPENSEARCH_DASHBOARDS_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "opensearch-dashboards" "default" "!EXACT_VERSION!"
exit /b 0

REM ## action_download
REM Downloads the opensearch-dashboards release artifact to the local cache directory.
:action_download
call :resolve_version
set "URL=%OPENSEARCH_DASHBOARDS_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://artifacts.opensearch.org/releases/bundle/opensearch-dashboards/{VERSION}/opensearch-dashboards-{VERSION}-windows-x64.zip"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
set "DL_DIR=!DL_DIR!\opensearch-dashboards"
if not exist "!DL_DIR!" mkdir "!DL_DIR!"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
echo [download] Pre-downloading opensearch-dashboards %OPENSEARCH_DASHBOARDS_VERSION% from !URL! to !DL_DIR!\!ARCHIVE_NAME!...
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!DL_DIR!\!ARCHIVE_NAME!"
exit /b !errorlevel!

REM ## action_install
REM Installs opensearch-dashboards via from-source, system package manager, or libscript_native isolation.
:action_install
if /i "%OPENSEARCH_DASHBOARDS_INSTALL_METHOD%"=="from-source" (
    call :resolve_version
    set "TARGET_DIR=%LIBSCRIPT_HOME%\opensearch-dashboards\!EXACT_VERSION!"
    set "SRC_URL=%OPENSEARCH_DASHBOARDS_DOWNLOAD_URL%"
    if "!SRC_URL!"=="" set "SRC_URL=https://artifacts.opensearch.org/releases/bundle/opensearch-dashboards/{VERSION}/opensearch-dashboards-{VERSION}-linux-x64.tar.gz"
    call set "SRC_URL=%%SRC_URL:{VERSION}=!EXACT_VERSION!%%"
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\source_builder.cmd" :libscript_build_component_from_source "opensearch-dashboards" "!EXACT_VERSION!" "opensearch-dashboards" "nodejs" "npm" "!SRC_URL!"
    exit /b !errorlevel!
)
if "%OPENSEARCH_DASHBOARDS_INSTALL_METHOD%"=="system" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends opensearch-dashboards
    exit /b !errorlevel!
)
if /i "%OPENSEARCH_DASHBOARDS_INSTALL_METHOD%"=="winget" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via winget opensearch-dashboards
    exit /b !errorlevel!
)
if /i "%OPENSEARCH_DASHBOARDS_INSTALL_METHOD%"=="choco" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via choco opensearch-dashboards
    exit /b !errorlevel!
)
if /i "%OPENSEARCH_DASHBOARDS_INSTALL_METHOD%"=="scoop" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends_via scoop opensearch-dashboards
    exit /b !errorlevel!
)
call :resolve_version
set "TARGET_DIR=%LIBSCRIPT_HOME%\opensearch-dashboards\!EXACT_VERSION!"
set "_BIN_FOUND=0"
if exist "!TARGET_DIR!\bin\opensearch-dashboards.exe" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\opensearch-dashboards.cmd" set "_BIN_FOUND=1"
if exist "!TARGET_DIR!\bin\opensearch-dashboards.bat" set "_BIN_FOUND=1"
if "!_BIN_FOUND!"=="1" (
    if not "%FORCE_REINSTALL%"=="1" (
        echo [INFO] opensearch-dashboards !EXACT_VERSION! is already installed at !TARGET_DIR!.
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "opensearch-dashboards" "%OPENSEARCH_DASHBOARDS_VERSION%" "!EXACT_VERSION!"
        call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "opensearch-dashboards" "default" "!EXACT_VERSION!"
        exit /b 0
    )
)
set "URL=%OPENSEARCH_DASHBOARDS_DOWNLOAD_URL%"
if "!URL!"=="" set "URL=https://artifacts.opensearch.org/releases/bundle/opensearch-dashboards/{VERSION}/opensearch-dashboards-{VERSION}-windows-x64.zip"
call set "URL=%%URL:{VERSION}=!EXACT_VERSION!%%"
if "!URL!"=="" (
    call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_depends opensearch-dashboards
    exit /b !errorlevel!
)
if not exist "!TARGET_DIR!\bin" mkdir "!TARGET_DIR!\bin"
set "DL_DIR=%DOWNLOAD_DIR%"
if "!DL_DIR!"=="" set "DL_DIR=!_LS_TMP!\libscript_downloads"
for %%F in ("!URL!") do set "ARCHIVE_NAME=%%~nxF"
set "CACHED_DL=!DL_DIR!\opensearch-dashboards\!ARCHIVE_NAME!"
if exist "!CACHED_DL!" (
    echo [install] Using cached archive !CACHED_DL!...
    set "TMP_FILE=!CACHED_DL!"
) else (
    set "TMP_FILE=!_LS_TMP!\opensearch-dashboards-!RANDOM!.archive"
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
            if exist "%%~fD\bin\opensearch-dashboards.exe" set "_DO_FLAT=1"
            if exist "%%~fD\bin\opensearch-dashboards.bat" set "_DO_FLAT=1"
            if exist "%%~fD\bin\opensearch-dashboards.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\opensearch-dashboards.exe" set "_DO_FLAT=1"
            if exist "%%~fD\opensearch-dashboards.cmd" set "_DO_FLAT=1"
            if exist "%%~fD\opensearch-dashboards.bat" set "_DO_FLAT=1"
            if "!_DO_FLAT!"=="1" (
                move /y "%%~fD" "!TARGET_DIR!_flat" >nul
                xcopy /E /I /Y "!TARGET_DIR!_flat\*" "!TARGET_DIR!" >nul
                if exist "!TARGET_DIR!_flat" rmdir /s /q "!TARGET_DIR!_flat" >nul 2>&1
            )
        )
    )
    if not exist "!TARGET_DIR!\bin\opensearch-dashboards.exe" (
        if exist "!TARGET_DIR!\opensearch-dashboards.exe" (
            copy /y "!TARGET_DIR!\opensearch-dashboards.exe" "!TARGET_DIR!\bin\opensearch-dashboards.exe" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\opensearch-dashboards.cmd" (
        if exist "!TARGET_DIR!\opensearch-dashboards.cmd" (
            copy /y "!TARGET_DIR!\opensearch-dashboards.cmd" "!TARGET_DIR!\bin\opensearch-dashboards.cmd" >nul
        )
    )
    if not exist "!TARGET_DIR!\bin\opensearch-dashboards.bat" (
        if exist "!TARGET_DIR!\opensearch-dashboards.bat" (
            copy /y "!TARGET_DIR!\opensearch-dashboards.bat" "!TARGET_DIR!\bin\opensearch-dashboards.bat" >nul
        )
    )
) else (
    copy /y "!TMP_FILE!" "!TARGET_DIR!\bin\opensearch-dashboards.exe" >nul
)
if not "!TMP_FILE!"=="!CACHED_DL!" del /f /q "!TMP_FILE!" 2>nul
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "opensearch-dashboards" "%OPENSEARCH_DASHBOARDS_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "opensearch-dashboards" "default" "!EXACT_VERSION!"
exit /b 0

REM ## resolve_version
REM Resolves latest or lts version alias into EXACT_VERSION.
:resolve_version
if /i "%OPENSEARCH_DASHBOARDS_VERSION%"=="latest" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%OPENSEARCH_DASHBOARDS_VERSION%"=="lts" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
if /i "%OPENSEARCH_DASHBOARDS_VERSION%"=="stable" (call :resolve_remote_gh_tag & exit /b !errorlevel!)
set "EXACT_VERSION=%OPENSEARCH_DASHBOARDS_VERSION%"
exit /b 0

REM ## resolve_remote_gh_tag
REM Queries GitHub Releases API for the latest tag with offline fallback.
:resolve_remote_gh_tag
set "EXACT_VERSION="
if not "opensearch-project/OpenSearch-Dashboards" == "" (
    for /f "delims=" %%T in ('call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_resolve_github_tag "https://api.github.com/repos/opensearch-project/OpenSearch-Dashboards/releases/latest"') do (
        set "EXACT_VERSION=%%T"
    )
)
if not "v" == "" (
    if not "!EXACT_VERSION!"=="" set "EXACT_VERSION=!EXACT_VERSION:v=!"
)
if "!EXACT_VERSION!"=="" set "EXACT_VERSION=2.18.0"
exit /b 0

REM ## action_other
REM Delegates service and lifecycle actions to setup_base.cmd.
:action_other
call "%LIBSCRIPT_ROOT_DIR%\engine\common\setup_base.cmd" :libscript_handle_generic_action "opensearch-dashboards" "%ACTION%" "%OPENSEARCH_DASHBOARDS_VERSION%" "%OPENSEARCH_DASHBOARDS_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\opensearch-dashboards\%OPENSEARCH_DASHBOARDS_VERSION%\bin\opensearch-dashboards.exe" "%LIBSCRIPT_HOME%\opensearch-dashboards\%OPENSEARCH_DASHBOARDS_VERSION%"
exit /b !errorlevel!
