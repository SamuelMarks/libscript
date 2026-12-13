@echo off
REM # LibScript Common Setup Entrypoint (Windows Batch)
REM ## Overview
REM Standardized entrypoint for component installation on Windows, integrating deterministic
REM `libscript` vs `distro` (`winget`/`choco`/`scoop`) variant resolution (`variant_resolver.cmd`) and receipt tracking.
REM ## Usage
REM Your component's `setup.cmd` should call this.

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
if "!ACTION!"=="" set "ACTION="
if "!DISTRO_SERVICE_UNIT!"=="" set "DISTRO_SERVICE_UNIT="
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
if "!LIBSCRIPT_DRY_RUN_PKG_MGR!"=="" set "LIBSCRIPT_DRY_RUN_PKG_MGR="
if "!LIBSCRIPT_FORCE_OFFLINE!"=="" set "LIBSCRIPT_FORCE_OFFLINE="
if "!LIBSCRIPT_GLOBAL_INSTALL_METHOD!"=="" set "LIBSCRIPT_GLOBAL_INSTALL_METHOD="
if "!LIBSCRIPT_PKG_MGR!"=="" set "LIBSCRIPT_PKG_MGR="
if "!LIBSCRIPT_REQUIRE_ADMIN!"=="" set "LIBSCRIPT_REQUIRE_ADMIN="
if "!LIBSCRIPT_SERVICE_NAME!"=="" set "LIBSCRIPT_SERVICE_NAME="
if "!LIBSCRIPT_TARGET_OS!"=="" set "LIBSCRIPT_TARGET_OS="
if "!LIBSCRIPT_TARGET_SYSROOT!"=="" set "LIBSCRIPT_TARGET_SYSROOT="
if "!LIBSCRIPT_WINNING_POLICY!"=="" set "LIBSCRIPT_WINNING_POLICY="
if "!LIBSCRIPT_WINNING_VARIANT!"=="" set "LIBSCRIPT_WINNING_VARIANT="
if "!PROBED_CANDIDATE_VERSION!"=="" set "PROBED_CANDIDATE_VERSION="
if "!RESOLVED_DISTRO_PKGS!"=="" set "RESOLVED_DISTRO_PKGS="
if "!VERSION!"=="" set "VERSION="
if "!_LS_ACTIVE_COMP_DEPS!"=="" set "_LS_ACTIVE_COMP_DEPS="
if "!PACKAGE_NAME!"=="" set "PACKAGE_NAME="
if "!PREFIX!"=="" set "PREFIX="
set "LOG_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\log.cmd"
set "VR_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd"
set "PM_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd"

set "_SB_JUMP=:sb_main_entry"
set "_SB_SUB=%~1"
if defined _SB_SUB if "!_SB_SUB:~0,1!"==":" (
    set "_SB_JUMP=!_SB_SUB!"
    shift
)
goto !_SB_JUMP!

REM ## _sb_str_contains
REM Returns 0 if string (%~1) contains literal substring (%~2) case-insensitively.
:_sb_str_contains
echo "%~1" | findstr /I /C:"%~2" >nul 2>&1
exit /b !errorlevel!

REM ## sb_main_entry
REM Resolves target component directory and variant policy for primary setup invocations.
:sb_main_entry
set "TARGET_DIR="
if not "%CALLER_FILE%"=="" (
    for %%I in ("%CALLER_FILE%") do set "TARGET_DIR=%%~dpI"
)
if defined TARGET_DIR if "%TARGET_DIR:~-1%"=="\" set "TARGET_DIR=%TARGET_DIR:~0,-1%"
if "%TARGET_DIR%"=="" set "TARGET_DIR=%CD%"
if /i "%TARGET_DIR%"=="!LIBSCRIPT_ROOT_DIR!\engine\common" set "TARGET_DIR=%CD%"

