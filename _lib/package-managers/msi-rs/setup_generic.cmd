@echo off
REM # setup_generic.cmd
REM ## Overview
REM Generic setup module for msi-rs on Windows. Resolves C and Rust toolchain requirements, builds msi-rs from source or extracts cached binaries, and sets up version-isolated binaries with alias junctions.
REM ## Usage
REM Execute this script to perform generic setup operations for msi-rs: setup_generic.cmd [install|use|download|uninstall|ls|ls-remote]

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
if "!MSI_RS_DOWNLOAD_URL!"=="" set "MSI_RS_DOWNLOAD_URL="
if "!MSI_RS_RELEASES_URL!"=="" set "MSI_RS_RELEASES_URL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)
if "%MSI_RS_REPO_URL%"=="" (
    set "MSI_RS_REPO_URL=https://github.com/SamuelMarks/msi-rs"
)
if "%MSI_RS_INSTALL_METHOD%"=="" (
    set "MSI_RS_INSTALL_METHOD=libscript_native"
)
if "%MSI_RS_VERSION%"=="" (
    set "MSI_RS_VERSION=latest"
)

if "%ACTION%"=="" set "ACTION=%~1"
if "%ACTION%"=="" set "ACTION=install"

if /i "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if /i "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if /i "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if /i "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if /i "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
if /i "%ACTION%"=="uninstall" (call :action_uninstall & exit /b !errorlevel!)
if /i "%ACTION%"=="start" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="stop" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="restart" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="status" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="health" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="logs" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="up" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="down" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="install-service" (call :action_install_service & exit /b !errorlevel!)
if /i "%ACTION%"=="uninstall-service" (call :action_uninstall_service & exit /b !errorlevel!)

echo Unknown action "%ACTION%" for msi-rs >&2
exit /b 1

REM ## action_ls
REM Lists all locally installed versions of the component under LIBSCRIPT_HOME.
:action_ls
if exist "%LIBSCRIPT_HOME%\msi-rs" (
    dir /b "%LIBSCRIPT_HOME%\msi-rs"
)
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if not "%MSI_RS_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%MSI_RS_RELEASES_URL%"
) else (
    git ls-remote --tags "%MSI_RS_REPO_URL%" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
    if errorlevel 1 echo 0.0.1
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
set "EXACT_VERSION=%MSI_RS_VERSION%"
if "%MSI_RS_VERSION%"=="latest" set "EXACT_VERSION=v0.0.1"

set "TARGET_DIR=%LIBSCRIPT_HOME%\msi-rs\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\msi-rs\%MSI_RS_VERSION%"
set "DEFAULT_DIR=%LIBSCRIPT_HOME%\msi-rs\default"

if not exist "%TARGET_DIR%" (
    echo msi-rs %EXACT_VERSION% is not installed. Installing now...
    call "!SCRIPT_DIR!\setup.cmd" install msi-rs %MSI_RS_VERSION%
)

if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" (
        dir /al "%ALIAS_DIR%" >nul 2>&1
        if not errorlevel 1 rmdir "%ALIAS_DIR%" >nul 2>&1
    )
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
if exist "%DEFAULT_DIR%" rmdir "%DEFAULT_DIR%"
mklink /J "%DEFAULT_DIR%" "%TARGET_DIR%" >nul 2>&1
echo Default msi-rs set to %EXACT_VERSION%.
exit /b 0

