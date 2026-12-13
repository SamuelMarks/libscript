@echo off
REM # audit_shellcheck.cmd
REM ## Overview
REM Windows Batch companion for auditing POSIX shell (.sh and .githooks/pre-commit) scripts across the repository using shellcheck from _lib\toolchains\shellcheck, with automatic zero-PowerShell bootstrapping when shellcheck is absent from PATH.
REM ## Usage
REM devtools\audit\audit_shellcheck.cmd [--all | --staged | <file>...] [--severity <level>] [--exclude <rules>]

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
if "!LIBSCRIPT_SHELLCHECK_SEVERITY!"=="" set "LIBSCRIPT_SHELLCHECK_SEVERITY="
if "!LIBSCRIPT_SHELLCHECK_EXCLUDE!"=="" set "LIBSCRIPT_SHELLCHECK_EXCLUDE="
if "!SHELLCHECK_VERSION!"=="" set "SHELLCHECK_VERSION="
if "!LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB!"=="" set "LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB="

if /I "%~1"=="--worker-shard" (
    call :worker_shard_entry %*
    exit /b !errorlevel!
)

set "_SC_MODE=all"
set "_SC_SEV=%LIBSCRIPT_SHELLCHECK_SEVERITY%"
set "_SC_EXCL=%LIBSCRIPT_SHELLCHECK_EXCLUDE%"
set "_SC_TMP_BASE=%TEMP%"
if not "!_SC_TMP_BASE!"=="" if not exist "!_SC_TMP_BASE!" set "_SC_TMP_BASE="
if "!_SC_TMP_BASE!"=="" set "_SC_TMP_BASE=%TMP%"
if not "!_SC_TMP_BASE!"=="" if not exist "!_SC_TMP_BASE!" set "_SC_TMP_BASE="
if "!_SC_TMP_BASE!"=="" set "_SC_TMP_BASE=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_SC_TMP_BASE!" mkdir "!_SC_TMP_BASE!" >nul 2>&1
set "_SC_EXP_LIST=!_SC_TMP_BASE!\libscript_sc_exp_!RANDOM!_!RANDOM!.txt"
set "_SC_CAND_LIST=!_SC_TMP_BASE!\libscript_sc_cand_!RANDOM!_!RANDOM!.txt"
type nul > "!_SC_EXP_LIST!"
type nul > "!_SC_CAND_LIST!"
set "_SC_HELP=0"
call :parse_args %*
if "!_SC_HELP!"=="1" (
    call :show_help
    exit /b !errorlevel!
)
goto :args_done

REM ## parse_args
REM Parses CLI options and explicit target file paths.
:parse_args
if "%~1"=="" exit /b 0
if /I "%~1"=="-h" set "_SC_HELP=1"
if /I "%~1"=="--help" set "_SC_HELP=1"
if "%~1"=="/?" set "_SC_HELP=1"
if "%~1"=="-?" set "_SC_HELP=1"
if "!_SC_HELP!"=="1" exit /b 0
set "_SC_SH=1"
set "_SC_ARG=%~1"
if /I "%~1"=="--all" (
    set "_SC_MODE=all"
) else if /I "%~1"=="--staged" (
    set "_SC_MODE=staged"
) else if /I "%~1"=="-s" (
    set "_SC_SEV=%~2"
    set "_SC_SH=2"
) else if /I "%~1"=="--severity" (
    set "_SC_SEV=%~2"
    set "_SC_SH=2"
) else if /I "%~1"=="-e" (
    set "_SC_EXCL=%~2"
    set "_SC_SH=2"
) else if /I "%~1"=="--exclude" (
    set "_SC_EXCL=%~2"
    set "_SC_SH=2"
) else if /I "!_SC_ARG:~0,11!"=="--severity=" (
    set "_SC_SEV=!_SC_ARG:~11!"
) else if /I "!_SC_ARG:~0,10!"=="--exclude=" (
    set "_SC_EXCL=!_SC_ARG:~10!"
) else (
    set "_SC_MODE=explicit"
    echo.%~1>> "!_SC_EXP_LIST!"
)
shift
if "!_SC_SH!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays usage instructions and exits with status 0.
:show_help
del /f /q "!_SC_EXP_LIST!" "!_SC_CAND_LIST!" >nul 2>&1
echo Usage: devtools\audit\audit_shellcheck.cmd [--all ^| --staged ^| ^<file^>...] [--severity ^<level^>] [--exclude ^<rules^>]
echo Audits POSIX /bin/sh scripts using shellcheck ^(_lib\toolchains\shellcheck^).
exit /b 0

REM ## args_done
REM Collects candidate .sh and .githooks\pre-commit files and dispatches sharded shellcheck workers via parallel.cmd.
:args_done
echo === LibScript POSIX Shell Static Analysis Audit ^(shellcheck^) ===
set "_SC_REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
for /f "delims=" %%R in ('git rev-parse --show-toplevel 2^>nul') do (
    if exist "%%~fR" set "_SC_REPO_ROOT=%%~fR"
)

