@echo off
REM # audit_cmd.cmd
REM ## Overview
REM Windows Batch companion for auditing .cmd and .bat scripts across the repository using wincheck from _lib\toolchains\win-cmd-rs, with automatic zero-PowerShell bootstrapping when wincheck is absent from PATH.
REM ## Usage
REM devtools\audit\audit_cmd.cmd [--all | --staged | <file>...] [--severity <level>] [--dialect <dialect>] [--format <fmt>] [--exclude <rules>] [--include <rules>]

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
if "!LIBSCRIPT_WINCHECK_SEVERITY!"=="" set "LIBSCRIPT_WINCHECK_SEVERITY="
if "!LIBSCRIPT_WINCHECK_DIALECT!"=="" set "LIBSCRIPT_WINCHECK_DIALECT="
if "!LIBSCRIPT_WINCHECK_FORMAT!"=="" set "LIBSCRIPT_WINCHECK_FORMAT="
if "!LIBSCRIPT_WINCHECK_EXCLUDE!"=="" set "LIBSCRIPT_WINCHECK_EXCLUDE="
if "!LIBSCRIPT_WINCHECK_INCLUDE!"=="" set "LIBSCRIPT_WINCHECK_INCLUDE="
if "!WIN_CMD_RS_VERSION!"=="" set "WIN_CMD_RS_VERSION="
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="
if "!LIBSCRIPT_FORCE_OFFLINE!"=="" set "LIBSCRIPT_FORCE_OFFLINE="

if /I "%~1"=="--worker-shard" (
    call :worker_shard_entry %*
    exit /b !errorlevel!
)

set "_AC_MODE=all"
set "_AC_SEV=%LIBSCRIPT_WINCHECK_SEVERITY%"
if "!_AC_SEV!"=="" set "_AC_SEV=style"
set "_AC_DIA=%LIBSCRIPT_WINCHECK_DIALECT%"
if "!_AC_DIA!"=="" set "_AC_DIA=cmd"
set "_AC_FMT=%LIBSCRIPT_WINCHECK_FORMAT%"
if "!_AC_FMT!"=="" set "_AC_FMT=tty"
set "_AC_EXCL=%LIBSCRIPT_WINCHECK_EXCLUDE%"
set "_AC_INCL=%LIBSCRIPT_WINCHECK_INCLUDE%"
set "_AC_TMP_BASE=%TEMP%"
if not "!_AC_TMP_BASE!"=="" if not exist "!_AC_TMP_BASE!" set "_AC_TMP_BASE="
if "!_AC_TMP_BASE!"=="" set "_AC_TMP_BASE=%TMP%"
if not "!_AC_TMP_BASE!"=="" if not exist "!_AC_TMP_BASE!" set "_AC_TMP_BASE="
if "!_AC_TMP_BASE!"=="" set "_AC_TMP_BASE=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_AC_TMP_BASE!" mkdir "!_AC_TMP_BASE!" >nul 2>&1
set "_AC_EXP_LIST=!_AC_TMP_BASE!\libscript_ac_exp_!RANDOM!_!RANDOM!.txt"
set "_AC_CAND_LIST=!_AC_TMP_BASE!\libscript_ac_cand_!RANDOM!_!RANDOM!.txt"
type nul > "!_AC_EXP_LIST!"
type nul > "!_AC_CAND_LIST!"
set "_AC_HELP=0"
call :parse_args %*
if "!_AC_HELP!"=="1" (
    call :show_help
    exit /b !errorlevel!
)
goto :args_done