if defined LIBSCRIPT_TARGET_SYSROOT (
    if not "!LIBSCRIPT_TARGET_SYSROOT!"=="/" if not "!LIBSCRIPT_TARGET_SYSROOT!"=="\" (
        if /i "%LIBSCRIPT_TARGET_OS%"=="reactos" (
            set "LIBSCRIPT_HOME=!LIBSCRIPT_TARGET_SYSROOT!\libscript"
            set "LIBSCRIPT_DATA_DIR=!LIBSCRIPT_TARGET_SYSROOT!\libscript\data"
            REM wincheck disable=CMD2013
            set "LIBSCRIPT_ETC_DIR=!LIBSCRIPT_TARGET_SYSROOT!\libscript\etc"
            REM wincheck disable=CMD2013
            set "LIBSCRIPT_LOG_DIR=!LIBSCRIPT_TARGET_SYSROOT!\libscript\logs"
            set "PREFIX=!LIBSCRIPT_TARGET_SYSROOT!\ReactOS\System32"
        ) else (
            set "LIBSCRIPT_HOME=!LIBSCRIPT_TARGET_SYSROOT!\opt\libscript"
            set "LIBSCRIPT_DATA_DIR=!LIBSCRIPT_TARGET_SYSROOT!\var\lib\libscript"
            REM wincheck disable=CMD2013
            set "LIBSCRIPT_ETC_DIR=!LIBSCRIPT_TARGET_SYSROOT!\etc"
            REM wincheck disable=CMD2013
            set "LIBSCRIPT_LOG_DIR=!LIBSCRIPT_TARGET_SYSROOT!\var\log"
            set "PREFIX=!LIBSCRIPT_TARGET_SYSROOT!\usr\local\bin"
        )
        if not exist "!LIBSCRIPT_HOME!" mkdir "!LIBSCRIPT_HOME!"
        if not exist "!LIBSCRIPT_DATA_DIR!" mkdir "!LIBSCRIPT_DATA_DIR!"
        if not exist "!PREFIX!" mkdir "!PREFIX!"
    )
)

set "_SB_COMP=%PACKAGE_NAME%"
if "!_SB_COMP!"=="" (
    for %%I in ("%TARGET_DIR%") do set "_SB_COMP=%%~nxI"
)
set "_SB_VER=%VERSION%"
if "!_SB_VER!"=="" set "_SB_VER=latest"
set "_SB_ACT=%ACTION%"
if "!_SB_ACT!"=="" set "_SB_ACT=install"

REM Resolve effective variant via variant_resolver.cmd
set "EFFECTIVE_VARIANT=libscript"
set "EFFECTIVE_PKG_MGR=libscript"
set "EFFECTIVE_DISTRO_PKGS="
if exist "!VR_CMD!" (
    call "!VR_CMD!" :libscript_resolve_variant "!_SB_COMP!" "!_SB_VER!" "!_SB_ACT!"
    set "EFFECTIVE_VARIANT=!LIBSCRIPT_WINNING_VARIANT!"
    if /i "!LIBSCRIPT_WINNING_POLICY!"=="vendor-repo" set "EFFECTIVE_VARIANT=vendor-repo"
    if /i "!LIBSCRIPT_WINNING_POLICY!"=="from-source" set "EFFECTIVE_VARIANT=from-source"
)

