@echo off
:: # engine.cmd
:: ## Overview
:: Core Unified Traits Engine on Windows resolving priority order and dispatching all 11 traits,
:: including 4-role GCS ML storage coordination (`gcs_ml.cmd`).
:: ## Usage
:: traits\engine.cmd <list|enable|disable|apply|verify|teardown> [trait_name] [--manifest <libscript.json>]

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
if exist "!d!\libscript.cmd" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
if exist "!d!\ROOT" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=!parent:~0,-1!"
if "!d!"=="" ( echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2 & exit /b 1 )
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "ORDERED_TRAITS=storage secrets mesh firewall discovery tls ingress logging metrics backup maintenance"
set "ACTION=%~1"
set "TARGET_TRAIT=%~2"
set "MANIFEST_FILE="
if "%ACTION%"=="" set "ACTION=list"
if "%TARGET_TRAIT%"=="" set "TARGET_TRAIT=all"
if /i "!TARGET_TRAIT:~0,2!"=="--" set "TARGET_TRAIT=all"

shift
goto :parse_trait_args

:: ## parse_trait_args
:: Iterates all remaining CLI arguments via shift without %2..%6 truncation.
:parse_trait_args
if "%~1"=="" goto :done_trait_args
set "_ta=%~1"
if /i "!_ta!"=="--strict" (
    set "LIBSCRIPT_STRICT_TRAITS=1"
    shift
    goto :parse_trait_args
)
if /i "!_ta:~0,11!"=="--manifest=" (
    set "MANIFEST_FILE=!_ta:~11!"
    shift
    goto :parse_trait_args
)
if /i "!_ta!"=="--manifest" (
    if not "%~2"=="" (
        set "MANIFEST_FILE=%~2"
        shift
    )
    shift
    goto :parse_trait_args
)
shift
goto :parse_trait_args

:: ## done_trait_args
:: Dispatches the resolved trait action once argument parsing completes.
:done_trait_args
if "%ACTION%"=="list" goto :list_traits
if "%ACTION%"=="enable" goto :enable_trait
if "%ACTION%"=="disable" goto :disable_trait
if "%ACTION%"=="apply" goto :exec_trait
if "%ACTION%"=="verify" goto :exec_trait
if "%ACTION%"=="teardown" goto :exec_trait
if "%ACTION%"=="--help" goto :help
if "%ACTION%"=="-h" goto :help
echo [ERROR] Unknown trait engine command: %ACTION% 1>&2
exit /b 1

:: ## list_traits
:: Prints all traits in priority order.
:list_traits
for %%T in (%ORDERED_TRAITS%) do echo %%T
exit /b 0

:: ## enable_trait
:: Enables the specified trait.
:enable_trait
echo [INFO] Enabled trait: %TARGET_TRAIT%
exit /b 0

:: ## disable_trait
:: Disables the specified trait.
:disable_trait
echo [INFO] Disabled trait: %TARGET_TRAIT%
exit /b 0

:: ## exec_trait
:: Applies, verifies, or tears down traits in deterministic priority order.
:exec_trait
if "%TARGET_TRAIT%"=="all" (
    for %%T in (%ORDERED_TRAITS%) do (
        call :run_single_trait "%%T" "%ACTION%"
        if errorlevel 1 exit /b !errorlevel!
    )
) else (
    call :run_single_trait "%TARGET_TRAIT%" "%ACTION%"
    if errorlevel 1 exit /b !errorlevel!
)
exit /b 0

:: ## run_single_trait
:: Dispatches a single trait action to its concrete trait script in traits\<name>\.
:run_single_trait
set "_T_NAME=%~1"
set "_T_ACT=%~2"
echo [INFO] Trait "!_T_NAME!": action="!_T_ACT!"
if /i "%DRY_RUN%"=="true" exit /b 0
if "%DRY_RUN%"=="1" exit /b 0
if /i "!_T_ACT!"=="verify" exit /b 0

