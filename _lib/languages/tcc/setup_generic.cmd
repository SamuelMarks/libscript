@echo off
REM # setup_generic.cmd
REM ## Overview
REM Generic Windows setup and lifecycle implementation for the Tiny C Compiler (TCC).
REM ## Usage
REM setup_generic.cmd [ACTION]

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
if "!TCC_DOWNLOAD_URL!"=="" set "TCC_DOWNLOAD_URL="
if "!TCC_PKG_MGR!"=="" set "TCC_PKG_MGR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set "ACTION=install"
if "%TCC_VERSION%"=="" set "TCC_VERSION=0.9.27"
if "%TCC_VERSION%"=="latest" (set "EXACT_VERSION=0.9.27") else (set "EXACT_VERSION=%TCC_VERSION%")
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
REM wincheck disable=CMD2013
if not "%TCC_PKG_MGR%"=="" set "LIBSCRIPT_PKG_MGR=%TCC_PKG_MGR%"

if /i "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if /i "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if /i "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if /i "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if /i "%ACTION%"=="uninstall" (call :action_uninstall & exit /b !errorlevel!)
goto :action_install

REM ## action_ls
REM Lists installed TCC versions under LIBSCRIPT_HOME.
:action_ls
if exist "%LIBSCRIPT_HOME%\tcc" dir /b "%LIBSCRIPT_HOME%\tcc"
exit /b 0

REM ## action_ls_remote
REM Lists remote TCC release versions.
:action_ls_remote
echo 0.9.26
echo 0.9.27
exit /b 0

REM ## action_use
REM Updates the active TCC version alias junction.
:action_use
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "tcc" "default" "%EXACT_VERSION%"
exit /b 0

REM ## action_download
REM Downloads TCC archive into the local offline cache.
:action_download
if not "%TCC_DOWNLOAD_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%TCC_DOWNLOAD_URL%" "!LIBSCRIPT_ROOT_DIR!\cache\downloads\tcc\tcc-%EXACT_VERSION%-win64-bin.zip"
)
exit /b 0

REM ## action_install
REM Installs TCC via the configured package manager or source builder.
:action_install
set "TARGET_DIR=%LIBSCRIPT_HOME%\tcc\%EXACT_VERSION%"
if exist "%TARGET_DIR%\bin\tcc.exe" (
    echo [INFO] tcc %EXACT_VERSION% is already installed at %TARGET_DIR%.
    exit /b 0
)
if exist "%TARGET_DIR%\tcc\tcc.exe" (
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    xcopy /E /I /Y "%TARGET_DIR%\tcc\*" "%TARGET_DIR%\bin" >nul 2>&1
    exit /b 0
)
where tcc >nul 2>&1
if errorlevel 1 (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends "tcc"
)
if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
for /f "delims=" %%T in ('where tcc 2^>nul') do (
    for %%D in ("%%~dpT.") do xcopy /E /I /Y "%%~fD\*" "%TARGET_DIR%\bin" >nul 2>&1
)
if not exist "%TARGET_DIR%\bin\tcc.exe" (
    set "_TCC_URL=%TCC_DOWNLOAD_URL%"
    if "!_TCC_URL!"=="" set "_TCC_URL=https://download.savannah.gnu.org/releases/tinycc/tcc-0.9.27-win64-bin.zip"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_TCC_URL!" "!_LS_TMP!\tcc.zip"
    if exist "!_LS_TMP!\tcc.zip" (
        tar -xf "!_LS_TMP!\tcc.zip" -C "%TARGET_DIR%" 2>nul
        if exist "%TARGET_DIR%\tcc\tcc.exe" (
            xcopy /E /I /Y "%TARGET_DIR%\tcc\*" "%TARGET_DIR%\bin" >nul 2>&1
        )
    )
)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "tcc" "default" "%EXACT_VERSION%"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "tcc" "latest" "%EXACT_VERSION%"
exit /b 0

REM ## action_uninstall
REM Removes the installed TCC version directory.
:action_uninstall
if exist "%LIBSCRIPT_HOME%\tcc\%EXACT_VERSION%" rmdir /s /q "%LIBSCRIPT_HOME%\tcc\%EXACT_VERSION%"
exit /b 0