REM ## parse_args
REM Parses CLI options and explicit target file paths.
:parse_args
if "%~1"=="" exit /b 0
if /I "%~1"=="-h" set "_AC_HELP=1"
if /I "%~1"=="--help" set "_AC_HELP=1"
if "%~1"=="/?" set "_AC_HELP=1"
if "%~1"=="-?" set "_AC_HELP=1"
if "!_AC_HELP!"=="1" exit /b 0
set "_AC_SH=1"
set "_AC_ARG=%~1"
if /I "%~1"=="--all" (
    set "_AC_MODE=all"
) else if /I "%~1"=="--staged" (
    set "_AC_MODE=staged"
) else if /I "%~1"=="-s" (
    set "_AC_SEV=%~2"
    set "_AC_SH=2"
) else if /I "%~1"=="--severity" (
    set "_AC_SEV=%~2"
    set "_AC_SH=2"
) else if /I "%~1"=="-d" (
    set "_AC_DIA=%~2"
    set "_AC_SH=2"
) else if /I "%~1"=="--dialect" (
    set "_AC_DIA=%~2"
    set "_AC_SH=2"
) else if /I "%~1"=="-f" (
    set "_AC_FMT=%~2"
    set "_AC_SH=2"
) else if /I "%~1"=="--format" (
    set "_AC_FMT=%~2"
    set "_AC_SH=2"
) else if /I "%~1"=="-e" (
    set "_AC_EXCL=%~2"
    set "_AC_SH=2"
) else if /I "%~1"=="--exclude" (
    set "_AC_EXCL=%~2"
    set "_AC_SH=2"
) else if /I "%~1"=="-i" (
    set "_AC_INCL=%~2"
    set "_AC_SH=2"
) else if /I "%~1"=="--include" (
    set "_AC_INCL=%~2"
    set "_AC_SH=2"
) else if /I "!_AC_ARG:~0,11!"=="--severity=" (
    set "_AC_SEV=!_AC_ARG:~11!"
) else if /I "!_AC_ARG:~0,10!"=="--dialect=" (
    set "_AC_DIA=!_AC_ARG:~10!"
) else if /I "!_AC_ARG:~0,9!"=="--format=" (
    set "_AC_FMT=!_AC_ARG:~9!"
) else if /I "!_AC_ARG:~0,10!"=="--exclude=" (
    set "_AC_EXCL=!_AC_ARG:~10!"
) else if /I "!_AC_ARG:~0,10!"=="--include=" (
    set "_AC_INCL=!_AC_ARG:~10!"
) else (
    set "_AC_MODE=explicit"
    echo.%~1>> "!_AC_EXP_LIST!"
)
shift
if "!_AC_SH!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays usage instructions and exits with status 0.
:show_help
del /f /q "!_AC_EXP_LIST!" "!_AC_CAND_LIST!" >nul 2>&1
echo Usage: devtools\audit\audit_cmd.cmd [--all ^| --staged ^| ^<file^>...] [--exclude ^<rules^>]
echo Audits Windows Batch ^(.cmd and .bat^) scripts using wincheck ^(all lints enabled by default^).
exit /b 0

REM ## args_done
REM Collects candidate .cmd and .bat files and dispatches sharded wincheck workers via parallel.cmd.
:args_done
echo === LibScript Windows Batch ^(.cmd / .bat^) Static Analysis Audit ^(wincheck^) ===

if /I "!_AC_MODE!"=="explicit" (
    for /f "usebackq delims=" %%F in ("!_AC_EXP_LIST!") do (
        call :maybe_append_explicit "%%F"
    )
) else if /I "!_AC_MODE!"=="staged" (
    pushd "!LIBSCRIPT_ROOT_DIR!" 2>nul
    for /f "delims=" %%F in ('git diff --no-ext-diff --cached --name-only --diff-filter=ACM -- "*.cmd" "*.bat" 2^>nul') do (
        call :maybe_append_repo_rel "%%F"
    )
    popd 2>nul
) else (
    set "_AC_RAW_LIST=!_AC_TMP_BASE!\libscript_ac_raw_!RANDOM!_!RANDOM!.txt"
    set "_AC_DEL_LIST=!_AC_TMP_BASE!\libscript_ac_del_!RANDOM!_!RANDOM!.txt"
    pushd "!LIBSCRIPT_ROOT_DIR!" 2>nul
    git ls-files --cached --others --exclude-standard -- "*.cmd" "*.bat" > "!_AC_RAW_LIST!" 2>nul
    git ls-files --deleted -- "*.cmd" "*.bat" > "!_AC_DEL_LIST!" 2>nul
    set "_AC_HAS_DEL=0"
    for %%Z in ("!_AC_DEL_LIST!") do if not "%%~zZ"=="" if not "%%~zZ"=="0" set "_AC_HAS_DEL=1"
    if "!_AC_HAS_DEL!"=="0" (
        findstr /V /I /R /C:"^node_modules[/\\]" /C:"[/\\]node_modules[/\\]" /C:"^\.git[/\\]" /C:"[/\\]\.git[/\\]" /C:"^tests_tmp[/\\]" /C:"[/\\]tests_tmp[/\\]" /C:"^cache[/\\]" /C:"[/\\]cache[/\\]" /C:"^build[/\\]" /C:"[/\\]build[/\\]" /C:"^gen[/\\]" /C:"[/\\]gen[/\\]" "!_AC_RAW_LIST!" > "!_AC_CAND_LIST!" 2>nul
    ) else (
        for /f "usebackq delims=" %%F in ("!_AC_RAW_LIST!") do (
            call :maybe_append_repo_rel "%%F"
        )
    )
    popd 2>nul
    del /f /q "!_AC_RAW_LIST!" "!_AC_DEL_LIST!" >nul 2>&1
)
del /f /q "!_AC_EXP_LIST!" >nul 2>&1