if /i "!EFFECTIVE_VARIANT!"=="distro" (
    set "_SB_PLAT=!LIBSCRIPT_TARGET_OS!"
    if "!_SB_PLAT!"=="" set "_SB_PLAT=windows"
    set "EFFECTIVE_PKG_MGR=!LIBSCRIPT_PKG_MGR!"
    if "!EFFECTIVE_PKG_MGR!"=="" set "EFFECTIVE_PKG_MGR=winget"
    call "!VR_CMD!" :libscript_resolve_distro_pkg_spec "!_SB_COMP!" "!_SB_VER!" "!_SB_PLAT!" "!EFFECTIVE_PKG_MGR!"
    set "EFFECTIVE_DISTRO_PKGS=!RESOLVED_DISTRO_PKGS!"
    if "!EFFECTIVE_DISTRO_PKGS!"=="" (
        call "!VR_CMD!" :libscript_check_version_policy "!_SB_COMP!" "!_SB_VER!" "__UNSUPPORTED__"
        if "!errorlevel!"=="65" exit /b 65
        set "EFFECTIVE_VARIANT=libscript"
        set "EFFECTIVE_PKG_MGR=libscript"
    ) else (
        call "!VR_CMD!" :libscript_probe_distro_candidate_version "!_SB_COMP!" "!EFFECTIVE_PKG_MGR!" "!EFFECTIVE_DISTRO_PKGS!" >nul 2>&1
        if not "!PROBED_CANDIDATE_VERSION!"=="" (
            call "!VR_CMD!" :libscript_check_version_policy "!_SB_COMP!" "!_SB_VER!" "!PROBED_CANDIDATE_VERSION!"
            if "!errorlevel!"=="65" exit /b 65
            if "!errorlevel!"=="2" (
                set "EFFECTIVE_VARIANT=libscript"
                set "EFFECTIVE_PKG_MGR=libscript"
                set "EFFECTIVE_DISTRO_PKGS="
            )
        ) else (
            set "_SB_IS_LINUX_PM=0"
            for %%M in (apt-get apt apk dnf yum) do if /i "!EFFECTIVE_PKG_MGR!"=="%%M" set "_SB_IS_LINUX_PM=1"
            if "!_SB_IS_LINUX_PM!"=="1" if not "!LIBSCRIPT_FORCE_OFFLINE!"=="1" if not "!LIBSCRIPT_DRY_RUN_PKG_MGR!"=="1" (
                call "!VR_CMD!" :libscript_check_version_policy "!_SB_COMP!" "!_SB_VER!" "__UNSUPPORTED__"
                if "!errorlevel!"=="65" exit /b 65
                call "!LOG_CMD!" :log_warn "Distro package(s) [!EFFECTIVE_DISTRO_PKGS!] not found in !EFFECTIVE_PKG_MGR! repositories for !_SB_COMP!; falling back to libscript variant."
                set "EFFECTIVE_VARIANT=libscript"
                set "EFFECTIVE_PKG_MGR=libscript"
                set "EFFECTIVE_DISTRO_PKGS="
            )
        )
    )
)

set "_SB_FLOW=:sb_native_flow"
if /i "!EFFECTIVE_VARIANT!"=="distro" (
    call "!VR_CMD!" :libscript_resolve_distro_paths "!_SB_COMP!" "!_SB_PLAT!" "!EFFECTIVE_PKG_MGR!" "!_SB_VER!" >nul 2>&1
    if /i "!_SB_ACT!"=="install" (
        set "_SB_FLOW=:sb_distro_install"
    ) else if /i "!_SB_ACT!"=="setup" (
        set "_SB_FLOW=:sb_distro_install"
    ) else if /i "!_SB_ACT!"=="use" (
        call "!VR_CMD!" :libscript_distro_use "!_SB_COMP!" "!_SB_VER!"
        exit /b !errorlevel!
    ) else if /i "!_SB_ACT!"=="ls" (
        echo distro ^(!EFFECTIVE_PKG_MGR!: !EFFECTIVE_DISTRO_PKGS!^)
        exit /b 0
    ) else if /i "!_SB_ACT!"=="start" (
        set "_SB_FLOW=:sb_distro_svc"
    ) else if /i "!_SB_ACT!"=="stop" (
        set "_SB_FLOW=:sb_distro_svc"
    ) else if /i "!_SB_ACT!"=="restart" (
        set "_SB_FLOW=:sb_distro_svc"
    ) else if /i "!_SB_ACT!"=="status" (
        set "_SB_FLOW=:sb_distro_svc"
    ) else if /i "!_SB_ACT!"=="health" (
        set "_SB_FLOW=:sb_distro_svc"
    ) else if /i "!_SB_ACT!"=="logs" (
        set "_SB_FLOW=:sb_distro_svc"
    ) else if /i "!_SB_ACT!"=="ls-remote" (
        set "_SB_FLOW=:sb_native_flow"
    ) else (
        exit /b 0
    )
)
goto !_SB_FLOW!

