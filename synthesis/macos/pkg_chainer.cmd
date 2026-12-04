@echo off
:: # pkg_chainer.cmd
::
:: ## Overview
:: Windows Batch companion for the transactional macOS .pkg chainer supporting isolated LibScript and Homebrew/MacPorts distro variants.
::
:: ## Usage
:: call synthesis\macos\pkg_chainer.cmd --action <install|uninstall|status> --app-id <id> [--packages <list>] [--variant <mode>] [--pkg-mgr <brew|port>]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "ACTION=install"
set "APP_ID="
set "PACKAGES="
set "PKG_DIR=!LIBSCRIPT_ROOT_DIR!\dist\pkg"
set "STATE_ROOT=%TEMP%\libscript_macos_state"
if not "%LIBSCRIPT_STATE_ROOT%"=="" set "STATE_ROOT=%LIBSCRIPT_STATE_ROOT%"
set "SIMULATE_FAIL_ON="
set "PURGE_DATA=0"
set "DRY_RUN=0"
set "VARIANT_POLICY=libscript"
if defined LIBSCRIPT_VARIANT set "VARIANT_POLICY=!LIBSCRIPT_VARIANT!"
set "MACOS_PKG_MGR=brew"
if defined LIBSCRIPT_PKG_MGR set "MACOS_PKG_MGR=!LIBSCRIPT_PKG_MGR!"
goto :parse_args

:: ## parse_args
:: Parses CLI flags for the Windows companion macOS chainer.
:parse_args
if "%~1"=="" goto :dispatch
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="install" ( set "ACTION=install" & shift & goto :parse_args )
if /i "!_A!"=="uninstall" ( set "ACTION=uninstall" & shift & goto :parse_args )
if /i "!_A!"=="status" ( set "ACTION=status" & shift & goto :parse_args )
if /i "!_A!"=="--action" ( set "ACTION=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--action=" ( set "ACTION=!_A:~9!" & shift & goto :parse_args )
if /i "!_A!"=="--app-id" ( set "APP_ID=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,9!"=="--app-id=" ( set "APP_ID=!_A:~9!" & shift & goto :parse_args )
if /i "!_A!"=="--packages" ( set "PACKAGES=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,11!"=="--packages=" ( set "PACKAGES=!_A:~11!" & shift & goto :parse_args )
if /i "!_A!"=="--variant" ( set "VARIANT_POLICY=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--variant=" ( set "VARIANT_POLICY=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--prefer-distro" ( set "VARIANT_POLICY=distro" & shift & goto :parse_args )
if /i "!_A!"=="--choose-official" ( set "VARIANT_POLICY=distro" & shift & goto :parse_args )
if /i "!_A!"=="--prefer-libscript" ( set "VARIANT_POLICY=libscript" & shift & goto :parse_args )
if /i "!_A!"=="--pkg-mgr" ( set "MACOS_PKG_MGR=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--pkg-mgr=" ( set "MACOS_PKG_MGR=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--pkg-dir" ( set "PKG_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,10!"=="--pkg-dir=" ( set "PKG_DIR=!_A:~10!" & shift & goto :parse_args )
if /i "!_A!"=="--state-root" ( set "STATE_ROOT=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,13!"=="--state-root=" ( set "STATE_ROOT=!_A:~13!" & shift & goto :parse_args )
if /i "!_A!"=="--simulate-fail-on" ( set "SIMULATE_FAIL_ON=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,19!"=="--simulate-fail-on=" ( set "SIMULATE_FAIL_ON=!_A:~19!" & shift & goto :parse_args )
if /i "!_A!"=="--purge-data" ( set "PURGE_DATA=1" & shift & goto :parse_args )
if /i "!_A!"=="--dry-run" ( set "DRY_RUN=1" & shift & goto :parse_args )
echo [ERROR] Unknown option: !_A! 1>&2
exit /b 1

:: ## show_help
:: Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 --action ^<install^|uninstall^|status^> --app-id ^<id^> [--packages ^<list^>] [--variant ^<mode^>] [--pkg-mgr ^<brew^|port^>]
exit /b 0

:: ## dispatch
:: Routes execution to status, install, or uninstall subroutines.
:dispatch
if /i "!MACOS_PKG_MGR!"=="homebrew" set "MACOS_PKG_MGR=brew"
if /i "!MACOS_PKG_MGR!"=="macports" set "MACOS_PKG_MGR=port"
set "RECEIPTS_ROOT=!STATE_ROOT!\receipts"
set "TX_ROOT=!STATE_ROOT!\transactions"
set "INSTALLED_ROOT=!STATE_ROOT!\installed"
if not exist "!RECEIPTS_ROOT!" mkdir "!RECEIPTS_ROOT!" 2>nul
if not exist "!TX_ROOT!" mkdir "!TX_ROOT!" 2>nul
if not exist "!INSTALLED_ROOT!" mkdir "!INSTALLED_ROOT!" 2>nul

if /i "!ACTION!"=="status" goto :do_status
if /i "!ACTION!"=="install" goto :do_install
if /i "!ACTION!"=="uninstall" goto :do_uninstall
echo [ERROR] Unsupported action: !ACTION! 1>&2
exit /b 1

:: ## do_status
:: Prints active reference counts per component under RECEIPTS_ROOT.
:do_status
for /d %%D in ("!RECEIPTS_ROOT!\*") do (
    call :count_refs "%%~nxD"
    echo %%~nxD	refcount=!REF_CNT!
)
exit /b 0

:: ## resolve_comp_variant
:: Resolves effective variant (distro vs libscript) for component %1.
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

:: ## do_install
:: Executes transactional installation and reference-count registration.
:do_install
if "!APP_ID!"=="" ( echo [ERROR] --app-id is required. 1>&2 & exit /b 1 )
if "!PACKAGES!"=="" ( echo [ERROR] --packages is required. 1>&2 & exit /b 1 )
set "TX_FILE=!TX_ROOT!\!APP_ID!_%RANDOM%.log"
type nul > "!TX_FILE!"
set "_PKGS=!PACKAGES:,= !"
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

:: ## install_one
:: Installs or increments refcount for component %1.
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
            echo(installed_by=!APP_ID!>"!INSTALLED_ROOT!\!_C!\state.meta"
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

:: ## rollback_tx
:: Rolls back newly installed components while preserving PREEXISTING=1 entries.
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

:: ## do_uninstall
:: Decrements reference counts for APP_ID and removes unreferenced non-preexisting components.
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

:: ## count_refs
:: Counts *.ref files under RECEIPTS_ROOT\%1 into REF_CNT.
:count_refs
set "_CR_C=%~1"
set /a REF_CNT=0
if exist "!RECEIPTS_ROOT!\!_CR_C!" (
    for %%F in ("!RECEIPTS_ROOT!\!_CR_C!\*.ref") do set /a REF_CNT+=1
)
exit /b 0