set "_AC_HAS_ANY=0"
if exist "!_AC_CAND_LIST!" (
    for %%Z in ("!_AC_CAND_LIST!") do if not "%%~zZ"=="" if not "%%~zZ"=="0" set "_AC_HAS_ANY=1"
)
if "!_AC_HAS_ANY!"=="0" (
    del /f /q "!_AC_CAND_LIST!" >nul 2>&1
    echo [PASS] No .cmd or .bat scripts matched for auditing.
    exit /b 0
)

call :ensure_wincheck_bootstrapped
if errorlevel 1 (
    del /f /q "!_AC_CAND_LIST!" >nul 2>&1
    exit /b 1
)

set "_AC_SAVED_ST=!STACK!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\parallel.cmd" :run_shards "!_AC_CAND_LIST!" "!THIS_FILE! --worker-shard"
set "_AC_RC=!ERRORLEVEL!"
set "STACK=!_AC_SAVED_ST!"
del /f /q "!_AC_CAND_LIST!" >nul 2>&1
if not "!_AC_RC!"=="0" exit /b 1
echo [PASS] All audited Windows Batch ^(.cmd / .bat^) scripts pass wincheck static analysis.
exit /b 0

REM ## maybe_append_repo_rel
REM Appends a repository-relative .cmd/.bat path if not in an excluded scratch directory.
:maybe_append_repo_rel
set "_MAR_REL=%~1"
set "_MAR_N=!_MAR_REL:\=/!"
if /I "!_MAR_N:~0,13!"=="node_modules/" exit /b 0
if not "!_MAR_N:/node_modules/=!"=="!_MAR_N!" exit /b 0
if /I "!_MAR_N:~0,5!"==".git/" exit /b 0
if not "!_MAR_N:/.git/=!"=="!_MAR_N!" exit /b 0
if /I "!_MAR_N:~0,10!"=="tests_tmp/" exit /b 0
if not "!_MAR_N:/tests_tmp/=!"=="!_MAR_N!" exit /b 0
if /I "!_MAR_N:~0,6!"=="cache/" exit /b 0
if not "!_MAR_N:/cache/=!"=="!_MAR_N!" exit /b 0
if /I "!_MAR_N:~0,6!"=="build/" exit /b 0
if not "!_MAR_N:/build/=!"=="!_MAR_N!" exit /b 0
if /I "!_MAR_N:~0,4!"=="gen/" exit /b 0
if not "!_MAR_N:/gen/=!"=="!_MAR_N!" exit /b 0
set "_MAR_WIN=!_MAR_N:/=\!"
if exist "!LIBSCRIPT_ROOT_DIR!\!_MAR_WIN!" (
    echo.!_MAR_N!>> "!_AC_CAND_LIST!"
)
exit /b 0

REM ## maybe_append_explicit
REM Appends an explicit CLI path if it ends with .cmd or .bat and exists on disk.
:maybe_append_explicit
set "_MAE_P=%~1"
for %%E in ("!_MAE_P!") do set "_MAE_EXT=%%~xE"
if /I not "!_MAE_EXT!"==".cmd" if /I not "!_MAE_EXT!"==".bat" exit /b 0
set "_MAE_WIN=!_MAE_P:/=\!"
if exist "!LIBSCRIPT_ROOT_DIR!\!_MAE_WIN!" (
    echo.!_MAE_P:\=/!>> "!_AC_CAND_LIST!"
    exit /b 0
)
if exist "!_MAE_P!" (
    if exist "%ComSpec%" (
        for %%E in ("!_MAE_P!") do echo.%%~fE>> "!_AC_CAND_LIST!"
    ) else (
        set "_MAE_N=!_MAE_P:\=/!"
        if /I "!_MAE_N:~0,3!"=="C:/" set "_MAE_N=!_MAE_N:~2!"
        echo.!_MAE_N!>> "!_AC_CAND_LIST!"
    )
)
exit /b 0