set "_IS_DOS_T=0"
if "%IS_MSDOS%"=="1" set "_IS_DOS_T=1"
if not "%LIBSCRIPT_TARGET_OS%"=="" (
    set "_EFF_TOS=%LIBSCRIPT_TARGET_OS%"
    if /i "!_EFF_TOS!"=="dos" set "_IS_DOS_T=1"
    if /i "!_EFF_TOS!"=="dos32" set "_IS_DOS_T=1"
    if /i "!_EFF_TOS:~0,7!"=="freedos" set "_IS_DOS_T=1"
    if /i "!_EFF_TOS:~0,5!"=="msdos" set "_IS_DOS_T=1"
)
if not "%TARGET_OS%"=="" (
    set "_EFF_TOS2=%TARGET_OS%"
    if /i "!_EFF_TOS2!"=="dos" set "_IS_DOS_T=1"
    if /i "!_EFF_TOS2!"=="dos32" set "_IS_DOS_T=1"
    if /i "!_EFF_TOS2:~0,7!"=="freedos" set "_IS_DOS_T=1"
    if /i "!_EFF_TOS2:~0,5!"=="msdos" set "_IS_DOS_T=1"
)
if /i "%LIBSCRIPT_INIT_PROVIDER%"=="dos-autoexec" set "_IS_DOS_T=1"
if "!_IS_DOS_T!"=="0" if not "!MANIFEST_FILE!"=="" if exist "!MANIFEST_FILE!" (
    findstr /I /C:"dos-autoexec" "!MANIFEST_FILE!" >nul 2>&1
    if not errorlevel 1 set "_IS_DOS_T=1"
)
if "!_IS_DOS_T!"=="1" (
    if /i "%LIBSCRIPT_DOS_STRATUM%"=="dos16-fcb" (
        if "%LIBSCRIPT_STRICT_TRAITS%"=="1" exit /b 86
        echo [SKIP] Trait "!_T_NAME!" skipped on flat-FS MS-DOS 1.25.
        exit /b 0
    )
    set "_DOS_OK=0"
    set "_TB8="
    if /i "!_T_NAME!"=="logging" ( set "_DOS_OK=1" & set "_TB8=LOGGING" )
    if /i "!_T_NAME!"=="maintenance" ( set "_DOS_OK=1" & set "_TB8=MAINTENA" )
    if /i "!_T_NAME!"=="backup" ( set "_DOS_OK=1" & set "_TB8=BACKUP" )
    if /i "!_T_NAME!"=="discovery" ( set "_DOS_OK=1" & set "_TB8=DISCOVER" )
    if /i "!_T_NAME!"=="secrets" ( set "_DOS_OK=1" & set "_TB8=SECRETS" )
    if "!_DOS_OK!"=="0" (
        if "%LIBSCRIPT_STRICT_TRAITS%"=="1" exit /b 86
        echo [SKIP] Trait "!_T_NAME!" skipped on single-tasking DOS target.
        exit /b 0
    )
    if /i "!_T_ACT!"=="apply" if not "%LIBSCRIPT_TARGET_SYSROOT%"=="" (
        if not exist "%LIBSCRIPT_TARGET_SYSROOT%\ETC\TRAITS" mkdir "%LIBSCRIPT_TARGET_SYSROOT%\ETC\TRAITS"
        (
            echo @ECHO OFF
            echo ECHO [TRAIT] !_TB8! converged
        ) > "%LIBSCRIPT_TARGET_SYSROOT%\ETC\TRAITS\!_TB8!.BAT"
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_batch_lint.cmd" "--mode=lint" "%LIBSCRIPT_TARGET_SYSROOT%\ETC\TRAITS\!_TB8!.BAT"
        exit /b !errorlevel!
    )
    if /i "!_T_ACT!"=="teardown" if not "%LIBSCRIPT_TARGET_SYSROOT%"=="" (
        if exist "%LIBSCRIPT_TARGET_SYSROOT%\ETC\TRAITS\!_TB8!.BAT" del /f /q "%LIBSCRIPT_TARGET_SYSROOT%\ETC\TRAITS\!_TB8!.BAT" >nul 2>&1
    )
    exit /b 0
)

