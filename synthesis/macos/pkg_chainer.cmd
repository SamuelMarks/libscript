@echo off
REM # pkg_chainer.cmd
REM
REM ## Overview
REM Windows Batch companion for the transactional macOS .pkg chainer supporting isolated LibScript and Homebrew/MacPorts distro variants.
REM
REM ## Usage
REM call synthesis\macos\pkg_chainer.cmd --action <install|uninstall|status> --app-id <id> [--packages <list>] [--variant <mode>] [--pkg-mgr <brew|port>]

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
if "!LIBSCRIPT_STATE_ROOT!"=="" set "LIBSCRIPT_STATE_ROOT="
if "!LIBSCRIPT_VARIANT!"=="" set "LIBSCRIPT_VARIANT="
if "!LIBSCRIPT_PKG_MGR!"=="" set "LIBSCRIPT_PKG_MGR="
if "!LIBSCRIPT_MOCK_PREEXISTING!"=="" set "LIBSCRIPT_MOCK_PREEXISTING="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "ACTION=install"
set "APP_ID="
set "PACKAGES="
set "PKG_DIR=!LIBSCRIPT_ROOT_DIR!\dist\pkg"
set "STATE_ROOT=!_LS_TMP!\libscript_macos_state"
if not "!LIBSCRIPT_STATE_ROOT!"=="" set "STATE_ROOT=!LIBSCRIPT_STATE_ROOT!"
set "SIMULATE_FAIL_ON="
set "PURGE_DATA=0"
set "DRY_RUN=0"
set "VARIANT_POLICY=libscript"
if defined LIBSCRIPT_VARIANT set "VARIANT_POLICY=!LIBSCRIPT_VARIANT!"
set "MACOS_PKG_MGR=brew"
if defined LIBSCRIPT_PKG_MGR set "MACOS_PKG_MGR=!LIBSCRIPT_PKG_MGR!"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :dispatch