REM ## ensure_wincheck_bootstrapped
REM Loads win-cmd-rs env.cmd and auto-installs wincheck via libscript.cmd if missing.
:ensure_wincheck_bootstrapped
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\win-cmd-rs\env.cmd" (
    set "_AC_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\win-cmd-rs\env.cmd" >nul 2>&1
    set "STACK=!_AC_SAVED_ST!"
)
set "_NEED_WC_BOOT=1"
where wincheck >nul 2>&1
if not errorlevel 1 (
    set "_AC_VER_STR="
    for /f "delims=" %%V in ('wincheck --version ^<nul 2^>nul') do set "_AC_VER_STR=%%V"
    if not "!_AC_VER_STR!"=="" (
        if "!_AC_VER_STR: 0.0.1=!"=="!_AC_VER_STR!" set "_NEED_WC_BOOT=0"
        if not "%WIN_CMD_RS_VERSION%"=="" set "_NEED_WC_BOOT=0"
        if "%LIBSCRIPT_OFFLINE%"=="1" set "_NEED_WC_BOOT=0"
        if "%LIBSCRIPT_FORCE_OFFLINE%"=="1" set "_NEED_WC_BOOT=0"
        if "!_NEED_WC_BOOT!"=="1" echo [BOOTSTRAP] Upgrading wincheck from 0.0.1 to latest via LibScript win-cmd-rs component... >&2
    ) else (
        echo [BOOTSTRAP] wincheck not found on PATH; installing via LibScript win-cmd-rs component... >&2
    )
) else (
    echo [BOOTSTRAP] wincheck not found on PATH; installing via LibScript win-cmd-rs component... >&2
)
if "!_NEED_WC_BOOT!"=="0" exit /b 0
set "_AC_BOOT_VER=%WIN_CMD_RS_VERSION%"
if "!_AC_BOOT_VER!"=="" set "_AC_BOOT_VER=latest"
set "_AC_SAVED_ST=!STACK!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install win-cmd-rs "!_AC_BOOT_VER!"
set "_AC_BRC=!ERRORLEVEL!"
set "STACK=!_AC_SAVED_ST!"
if not "!_AC_BRC!"=="0" (
    echo [ERROR] Failed to bootstrap wincheck via LibScript win-cmd-rs. >&2
    exit /b 1
)
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\win-cmd-rs\env.cmd" (
    set "_AC_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\win-cmd-rs\env.cmd" >nul 2>&1
    set "STACK=!_AC_SAVED_ST!"
)
where wincheck >nul 2>&1
if errorlevel 1 (
    echo [ERROR] wincheck binary still missing on PATH after win-cmd-rs bootstrap. >&2
    exit /b 1
)
wincheck --version <nul >nul 2>&1
if errorlevel 1 (
    echo [ERROR] wincheck binary failed version check after win-cmd-rs bootstrap. >&2
    exit /b 1
)
exit /b 0

REM ## worker_shard_entry
REM Processes one shard of .cmd/.bat paths in pure Batch batches of 50 without PowerShell.
:worker_shard_entry
set "_WS_SHARD=%~2"
if "!_WS_SHARD!"=="" exit /b 0
if not exist "!_WS_SHARD!" exit /b 0
pushd "!LIBSCRIPT_ROOT_DIR!" 2>nul
if "!_AC_SEV!"=="" set "_AC_SEV=style"
if "!_AC_DIA!"=="" set "_AC_DIA=cmd"
if "!_AC_FMT!"=="" set "_AC_FMT=tty"
set "_WS_BASE=--severity !_AC_SEV! --dialect !_AC_DIA! --format !_AC_FMT!"
if not "!_AC_EXCL!"=="" set "_WS_BASE=!_WS_BASE! --exclude !_AC_EXCL!"
if not "!_AC_INCL!"=="" set "_WS_BASE=!_WS_BASE! --include !_AC_INCL!"
set "_WS_BATCH="
set /a "_WS_CNT=0"
set "_WS_FAIL=0"
for /f "usebackq delims=" %%B in ("!_WS_SHARD!") do (
    set "_WS_BATCH=!_WS_BATCH! "%%B""
    set /a "_WS_CNT+=1"
    if "!_WS_CNT!"=="50" (
        wincheck !_WS_BASE! !_WS_BATCH! <nul
        if errorlevel 1 set "_WS_FAIL=1"
        set "_WS_BATCH="
        set /a "_WS_CNT=0"
    )
)
if not "!_WS_CNT!"=="0" (
    wincheck !_WS_BASE! !_WS_BATCH! <nul
    if errorlevel 1 set "_WS_FAIL=1"
)
popd 2>nul
if "!_WS_FAIL!"=="1" exit /b 1
exit /b 0