REM ## action_download
REM Downloads the component release archive into the local offline cache directory.
:action_download
set "EXACT_VERSION=%MSI_RS_VERSION%"
if "%MSI_RS_VERSION%"=="latest" set "EXACT_VERSION=v0.0.1"
set "CACHE_DIR=%DOWNLOAD_DIR%\msi-rs"
if not exist "%CACHE_DIR%" mkdir "%CACHE_DIR%"
echo Downloading msi-rs %MSI_RS_VERSION% artifacts to %CACHE_DIR%...
if not "%MSI_RS_DOWNLOAD_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%MSI_RS_DOWNLOAD_URL%" "%CACHE_DIR%\msi-rs-%EXACT_VERSION%.zip"
) else if /i "%MSI_RS_INSTALL_METHOD%"=="from-source" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%MSI_RS_REPO_URL%/archive/refs/tags/%EXACT_VERSION%.zip" "%CACHE_DIR%\msi-rs-%EXACT_VERSION%.zip"
) else (
    set "WIN_ARCH=x86_64"
    if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "WIN_ARCH=aarch64"
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%MSI_RS_REPO_URL%/releases/download/%EXACT_VERSION%/msi-tools-%EXACT_VERSION%-!WIN_ARCH!-pc-windows-msvc.zip" "%CACHE_DIR%\msi-tools-%EXACT_VERSION%.zip"
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
set "EXACT_VERSION=%MSI_RS_VERSION%"
if "%MSI_RS_VERSION%"=="latest" set "EXACT_VERSION=v0.0.1"
set "TARGET_DIR=%LIBSCRIPT_HOME%\msi-rs\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\msi-rs\%MSI_RS_VERSION%"
set "DEFAULT_DIR=%LIBSCRIPT_HOME%\msi-rs\default"

if exist "%TARGET_DIR%\bin\msi-cli.exe" (
    echo msi-rs %EXACT_VERSION% is already installed.
    call :link_aliases
    exit /b !errorlevel!
)
if exist "%TARGET_DIR%\bin\msi-rs.exe" (
    echo msi-rs %EXACT_VERSION% is already installed.
    call :link_aliases
    exit /b !errorlevel!
)

echo Installing msi-rs %EXACT_VERSION% natively to %TARGET_DIR%...
if not exist "%TARGET_DIR%\bin\" mkdir "%TARGET_DIR%\bin\"

REM Attempt to download pre-compiled Windows binary
set "WIN_ARCH=x86_64"
if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "WIN_ARCH=aarch64"
set "RELEASE_URL=%MSI_RS_REPO_URL%/releases/download/%EXACT_VERSION%/msi-tools-%EXACT_VERSION%-%WIN_ARCH%-pc-windows-msvc.zip"
echo [INFO] Attempting to download pre-compiled binary release: %RELEASE_URL%
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%RELEASE_URL%" "!_LS_TMP!\msi_rs_prebuilt.zip"
if errorlevel 1 (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%RELEASE_URL%" "!_LS_TMP!\msi_rs_prebuilt.zip"
)
if not errorlevel 1 (
    echo Extracting pre-compiled binary release...
    if exist "!_LS_TMP!\msi_rs_extracted" rmdir /s /q "!_LS_TMP!\msi_rs_extracted" >nul 2>&1
    if not exist "!_LS_TMP!\msi_rs_extracted" mkdir "!_LS_TMP!\msi_rs_extracted" >nul 2>&1
    tar -xf "!_LS_TMP!\msi_rs_prebuilt.zip" -C "!_LS_TMP!\msi_rs_extracted" 2>nul
    if errorlevel 1 (
        powershell -NoProfile -Command "Expand-Archive -Path '!_LS_TMP!\msi_rs_prebuilt.zip' -DestinationPath '!_LS_TMP!\msi_rs_extracted' -Force"
    )
    del "!_LS_TMP!\msi_rs_prebuilt.zip" >nul 2>&1
    if exist "!_LS_TMP!\msi_rs_extracted\msi-tools-%EXACT_VERSION%-%WIN_ARCH%-pc-windows-msvc\" (
        xcopy /e /i /y /q "!_LS_TMP!\msi_rs_extracted\msi-tools-%EXACT_VERSION%-%WIN_ARCH%-pc-windows-msvc\*" "%TARGET_DIR%\bin" >nul
    ) else (
        xcopy /e /i /y /q "!_LS_TMP!\msi_rs_extracted\*" "%TARGET_DIR%\bin" >nul
    )
    rmdir /s /q "!_LS_TMP!\msi_rs_extracted" >nul 2>&1
    call :install_binaries "%TARGET_DIR%\bin"
    if /i "%WIN_ARCH%"=="x86_64" (
        set "SDK_URL=%MSI_RS_REPO_URL%/releases/download/%EXACT_VERSION%/msi-c-sdk-%EXACT_VERSION%-x86_64-pc-windows-msvc.zip"
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!SDK_URL!" "!_LS_TMP!\msi_rs_sdk.zip" >nul 2>&1
        if not errorlevel 1 if exist "!_LS_TMP!\msi_rs_sdk.zip" (
            if exist "!_LS_TMP!\msi_rs_sdk_ext" rmdir /s /q "!_LS_TMP!\msi_rs_sdk_ext" >nul 2>&1
            if not exist "!_LS_TMP!\msi_rs_sdk_ext" mkdir "!_LS_TMP!\msi_rs_sdk_ext" >nul 2>&1
            tar -xf "!_LS_TMP!\msi_rs_sdk.zip" -C "!_LS_TMP!\msi_rs_sdk_ext" 2>nul
            if errorlevel 1 (
                powershell -NoProfile -Command "Expand-Archive -Path '!_LS_TMP!\msi_rs_sdk.zip' -DestinationPath '!_LS_TMP!\msi_rs_sdk_ext' -Force" >nul 2>&1
            )
            del "!_LS_TMP!\msi_rs_sdk.zip" >nul 2>&1
            if exist "!_LS_TMP!\msi_rs_sdk_ext\msi-c-sdk-%EXACT_VERSION%-x86_64-pc-windows-msvc\" (
                xcopy /e /i /y /q "!_LS_TMP!\msi_rs_sdk_ext\msi-c-sdk-%EXACT_VERSION%-x86_64-pc-windows-msvc\*" "%TARGET_DIR%" >nul 2>&1
            )
            rmdir /s /q "!_LS_TMP!\msi_rs_sdk_ext" >nul 2>&1
        )
    )
    call :link_aliases
    exit /b !errorlevel!
) else (
    if /i not "%MSI_RS_INSTALL_METHOD%"=="from-source" (
        if not "%MSI_RS_DOWNLOAD_URL%"=="" (
            echo Downloading prebuilt msi-rs binary archive...
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%MSI_RS_DOWNLOAD_URL%" "!_LS_TMP!\msi_rs_prebuilt.zip"
            tar -xf "!_LS_TMP!\msi_rs_prebuilt.zip" -C "%TARGET_DIR%"
            del "!_LS_TMP!\msi_rs_prebuilt.zip" >nul 2>&1
            call :link_aliases
            exit /b !errorlevel!
        )
        echo [WARN] Prebuilt binary download failed ^(set MSI_RS_INSTALL_METHOD=from-source to compile from source^).
        call :link_aliases
        exit /b !errorlevel!
    )
    echo [WARN] Binary download failed. Falling back to source build...
)