if /I "!_SC_MODE!"=="explicit" (
    for /f "usebackq delims=" %%F in ("!_SC_EXP_LIST!") do (
        call :maybe_append_explicit "%%F"
    )
) else if /I "!_SC_MODE!"=="staged" (
    pushd "!_SC_REPO_ROOT!" 2>nul
    for /f "delims=" %%F in ('git diff --no-ext-diff --no-renames --cached --name-only --diff-filter=ACM -- "*.sh" ".githooks/pre-commit" 2^>nul') do (
        call :maybe_append_repo_rel "%%F"
    )
    popd 2>nul
) else (
    set "_SC_RAW_LIST=!_SC_TMP_BASE!\libscript_sc_raw_!RANDOM!_!RANDOM!.txt"
    set "_SC_DEL_LIST=!_SC_TMP_BASE!\libscript_sc_del_!RANDOM!_!RANDOM!.txt"
    pushd "!_SC_REPO_ROOT!" 2>nul
    git ls-files --cached --others --exclude-standard -- "*.sh" ".githooks/pre-commit" > "!_SC_RAW_LIST!" 2>nul
    git ls-files --deleted -- "*.sh" ".githooks/pre-commit" > "!_SC_DEL_LIST!" 2>nul
    set "_SC_HAS_DEL=0"
    for %%Z in ("!_SC_DEL_LIST!") do if not "%%~zZ"=="" if not "%%~zZ"=="0" set "_SC_HAS_DEL=1"
    if "!_SC_HAS_DEL!"=="0" (
        findstr /V /I /R /C:"^node_modules[/\\]" /C:"[/\\]node_modules[/\\]" /C:"^\.git[/\\]" /C:"[/\\]\.git[/\\]" /C:"^tests_tmp[/\\]" /C:"[/\\]tests_tmp[/\\]" /C:"^cache[/\\]" /C:"[/\\]cache[/\\]" /C:"^build[/\\]" /C:"[/\\]build[/\\]" /C:"^gen[/\\]" /C:"[/\\]gen[/\\]" "!_SC_RAW_LIST!" > "!_SC_CAND_LIST!" 2>nul
    ) else (
        for /f "usebackq delims=" %%F in ("!_SC_RAW_LIST!") do (
            call :maybe_append_repo_rel "%%F"
        )
    )
    popd 2>nul
    del /f /q "!_SC_RAW_LIST!" "!_SC_DEL_LIST!" >nul 2>&1
)
del /f /q "!_SC_EXP_LIST!" >nul 2>&1

set "_SC_HAS_ANY=0"
if exist "!_SC_CAND_LIST!" (
    for %%Z in ("!_SC_CAND_LIST!") do if not "%%~zZ"=="" if not "%%~zZ"=="0" set "_SC_HAS_ANY=1"
)
if "!_SC_HAS_ANY!"=="0" (
    del /f /q "!_SC_CAND_LIST!" >nul 2>&1
    echo [PASS] No POSIX shell scripts matched for auditing.
    exit /b 0
)

call :ensure_shellcheck_bootstrapped
if errorlevel 1 (
    del /f /q "!_SC_CAND_LIST!" >nul 2>&1
    exit /b 1
)

set "SHELLCHECK_OPT_ARGS="
shellcheck --list-optional <nul 2>nul | findstr /C:"useless-use-of-cat" >nul 2>&1
if not errorlevel 1 set "SHELLCHECK_OPT_ARGS=-o useless-use-of-cat"

set "_SC_SAVED_ST=!STACK!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\parallel.cmd" :run_shards "!_SC_CAND_LIST!" "!THIS_FILE! --worker-shard"
set "_SC_RC=!ERRORLEVEL!"
set "STACK=!_SC_SAVED_ST!"
del /f /q "!_SC_CAND_LIST!" >nul 2>&1
if not "!_SC_RC!"=="0" exit /b 1
echo [PASS] All audited POSIX shell scripts pass shellcheck static analysis.
exit /b 0

REM ## maybe_append_repo_rel
REM Appends a repository-relative .sh or .githooks\pre-commit path if not in an excluded scratch directory.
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
if exist "!_SC_REPO_ROOT!\!_MAR_WIN!" (
    echo.!_MAR_N!>> "!_SC_CAND_LIST!"
)
exit /b 0

REM ## maybe_append_explicit
REM Appends an explicit CLI path if it ends with .sh or pre-commit and exists on disk.
:maybe_append_explicit
set "_MAE_P=%~1"
for %%E in ("!_MAE_P!") do (
    set "_MAE_EXT=%%~xE"
    set "_MAE_NM=%%~nxE"
)
if /I not "!_MAE_EXT!"==".sh" if /I not "!_MAE_NM!"=="pre-commit" exit /b 0
set "_MAE_WIN=!_MAE_P:/=\!"
if exist "!_SC_REPO_ROOT!\!_MAE_WIN!" (
    echo.!_MAE_P:\=/!>> "!_SC_CAND_LIST!"
    exit /b 0
)
if exist "!LIBSCRIPT_ROOT_DIR!\!_MAE_WIN!" (
    if exist "%ComSpec%" (
        for %%E in ("!LIBSCRIPT_ROOT_DIR!\!_MAE_WIN!") do echo.%%~fE>> "!_SC_CAND_LIST!"
    ) else (
        echo.!_MAE_P:\=/!>> "!_SC_CAND_LIST!"
    )
    exit /b 0
)
if exist "!_MAE_P!" (
    if exist "%ComSpec%" (
        for %%E in ("!_MAE_P!") do echo.%%~fE>> "!_SC_CAND_LIST!"
    ) else (
        set "_MAE_N=!_MAE_P:\=/!"
        if /I "!_MAE_N:~0,3!"=="C:/" set "_MAE_N=!_MAE_N:~2!"
        echo.!_MAE_N!>> "!_SC_CAND_LIST!"
    )
)
exit /b 0