REM ## sb_distro_install
REM Installs Windows/distro native packages idempotently and records install_receipt.json.
:sb_distro_install
set "_SB_PRE=false"
call "!PM_CMD!" :libscript_are_distro_pkgs_installed "!EFFECTIVE_PKG_MGR!" "!EFFECTIVE_DISTRO_PKGS!" >nul 2>&1
if not errorlevel 1 set "_SB_PRE=true"
call "!PM_CMD!" :libscript_install_distro_pkgs "!EFFECTIVE_PKG_MGR!" "!EFFECTIVE_DISTRO_PKGS!"
if errorlevel 1 exit /b !errorlevel!
call "!VR_CMD!" :libscript_write_install_receipt "!_SB_COMP!" "distro" "!_SB_VER!" "!EFFECTIVE_PKG_MGR!" "!EFFECTIVE_DISTRO_PKGS!" "!DISTRO_SERVICE_UNIT!" "!_SB_PRE!"
call "!VR_CMD!" :libscript_distro_use "!_SB_COMP!" "!_SB_VER!" >nul 2>&1
exit /b 0

REM ## sb_distro_svc
REM Routes service actions for distro-installed Windows components to service.cmd.
:sb_distro_svc
set "_SB_UNIT=!LIBSCRIPT_SERVICE_NAME!"
if "!_SB_UNIT!"=="" set "_SB_UNIT=!DISTRO_SERVICE_UNIT!"
if "!_SB_UNIT!"=="" set "_SB_UNIT=!_SB_COMP!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" "!_SB_ACT!" "!_SB_UNIT!"
exit /b !errorlevel!

REM ## sb_native_flow
REM Continues standard native Windows component setup delegation.
:sb_native_flow
set "_SB_NEED_ADMIN=0"
if "%LIBSCRIPT_REQUIRE_ADMIN%"=="1" set "_SB_NEED_ADMIN=1"
if /I "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="system" set "_SB_NEED_ADMIN=1"
if /I "%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"=="system" set "_SB_NEED_ADMIN=1"
if defined LIBSCRIPT_TARGET_SYSROOT set "_SB_NEED_ADMIN=0"
if "!_SB_NEED_ADMIN!"=="1" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\priv.cmd" :check_admin
    if errorlevel 1 (
        call "!LOG_CMD!" :log_info "Elevating to administrator..."
        if not "%CALLER_FILE%"=="" (
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\priv.cmd" :priv "%CALLER_FILE%" %*
        ) else (
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\priv.cmd" :priv "!THIS_FILE!" %*
        )
        exit /b !ERRORLEVEL!
    )
)

set "SETUP_ERR=1"
set "STACK="
set "_USE_SETUP_WIN=0"
if /i "!_SB_ACT!"=="install" if exist "%TARGET_DIR%\setup_windows.cmd" set "_USE_SETUP_WIN=1"
if "!_USE_SETUP_WIN!"=="1" (
    call "%TARGET_DIR%\setup_windows.cmd" %*
    set "SETUP_ERR=!errorlevel!"
) else if exist "%TARGET_DIR%\setup_generic.cmd" (
    call "%TARGET_DIR%\setup_generic.cmd" %*
    set "SETUP_ERR=!errorlevel!"
) else if exist "%TARGET_DIR%\setup_windows.cmd" (
    if /i "!_SB_ACT!"=="setup" (
        call "%TARGET_DIR%\setup_windows.cmd" %*
        set "SETUP_ERR=!errorlevel!"
    ) else (
        call "!LOG_CMD!" :log_error "Action '!_SB_ACT!' is not supported by legacy setup_windows.cmd in %TARGET_DIR%"
        exit /b 1
    )
) else if exist "%TARGET_DIR%\setup.ps1" (
    where powershell >nul 2>&1
    if not errorlevel 1 (
        set "COMMON_DIR=!LIBSCRIPT_ROOT_DIR!\engine\common"
        powershell -ExecutionPolicy Bypass -Command "& { . '!COMMON_DIR!\log.ps1'; . '!COMMON_DIR!\pkg_mgr.ps1'; & '%TARGET_DIR%\setup.ps1' }"
        set "SETUP_ERR=!errorlevel!"
    ) else (
        call "!LOG_CMD!" :log_warn "powershell.exe is not available on this host (ReactOS/minimal Win32); falling back to package manager for %TARGET_DIR%."
        set "SETUP_ERR=1"
    )
) else (
    call "!LOG_CMD!" :log_error "No setup script found in %TARGET_DIR%"
    exit /b 1
)