REM Ensure C toolchain
where cl.exe >nul 2>&1
if errorlevel 1 (
    where gcc.exe >nul 2>&1
    if errorlevel 1 (
        where clang.exe >nul 2>&1
        if errorlevel 1 (
            echo C compiler not found; attempting setup via libscript languages\c...
            set "STACK="
            call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install c latest
        )
    )
)

REM Ensure Rust toolchain
if exist "%USERPROFILE%\.cargo\bin\cargo.exe" (
    set "PATH=%USERPROFILE%\.cargo\bin;%PATH%"
)
where cargo.exe >nul 2>&1
if errorlevel 1 (
    echo Cargo not found; attempting setup via libscript languages\rust...
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install rust latest
    if exist "%USERPROFILE%\.cargo\bin\cargo.exe" (
        set "PATH=%USERPROFILE%\.cargo\bin;%PATH%"
    )
)

set "CACHE_ZIP=%DOWNLOAD_DIR%\msi-rs\msi-rs-%EXACT_VERSION%.zip"
set "BUILD_DIR=!_LS_TMP!\msi_rs_build_%RANDOM%"
if not exist "%BUILD_DIR%" mkdir "%BUILD_DIR%"

if exist "!LIBSCRIPT_ROOT_DIR!\..\msi-rs\Cargo.toml" (
    echo Building msi-rs ^(msi-cli and msi-gui^) from local checkout at !LIBSCRIPT_ROOT_DIR!\..\msi-rs...
    pushd "!LIBSCRIPT_ROOT_DIR!\..\msi-rs"
    REM wincheck disable=CMD2013
    set "CARGO_PROFILE_RELEASE_OPT_LEVEL=3"
    cargo build --workspace --bins --release
    call :install_binaries "!LIBSCRIPT_ROOT_DIR!\..\msi-rs\target\release"
    popd
    rmdir /s /q "%BUILD_DIR%" >nul 2>&1
) else if exist "C:\msi-rs\Cargo.toml" (
    echo Building msi-rs ^(msi-cli and msi-gui^) from local checkout at C:\msi-rs...
    pushd "C:\msi-rs"
    REM wincheck disable=CMD2013
    set "CARGO_PROFILE_RELEASE_OPT_LEVEL=3"
    cargo build --workspace --bins --release
    call :install_binaries "C:\msi-rs\target\release"
    popd
    rmdir /s /q "%BUILD_DIR%" >nul 2>&1
) else if exist "%CACHE_ZIP%" (
    echo Extracting msi-rs from cached zip...
    tar -xf "%CACHE_ZIP%" -C "%BUILD_DIR%" "--strip-components=1"
    cd /d "%BUILD_DIR%"
    REM wincheck disable=CMD2013
    set "CARGO_PROFILE_RELEASE_OPT_LEVEL=3"
    cargo build --workspace --bins --release
    call :install_binaries "%BUILD_DIR%\target\release"
    cd /d "!SCRIPT_DIR!"
    rmdir /s /q "%BUILD_DIR%" >nul 2>&1
) else if not "%MSI_RS_DOWNLOAD_URL%"=="" (
    echo Downloading prebuilt msi-rs binary archive...
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%MSI_RS_DOWNLOAD_URL%" "!_LS_TMP!\msi_rs_prebuilt.zip"
    tar -xf "!_LS_TMP!\msi_rs_prebuilt.zip" -C "%TARGET_DIR%"
    del "!_LS_TMP!\msi_rs_prebuilt.zip" >nul 2>&1
) else (
    echo Cloning source repository from %MSI_RS_REPO_URL%...
    if not exist "%BUILD_DIR%\.git" (
        if exist "%BUILD_DIR%" rmdir /s /q "%BUILD_DIR%" >nul 2>&1
        git clone "%MSI_RS_REPO_URL%" "%BUILD_DIR%"
    )
    cd /d "%BUILD_DIR%"
    git checkout %EXACT_VERSION%
    cd /d "%BUILD_DIR%"
    REM wincheck disable=CMD2013
    set "CARGO_PROFILE_RELEASE_OPT_LEVEL=3"
    cargo build --workspace --bins --release
    call :install_binaries "%BUILD_DIR%\target\release"
    cd /d "!SCRIPT_DIR!"
    rmdir /s /q "%BUILD_DIR%" >nul 2>&1
)
call :link_aliases
exit /b !errorlevel!