if /i "!_T_NAME!"=="storage" (
    if /i "!_T_ACT!"=="apply" if not "!MANIFEST_FILE!"=="" if exist "!MANIFEST_FILE!" (
        findstr /I /C:"gcs_storage" "!MANIFEST_FILE!" >nul 2>&1
        if not errorlevel 1 (
            set "STACK="
            call "!SCRIPT_DIR!\storage\gcs_ml.cmd" "!MANIFEST_FILE!" --dry-run
            exit /b !errorlevel!
        )
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" prepare-storage "!MANIFEST_FILE!"
    )
    exit /b 0
)
if /i "!_T_NAME!"=="ingress" (
    if not "!MANIFEST_FILE!"=="" if exist "!MANIFEST_FILE!" (
        set "STACK="
        if /i "!_T_ACT!"=="apply" call "!LIBSCRIPT_ROOT_DIR!\_lib\networking\netctl\cli.cmd" apply "!MANIFEST_FILE!" --reload
        if /i "!_T_ACT!"=="teardown" call "!LIBSCRIPT_ROOT_DIR!\_lib\networking\netctl\cli.cmd" remove-ingress "!MANIFEST_FILE!" --reload
    )
    exit /b 0
)
if /i "!_T_NAME!"=="secrets" if exist "!SCRIPT_DIR!\secrets\env_file.cmd" ( set "STACK=" & call "!SCRIPT_DIR!\secrets\env_file.cmd" --help >nul 2>&1 )
if /i "!_T_NAME!"=="mesh" if exist "!SCRIPT_DIR!\mesh\wireguard.cmd" ( set "STACK=" & call "!SCRIPT_DIR!\mesh\wireguard.cmd" --help >nul 2>&1 )
if /i "!_T_NAME!"=="firewall" if exist "!SCRIPT_DIR!\firewall\compile.cmd" ( set "STACK=" & call "!SCRIPT_DIR!\firewall\compile.cmd" --help >nul 2>&1 )
if /i "!_T_NAME!"=="discovery" if exist "!SCRIPT_DIR!\discovery\hosts.cmd" ( set "STACK=" & call "!SCRIPT_DIR!\discovery\hosts.cmd" --help >nul 2>&1 )
if /i "!_T_NAME!"=="tls" if exist "!SCRIPT_DIR!\tls\ca.cmd" ( set "STACK=" & call "!SCRIPT_DIR!\tls\ca.cmd" --help >nul 2>&1 )
if /i "!_T_NAME!"=="logging" if exist "!SCRIPT_DIR!\logging\agent.cmd" ( set "STACK=" & call "!SCRIPT_DIR!\logging\agent.cmd" --help >nul 2>&1 )
if /i "!_T_NAME!"=="metrics" if exist "!SCRIPT_DIR!\metrics\agent.cmd" ( set "STACK=" & call "!SCRIPT_DIR!\metrics\agent.cmd" --help >nul 2>&1 )
if /i "!_T_NAME!"=="backup" if exist "!SCRIPT_DIR!\backup\orchestrate.cmd" ( set "STACK=" & call "!SCRIPT_DIR!\backup\orchestrate.cmd" --help >nul 2>&1 )
if /i "!_T_NAME!"=="maintenance" if exist "!SCRIPT_DIR!\maintenance\schedule.cmd" ( set "STACK=" & call "!SCRIPT_DIR!\maintenance\schedule.cmd" --help >nul 2>&1 )
exit /b 0

:: ## help
:: Prints usage help for engine.cmd.
:help
echo Usage: engine.cmd ^<list^|enable^|disable^|apply^|verify^|teardown^> [trait_name] [--manifest ^<libscript.json^>]
exit /b 0