if "!SETUP_ERR!" equ "0" (
    if /i "!_SB_ACT!"=="install" (
        if exist "!VR_CMD!" call "!VR_CMD!" :libscript_write_install_receipt "!_SB_COMP!" "!EFFECTIVE_VARIANT!" "!_SB_VER!" "libscript" "" "libscript_!_SB_COMP!" "false" >nul 2>&1
    )
    exit /b 0
)

if not "%ACTION%"=="" (
    if /i not "%ACTION%"=="install" exit /b !SETUP_ERR!
)

if "%PACKAGE_NAME%"=="" set "PACKAGE_NAME=!_SB_COMP!"
if "%LIBSCRIPT_FORCE_SYSTEM_PKG_MGR%"=="1" exit /b !SETUP_ERR!
if defined _LS_ACTIVE_COMP_DEPS (
    call :_sb_str_contains "!_LS_ACTIVE_COMP_DEPS!" ":!PACKAGE_NAME!:"
    if not errorlevel 1 exit /b !SETUP_ERR!
)

call "!LOG_CMD!" :log_info "Native setup failed. Attempting package manager fallback for !PACKAGE_NAME!..."
set "_SB_SAVED_FORCE_SYS=%LIBSCRIPT_FORCE_SYSTEM_PKG_MGR%"
set "LIBSCRIPT_FORCE_SYSTEM_PKG_MGR=1"
set "STACK="
call "!PM_CMD!" :libscript_depends "!PACKAGE_NAME!"
set "_SB_FB_ERR=!errorlevel!"
set "LIBSCRIPT_FORCE_SYSTEM_PKG_MGR=!_SB_SAVED_FORCE_SYS!"
if "!_SB_FB_ERR!" equ "0" exit /b 0

exit /b !SETUP_ERR!

REM ## libscript_install_binary
REM Installs a downloaded binary into the component version directory and updates aliases.
:libscript_install_binary
set "src_path=%~1"
set "bin_name=%~2"
if "%PREFIX%"=="" (
    set "dest_dir=%USERPROFILE%\.local\bin"
) else (
    set "dest_dir=%PREFIX%"
)
if not exist "%dest_dir%" mkdir "%dest_dir%"
copy /y "%src_path%" "%SystemRoot%\" >nul 2>&1
if not errorlevel 1 (
    call "!LOG_CMD!" :log_info "%bin_name% installed to %SystemRoot%"
    exit /b 0
)
copy /y "%src_path%" "%dest_dir%\%bin_name%" >nul 2>&1
if not errorlevel 1 (
    call "!LOG_CMD!" :log_info "%bin_name% installed to %dest_dir%"
    echo.%PATH% | findstr /i /c:"%dest_dir%" >nul
    if errorlevel 1 (
        call "!LOG_CMD!" :log_warn "%dest_dir% is not in your PATH."
    )
    exit /b 0
)
call "!LOG_CMD!" :log_error "Failed to install %bin_name% to %dest_dir%"
exit /b 1

REM ## libscript_handle_generic_action
REM Delegates generic component lifecycle actions to versioning.cmd.
:libscript_handle_generic_action
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_handle_generic_action "%~1" "%~2" "%~3" "%~4" "%~5" "%~6" "%~7" "%~8" "%~9"
exit /b !errorlevel!