REM ## link_aliases
REM Creates default and latest directory junctions pointing to the installed msi-rs version.
:link_aliases
if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" (
        dir /al "%ALIAS_DIR%" >nul 2>&1
        if not errorlevel 1 rmdir "%ALIAS_DIR%" >nul 2>&1
    )
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
if exist "%DEFAULT_DIR%" rmdir "%DEFAULT_DIR%"
mklink /J "%DEFAULT_DIR%" "%TARGET_DIR%" >nul 2>&1
echo msi-rs %EXACT_VERSION% installation completed.
exit /b 0

REM ## install_binaries
REM Copies built binaries to the destination bin directory and creates drop-in aliases.
:install_binaries
set "RELEASE_DIR=%~1"
for %%B in (msi-cli msiexec candle light wix dark heat torch pyro lit smoke msiinfo msibuild msidump msidiff msiextract msidb msimsp msizap msi-gui) do (
    if exist "%RELEASE_DIR%\%%B.exe" (
        copy /y "%RELEASE_DIR%\%%B.exe" "%TARGET_DIR%\bin\" >nul
    )
)
if exist "%TARGET_DIR%\bin\msi-cli.exe" (
    copy /y "%TARGET_DIR%\bin\msi-cli.exe" "%TARGET_DIR%\bin\msi-rs.exe" >nul
    copy /y "%TARGET_DIR%\bin\msi-cli.exe" "%TARGET_DIR%\bin\msi.exe" >nul
) else if exist "%TARGET_DIR%\bin\wix.exe" (
    copy /y "%TARGET_DIR%\bin\wix.exe" "%TARGET_DIR%\bin\msi-cli.exe" >nul
    copy /y "%TARGET_DIR%\bin\wix.exe" "%TARGET_DIR%\bin\msi-rs.exe" >nul
    copy /y "%TARGET_DIR%\bin\wix.exe" "%TARGET_DIR%\bin\msi.exe" >nul
)
exit /b 0

REM ## action_service
REM Routes service daemon control actions (start, stop, restart, status) to the common handler.
:action_service
goto :action_install_service
REM ## action_install_service
REM Registers and configures the component as a persistent system service.
:action_install_service
goto :action_uninstall_service
REM ## action_uninstall_service
REM Stops and removes the registered system service for the component.
:action_uninstall_service
goto :action_uninstall
REM ## action_uninstall
REM Uninstalls the component version from LIBSCRIPT_HOME.
:action_uninstall
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "msi-rs" "%ACTION%" "%MSI_RS_VERSION%" "%MSI_RS_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\msi-rs\%MSI_RS_VERSION%\bin\msi-rs.exe" "%LIBSCRIPT_HOME%\msi-rs\%MSI_RS_VERSION%"
exit /b !errorlevel!
