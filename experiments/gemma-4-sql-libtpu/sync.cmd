@echo off
REM # sync.cmd
REM ## Overview
REM Idempotently synchronizes LibScript, `SamuelMarks/gemma-4-sql`, and optional `SamuelMarks/libtpu-rs` to Cloud TPU VM workers on Windows.
REM ## Usage
REM sync.cmd [--repo-dir=<dir>] [--dry-run]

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
if exist "!d!\libscript.cmd" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
if exist "!d!\ROOT" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" ( echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2 & exit /b 1 )
goto :find_root

REM ## root_found
REM Parses CLI options and syncs repositories to TPU_NAME.
:root_found
if "!GEMMA_4_SQL_REPO_DIR!"=="" set "GEMMA_4_SQL_REPO_DIR="
if "!GEMMA_4_SQL_DRY_RUN!"=="" set "GEMMA_4_SQL_DRY_RUN="
if "!TPU_NAME!"=="" set "TPU_NAME="
if "!LIBTPU_RS_REPO_DIR!"=="" set "LIBTPU_RS_REPO_DIR="
set "REPO_DIR=!GEMMA_4_SQL_REPO_DIR!"
if "!REPO_DIR!"=="" set "REPO_DIR=%CD%"
set "DRY_RUN_FLAG=!GEMMA_4_SQL_DRY_RUN!"
if "!DRY_RUN_FLAG!"=="" set "DRY_RUN_FLAG=0"
call :parse_args %*
goto :do_sync

REM ## parse_args
REM Parses CLI arguments for sync.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_a=%~1"
set "_SHIFT=1"
if "!_a:~0,11!"=="--repo-dir=" (
    set "REPO_DIR=!_a:~11!"
) else if /i "!_a!"=="--repo-dir" (
    set "REPO_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_a!"=="--dry-run" (
    set "DRY_RUN_FLAG=1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## do_sync
REM Synchronizes libscript, workspace, and optional libtpu-rs repositories.
:do_sync
for %%I in ("!REPO_DIR!") do set "REPO_DIR=%%~fI"
if "!DRY_RUN_FLAG!"=="1" (
    echo [SYNC] Verified gemma-4-sql-libtpu workspace !REPO_DIR! ^(dry-run^).
    exit /b 0
)
if "!TPU_NAME!"=="" (
    echo [SYNC] Verified local gemma-4-sql-libtpu workspace !REPO_DIR!.
    exit /b 0
)
set "_cli=%LIBSCRIPT_ROOT_DIR%\infrastructure\providers\gcp-tpu-vm\cli.cmd"
call "!_cli!" sync-repo "!TPU_NAME!" "%LIBSCRIPT_ROOT_DIR%" "libscript" --all-workers
if errorlevel 1 exit /b !errorlevel!
call "!_cli!" sync-repo "!TPU_NAME!" "!REPO_DIR!" "workspace" --all-workers
if errorlevel 1 exit /b !errorlevel!
if not "!LIBTPU_RS_REPO_DIR!"=="" (
    if exist "!LIBTPU_RS_REPO_DIR!" (
        call "!_cli!" sync-repo "!TPU_NAME!" "!LIBTPU_RS_REPO_DIR!" "libtpu-rs" --all-workers
        if errorlevel 1 exit /b !errorlevel!
    )
)
exit /b 0
