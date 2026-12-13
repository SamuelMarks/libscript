@echo off
REM # uninstall_generic.cmd
REM ## Overview
REM Provides uninstallation logic for components on Windows, honoring `install_receipt.json`
REM to safely remove LibScript-installed `winget`/`choco`/`scoop` packages while safeguarding pre-existing host packages.
REM ## Usage
REM Typically called internally by `uninstall.cmd`.

setlocal EnableDelayedExpansion
set "CALLER_FILE=!THIS_FILE!"
set "THIS_FILE=%~f0"

if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!PACKAGE_NAME!"=="" set "PACKAGE_NAME="
if "!RECEIPT_FIELD_VALUE!"=="" set "RECEIPT_FIELD_VALUE="
if "!RECEIPT_PATH!"=="" set "RECEIPT_PATH="
if "!VERSION!"=="" set "VERSION="
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"
set "PM_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd"

set "COMPONENT_NAME=%PACKAGE_NAME%"
if "%COMPONENT_NAME%"=="" if not "%CALLER_FILE%"=="" (
    for %%I in ("%CALLER_FILE%\..") do set "COMP_DIR=%%~fI"
    for %%I in ("!COMP_DIR!") do set "COMPONENT_NAME=%%~nxI"
)
if "%COMPONENT_NAME%"=="" (
    for %%I in ("%CD%") do set "COMPONENT_NAME=%%~nxI"
)

set "_UG_TARGET=:uninstall_native_dir"
if exist "!VR_CMD!" (
    call "!VR_CMD!" :libscript_read_receipt_field "!COMPONENT_NAME!" "variant" >nul 2>&1
    if /i "!RECEIPT_FIELD_VALUE!"=="distro" set "_UG_TARGET=:uninstall_distro_receipt"
)
goto !_UG_TARGET!

REM ## uninstall_distro_receipt
REM Uninstalls Windows distro packages only when preexisting is false in install_receipt.json.
:uninstall_distro_receipt
call "!VR_CMD!" :libscript_read_receipt_field "!COMPONENT_NAME!" "preexisting" >nul 2>&1
set "_UG_PRE=!RECEIPT_FIELD_VALUE!"
call "!VR_CMD!" :libscript_read_receipt_field "!COMPONENT_NAME!" "pkg_mgr" >nul 2>&1
set "_UG_PM=!RECEIPT_FIELD_VALUE!"
call "!VR_CMD!" :libscript_read_receipt_field "!COMPONENT_NAME!" "native_packages" >nul 2>&1
set "_UG_PKGS=!RECEIPT_FIELD_VALUE!"
if /i "!_UG_PRE!"=="true" (
    echo [INFO] [SAFEGUARD] Preserving pre-existing host package^(s^) ^(!_UG_PKGS!^) for !COMPONENT_NAME!; removing receipt only.
) else (
    echo [INFO] Uninstalling distro package^(s^) ^(!_UG_PKGS!^) for !COMPONENT_NAME! via !_UG_PM!...
    call "!PM_CMD!" :libscript_uninstall_distro_pkgs "!_UG_PM!" "!_UG_PKGS!"
)
call "!VR_CMD!" :libscript_receipt_path "!COMPONENT_NAME!" >nul 2>&1
if exist "!RECEIPT_PATH!" del /f /q "!RECEIPT_PATH!" >nul 2>&1
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_cleanup_active_bin "!COMPONENT_NAME!"
goto :_ug_done

REM ## uninstall_native_dir
REM Removes isolated LIBSCRIPT_HOME\<component> directories and cleans active shims.
:uninstall_native_dir
if not "%VERSION%"=="" (
    set "_IS_ALIAS_TOK=0"
    if /i "%VERSION%"=="latest" set "_IS_ALIAS_TOK=1"
    if /i "%VERSION%"=="lts" set "_IS_ALIAS_TOK=1"
    if /i "%VERSION%"=="stable" set "_IS_ALIAS_TOK=1"
    if "!_IS_ALIAS_TOK!"=="0" (
        set "TARGET_DIR=%LIBSCRIPT_HOME%\%COMPONENT_NAME%\%VERSION%"
        if "%LIBSCRIPT_HOME%"=="" set "TARGET_DIR=%USERPROFILE%\.libscript\%COMPONENT_NAME%\%VERSION%"
        if exist "!TARGET_DIR!" (
            echo Removing !TARGET_DIR!...
            rmdir /s /q "!TARGET_DIR!"
        ) else (
            echo %COMPONENT_NAME% version %VERSION% is not installed natively at !TARGET_DIR!.
        )
    )
) else (
    set "TARGET_DIR=%LIBSCRIPT_HOME%\%COMPONENT_NAME%"
    if "%LIBSCRIPT_HOME%"=="" set "TARGET_DIR=%USERPROFILE%\.libscript\%COMPONENT_NAME%"
    echo Removing all native installations of %COMPONENT_NAME%...
    if exist "!TARGET_DIR!" rmdir /s /q "!TARGET_DIR!"
    if exist "!VR_CMD!" (
        call "!VR_CMD!" :libscript_receipt_path "!COMPONENT_NAME!" >nul 2>&1
        if exist "!RECEIPT_PATH!" del /f /q "!RECEIPT_PATH!" >nul 2>&1
    )
)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_cleanup_active_bin "%COMPONENT_NAME%"
goto :_ug_done

REM ## _ug_done
REM Unwinds local scope and exits cleanly after uninstallation.
:_ug_done
endlocal
exit /b 0