REM ## load_shellcheck_env
REM Loads _lib\toolchains\shellcheck\env.cmd while preserving STACK state.
:load_shellcheck_env
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\shellcheck\env.cmd" (
    set "_SC_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\shellcheck\env.cmd" >nul 2>&1
    set "STACK=!_SC_SAVED_ST!"
)
exit /b 0

REM ## ensure_shellcheck_bootstrapped
REM Loads shellcheck env.cmd and auto-installs shellcheck via libscript.cmd if missing or non-functional.
:ensure_shellcheck_bootstrapped
call :load_shellcheck_env
where shellcheck >nul 2>&1
if not errorlevel 1 (
    shellcheck --version <nul >nul 2>&1
    if not errorlevel 1 exit /b 0
)
echo [BOOTSTRAP] shellcheck not found on PATH; installing via LibScript version manager... >&2
set "_SC_BOOT_VER=%SHELLCHECK_VERSION%"
if "!_SC_BOOT_VER!"=="" set "_SC_BOOT_VER=latest"
set "_SC_SAVED_ST=!STACK!"
set "_SC_SAVED_NRC=%LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB%"
set "LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB=1"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install shellcheck "!_SC_BOOT_VER!"
set "_SC_BRC=!ERRORLEVEL!"
set "LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB=!_SC_SAVED_NRC!"
set "STACK=!_SC_SAVED_ST!"
if not "!_SC_BRC!"=="0" (
    echo [ERROR] Failed to bootstrap shellcheck via LibScript version manager. >&2
    exit /b 1
)
call :load_shellcheck_env
where shellcheck >nul 2>&1
if errorlevel 1 (
    echo [ERROR] shellcheck binary still missing on PATH after bootstrap. >&2
    exit /b 1
)
shellcheck --version <nul >nul 2>&1
if errorlevel 1 (
    echo [ERROR] shellcheck binary failed version check after bootstrap. >&2
    exit /b 1
)
exit /b 0

REM ## worker_shard_entry
REM Processes one shard of POSIX shell script paths in pure Batch batches of 60 without PowerShell.
:worker_shard_entry
set "_WS_SHARD=%~2"
if "!_WS_SHARD!"=="" exit /b 0
if not exist "!_WS_SHARD!" exit /b 0
if "!_SC_REPO_ROOT!"=="" (
    set "_SC_REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
    for /f "delims=" %%R in ('git rev-parse --show-toplevel 2^>nul') do (
        if exist "%%~fR" set "_SC_REPO_ROOT=%%~fR"
    )
)
pushd "!_SC_REPO_ROOT!" 2>nul
call :load_shellcheck_env
if not defined SHELLCHECK_OPT_ARGS (
    set "SHELLCHECK_OPT_ARGS="
    shellcheck --list-optional <nul 2>nul | findstr /C:"useless-use-of-cat" >nul 2>&1
    if not errorlevel 1 set "SHELLCHECK_OPT_ARGS=-o useless-use-of-cat"
)
set "_WS_BASE=-s sh"
if not "!SHELLCHECK_OPT_ARGS!"=="" set "_WS_BASE=!_WS_BASE! !SHELLCHECK_OPT_ARGS!"
if not "!_SC_SEV!"=="" set "_WS_BASE=!_WS_BASE! -S !_SC_SEV!"
if not "!_SC_EXCL!"=="" set "_WS_BASE=!_WS_BASE! -e !_SC_EXCL!"
set "_WS_BATCH="
set /a "_WS_CNT=0"
set "_WS_FAIL=0"
for /f "usebackq delims=" %%B in ("!_WS_SHARD!") do (
    set "_WS_BATCH=!_WS_BATCH! "%%B""
    set /a "_WS_CNT+=1"
    if "!_WS_CNT!"=="60" (
        shellcheck !_WS_BASE! !_WS_BATCH! <nul
        if errorlevel 1 set "_WS_FAIL=1"
        set "_WS_BATCH="
        set /a "_WS_CNT=0"
    )
)
if not "!_WS_CNT!"=="0" (
    shellcheck !_WS_BASE! !_WS_BATCH! <nul
    if errorlevel 1 set "_WS_FAIL=1"
)
popd 2>nul
if "!_WS_FAIL!"=="1" exit /b 1
exit /b 0