REM ## parse_args
REM Parses CLI flags for the Windows companion macOS chainer.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--help" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="/?" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="install" (
    set "ACTION=install"
) else if /i "!_A!"=="uninstall" (
    set "ACTION=uninstall"
) else if /i "!_A!"=="status" (
    set "ACTION=status"
) else if /i "!_A!"=="--action" (
    set "ACTION=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--action=" (
    set "ACTION=!_A:~9!"
) else if /i "!_A!"=="--app-id" (
    set "APP_ID=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--app-id=" (
    set "APP_ID=!_A:~9!"
) else if /i "!_A!"=="--packages" (
    set "PACKAGES=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--packages=" (
    set "PACKAGES=!_A:~11!"
) else if /i "!_A!"=="--variant" (
    set "VARIANT_POLICY=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--variant=" (
    set "VARIANT_POLICY=!_A:~10!"
) else if /i "!_A!"=="--prefer-distro" (
    set "VARIANT_POLICY=distro"
) else if /i "!_A!"=="--choose-official" (
    set "VARIANT_POLICY=distro"
) else if /i "!_A!"=="--prefer-libscript" (
    set "VARIANT_POLICY=libscript"
) else if /i "!_A!"=="--pkg-mgr" (
    set "MACOS_PKG_MGR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--pkg-mgr=" (
    set "MACOS_PKG_MGR=!_A:~10!"
) else if /i "!_A!"=="--pkg-dir" (
    set "PKG_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,10!"=="--pkg-dir=" (
    set "PKG_DIR=!_A:~10!"
) else if /i "!_A!"=="--state-root" (
    set "STATE_ROOT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,13!"=="--state-root=" (
    set "STATE_ROOT=!_A:~13!"
) else if /i "!_A!"=="--simulate-fail-on" (
    set "SIMULATE_FAIL_ON=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,19!"=="--simulate-fail-on=" (
    set "SIMULATE_FAIL_ON=!_A:~19!"
) else if /i "!_A!"=="--purge-data" (
    set "PURGE_DATA=1"
) else if /i "!_A!"=="--dry-run" (
    set "DRY_RUN=1"
) else (
    echo [ERROR] Unknown option: !_A! 1>&2
    exit /b 1
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 --action ^<install^|uninstall^|status^> --app-id ^<id^> [--packages ^<list^>] [--variant ^<mode^>] [--pkg-mgr ^<brew^|port^>]
exit /b 0

REM ## dispatch
REM Routes execution to status, install, or uninstall subroutines.
:dispatch
if /i "!MACOS_PKG_MGR!"=="homebrew" set "MACOS_PKG_MGR=brew"
if /i "!MACOS_PKG_MGR!"=="macports" set "MACOS_PKG_MGR=port"
set "RECEIPTS_ROOT=!STATE_ROOT!\receipts"
set "TX_ROOT=!STATE_ROOT!\transactions"
set "INSTALLED_ROOT=!STATE_ROOT!\installed"
if not exist "!RECEIPTS_ROOT!" mkdir "!RECEIPTS_ROOT!" 2>nul
if not exist "!TX_ROOT!" mkdir "!TX_ROOT!" 2>nul
if not exist "!INSTALLED_ROOT!" mkdir "!INSTALLED_ROOT!" 2>nul

if /i "!ACTION!"=="status" (
    call :do_status
    exit /b !errorlevel!
)
if /i "!ACTION!"=="install" (
    call :do_install
    exit /b !errorlevel!
)
if /i "!ACTION!"=="uninstall" (
    call :do_uninstall
    exit /b !errorlevel!
)
echo [ERROR] Unsupported action: !ACTION! 1>&2
exit /b 1

REM ## do_status
REM Prints active reference counts per component under RECEIPTS_ROOT.
:do_status
for /d %%D in ("!RECEIPTS_ROOT!\*") do (
    call :count_refs "%%~nxD"
    echo %%~nxD	refcount=!REF_CNT!
)
exit /b 0

REM ## resolve_comp_variant
REM Resolves effective variant (distro vs libscript) for component %1.
:resolve_comp_variant
set "_RCV_C=%~1"
set "EFF_COMP_VAR=libscript"
if /i "!VARIANT_POLICY!"=="distro" set "EFF_COMP_VAR=distro"
if /i "!VARIANT_POLICY!"=="official" set "EFF_COMP_VAR=distro"
if /i "!VARIANT_POLICY!"=="distro-backing" (
    for %%B in (postgres postgresql mysql mariadb redis valkey mongodb meilisearch rabbitmq memcached) do (
        if /i "!_RCV_C!"=="%%B" set "EFF_COMP_VAR=distro"
    )
)
if /i "!VARIANT_POLICY!"=="distro-runtimes" (
    for %%R in (python nodejs node go rust ruby java php) do (
        if /i "!_RCV_C!"=="%%R" set "EFF_COMP_VAR=distro"
    )
)
exit /b 0

REM ## do_install
REM Executes transactional installation and reference-count registration.
:do_install
if "!APP_ID!"=="" ( echo [ERROR] --app-id is required. 1>&2 & exit /b 1 )
if "!PACKAGES!"=="" ( echo [ERROR] --packages is required. 1>&2 & exit /b 1 )
set "TX_FILE=!TX_ROOT!\!APP_ID!_%RANDOM%.log"
type nul > "!TX_FILE!"
set "_PKGS="
if defined PACKAGES set "_PKGS=!PACKAGES:,= !"
for %%C in (!_PKGS!) do (
    call :install_one "%%C"
    if errorlevel 1 (
        call :rollback_tx "!TX_FILE!"
        exit /b 1
    )
)
echo COMMITTED>>"!TX_FILE!"
echo [PASS] Chainer transaction committed cleanly.
exit /b 0

REM ## install_one
REM Installs or increments refcount for component %1.
:install_one
set "_C=%~1"
call :resolve_comp_variant "!_C!"
call :count_refs "!_C!"
set "_PRE=0"
if not "!REF_CNT!"=="0" set "_PRE=1"
if "%LIBSCRIPT_MOCK_PREEXISTING%"=="1" set "_PRE=1"
if /i "!_C!"=="!SIMULATE_FAIL_ON!" (
    echo [ERROR] Simulated failure triggered on component: !_C! 1>&2
    exit /b 1
)
echo(!_C!^|!_PRE!^|!EFF_COMP_VAR!>>"!TX_FILE!"
if "!DRY_RUN!"=="1" (
    echo [DRY-RUN] ^(!MACOS_PKG_MGR!^) install !_C! ^(variant=!EFF_COMP_VAR!, preexisting=!_PRE!^)
) else (
    if "!EFF_COMP_VAR!"=="libscript" (
        if "!_PRE!"=="0" (
            if not exist "!INSTALLED_ROOT!\!_C!" mkdir "!INSTALLED_ROOT!\!_C!" 2>nul
            if not exist "!STATE_ROOT!\data\!_C!" mkdir "!STATE_ROOT!\data\!_C!" 2>nul
            set "_CAND_PKG=virtual"
            for %%P in ("!PKG_DIR!\libscript-!_C!-*.pkg") do if exist "%%~fP" set "_CAND_PKG=%%~fP"
            (
                echo installed_by=!APP_ID!
                echo pkg=!_CAND_PKG!
                echo variant=libscript
            ) > "!INSTALLED_ROOT!\!_C!\state.meta"
        ) else (
            echo [REUSE] Component !_C! is already installed ^(PREEXISTING=1^)
        )
    ) else (
        echo [INFO] Distro component !_C! managed via !MACOS_PKG_MGR! ^(no duplicate /opt/libscript/!_C! staged^)
    )
    if not exist "!RECEIPTS_ROOT!\!_C!" mkdir "!RECEIPTS_ROOT!\!_C!" 2>nul
    (
        echo app_id=!APP_ID!
        echo variant=!EFF_COMP_VAR!
        echo pkg_mgr=!MACOS_PKG_MGR!
        echo preexisting=!_PRE!
    ) > "!RECEIPTS_ROOT!\!_C!\!APP_ID!.ref"
)
call :count_refs "!_C!"
echo [OK] Registered !APP_ID! -^> !_C! ^(variant=!EFF_COMP_VAR!, refcount=!REF_CNT!^)
exit /b 0

REM ## rollback_tx
REM Rolls back newly installed components while preserving PREEXISTING=1 entries.
:rollback_tx
set "_TXF=%~1"
echo [ROLLBACK] Reversing failed transaction journal: !_TXF! 1>&2
for /f "usebackq tokens=1,2 delims=|" %%A in ("!_TXF!") do (
    del /f /q "!RECEIPTS_ROOT!\%%A\!APP_ID!.ref" 2>nul
    if "%%B"=="1" (
        echo [ROLLBACK-KEEP] Preserving preexisting component %%A 1>&2
    ) else (
        call :count_refs "%%A"
        if "!REF_CNT!"=="0" rmdir /s /q "!INSTALLED_ROOT!\%%A" 2>nul
    )
)
echo ROLLED_BACK>>"!_TXF!"
exit /b 0

REM ## do_uninstall
REM Decrements reference counts for APP_ID and removes unreferenced non-preexisting components.
:do_uninstall
if "!APP_ID!"=="" ( echo [ERROR] --app-id is required. 1>&2 & exit /b 1 )
for /d %%D in ("!RECEIPTS_ROOT!\*") do (
    if exist "%%~fD\!APP_ID!.ref" (
        set "_REF_PRE=0"
        for /f "usebackq tokens=1,2 delims==" %%K in ("%%~fD\!APP_ID!.ref") do (
            if /i "%%K"=="preexisting" set "_REF_PRE=%%L"
        )
        del /f /q "%%~fD\!APP_ID!.ref" 2>nul
        call :count_refs "%%~nxD"
        if not "!REF_CNT!"=="0" (
            echo [KEEP] Shared component %%~nxD retained ^(refcount=!REF_CNT!^)
        ) else if "!_REF_PRE!"=="1" (
            rmdir "%%~fD" 2>nul
            echo [SAFEGUARD] Preserved preexisting component %%~nxD on host.
        ) else (
            rmdir /s /q "!INSTALLED_ROOT!\%%~nxD" 2>nul
            rmdir "%%~fD" 2>nul
            if "!PURGE_DATA!"=="1" rmdir /s /q "!STATE_ROOT!\data\%%~nxD" 2>nul
            echo [REMOVED] Component %%~nxD uninstalled ^(refcount=0^)
        )
    )
)
echo [PASS] Uninstalled !APP_ID! component references cleanly.
exit /b 0

REM ## count_refs
REM Counts *.ref files under RECEIPTS_ROOT\%1 into REF_CNT.
:count_refs
set "_CR_C=%~1"
set /a REF_CNT=0
if exist "!RECEIPTS_ROOT!\!_CR_C!" (
    for %%F in ("!RECEIPTS_ROOT!\!_CR_C!\*.ref") do set /a REF_CNT+=1
)
exit /b 0
