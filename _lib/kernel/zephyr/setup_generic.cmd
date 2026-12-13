@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup and synthesis router for Zephyr RTOS (_lib\kernel\zephyr\).
REM
REM ## Usage
REM Managed by libscript. Provides download, install, ls, ls-remote, use, and assemble capabilities.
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
if "!FORCE_REINSTALL!"=="" set "FORCE_REINSTALL="
if "!LIBSCRIPT_IMAGE_BUILD!"=="" set "LIBSCRIPT_IMAGE_BUILD="
if "!LIBSCRIPT_STAGE!"=="" set "LIBSCRIPT_STAGE="

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%ACTION%"=="" set "ACTION=install"
if "%ZEPHYR_VERSION%"=="" set "ZEPHYR_VERSION=3.7.0"
set "EXACT_VERSION=%ZEPHYR_VERSION%"
if /i "!EXACT_VERSION!"=="lts" set "EXACT_VERSION=3.7.0"
if /i "!EXACT_VERSION!"=="latest" set "EXACT_VERSION=4.0.0"

if /i "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if /i "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if /i "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if /i "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if /i "%ACTION%"=="bootstrap" (call :action_install & exit /b !errorlevel!)
if /i "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
if /i "%ACTION%"=="compile" (call :action_assemble & exit /b !errorlevel!)
if /i "%ACTION%"=="assemble" (call :action_assemble & exit /b !errorlevel!)
goto :action_other

REM ## action_ls
REM Lists locally installed Zephyr versions.
:action_ls
if exist "%LIBSCRIPT_HOME%\zephyr" dir /b "%LIBSCRIPT_HOME%\zephyr"
exit /b 0

REM ## action_ls_remote
REM Displays available Zephyr LTS and mainline versions.
:action_ls_remote
echo 3.7.0 ^(LTS^)
echo 4.0.0
exit /b 0

REM ## action_download
REM Downloads Zephyr source archive to local cache.
:action_download
set "CACHE_DIR=%LIBSCRIPT_ROOT_DIR%\cache\zephyr"
if not exist "!CACHE_DIR!" mkdir "!CACHE_DIR!"
set "URL=https://github.com/zephyrproject-rtos/zephyr/archive/refs/tags/v!EXACT_VERSION!.zip"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\pkg_mgr.cmd" :libscript_download "!URL!" "!CACHE_DIR!\zephyr-v!EXACT_VERSION!.zip"
exit /b !errorlevel!

REM ## action_install
REM Installs Zephyr kernel environment wrapper or triggers stage3 firmware build.
:action_install
if "%LIBSCRIPT_IMAGE_BUILD%"=="1" if "%LIBSCRIPT_STAGE%"=="stage3" (call :action_assemble & exit /b !errorlevel!)
set "TARGET_DIR=%LIBSCRIPT_HOME%\zephyr\!EXACT_VERSION!"
if exist "!TARGET_DIR!\bin\zephyr-env-check.cmd" if not "%FORCE_REINSTALL%"=="1" (
    echo [INFO] zephyr !EXACT_VERSION! is already installed at !TARGET_DIR!.
    exit /b 0
)
if not exist "!TARGET_DIR!\bin" mkdir "!TARGET_DIR!\bin"
> "!TARGET_DIR!\bin\zephyr-env-check.cmd" echo @echo Zephyr RTOS Kernel !EXACT_VERSION! ^(ZEPHYR_BASE=!TARGET_DIR!^)
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "zephyr" "%ZEPHYR_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "zephyr" "default" "!EXACT_VERSION!"
exit /b 0

REM ## action_use
REM Switches active Zephyr version alias.
:action_use
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "zephyr" "%ZEPHYR_VERSION%" "!EXACT_VERSION!"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\versioning.cmd" :libscript_symlink_alias "zephyr" "default" "!EXACT_VERSION!"
exit /b 0

REM ## action_assemble
REM Invokes build_firmware.cmd to synthesize target Zephyr firmware.
:action_assemble
set "STACK="
call "!SCRIPT_DIR!\build_firmware.cmd"
exit /b !errorlevel!

REM ## action_other
REM Delegates generic service/uninstall actions to setup_base.cmd.
:action_other
call "%LIBSCRIPT_ROOT_DIR%\engine\common\setup_base.cmd" :libscript_handle_generic_action "zephyr" "%ACTION%" "%ZEPHYR_VERSION%" "libscript_native" "" "" "" "%LIBSCRIPT_HOME%\zephyr\!EXACT_VERSION!\bin\zephyr-env-check.cmd" "%LIBSCRIPT_HOME%\zephyr\!EXACT_VERSION!"
exit /b !errorlevel!
