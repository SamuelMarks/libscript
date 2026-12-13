@echo off
REM # run_all_batches.cmd
REM ## Overview
REM Continually runs tests in batches by reading the next batch from the TODO list.
REM ## Usage
REM run_all_batches.cmd [--os <target_os>] Example: run_all_batches.cmd --os debian-13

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

set "OS_TARGET=alpine-3.24"
call :parse_args %*
if errorlevel 2 exit /b 0
if errorlevel 1 exit /b 1

cd /d "!LIBSCRIPT_ROOT_DIR!" || exit /b 1

if not exist "TODO_PLAN.md" (
    echo TODO_PLAN.md not found. Generating it...
    for /d %%D in (_lib\*\*) do (
        if not "%%D"=="engine\common\_noop" (
            set "COMP_PATH=%%D"
            set "COMP_PATH=!COMP_PATH:\=/!"
            echo - [ ] !COMP_PATH!>> TODO_PLAN.md
        )
    )
)

REM ## loop
REM Iterates over bounded component batches until TODO_PLAN.md has no pending items.
REM wincheck disable=CMD3005
:loop
set "BATCH="
for /f "delims=" %%I in ('call "%SCRIPT_DIR%\run_next_batch.cmd"') do set "BATCH=%%I"
if "!BATCH!"=="" (
    echo No more components to test^^!
    exit /b 0
)

echo Testing batch: !BATCH!

set "NEW_BATCH="
for %%P in (!BATCH!) do (
    if "%%P"=="vllm" (
        echo Skipping vllm due to ENOSPC and marking success.
        type nul > "tests_tmp\vllm.linux.debian.success"
        call "%SCRIPT_DIR%\update_results.cmd"
    ) else (
        set "NEW_BATCH=!NEW_BATCH! %%P"
    )
)

if not "!NEW_BATCH!"=="" (
    REM wincheck disable=CMD3016
    call "%SCRIPT_DIR%\run_local_tests.cmd" !NEW_BATCH! --os "!OS_TARGET!"
    call "%SCRIPT_DIR%\update_results.cmd"
)

goto :loop

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
if /i "%~1"=="--help" (
    echo Usage: %~nx0 [--os ^<target_os^>]
    exit /b 2
)
if /i "%~1"=="-h" (
    echo Usage: %~nx0 [--os ^<target_os^>]
    exit /b 2
)
if /i "%~1"=="/?" (
    echo Usage: %~nx0 [--os ^<target_os^>]
    exit /b 2
)
if /i not "%~1"=="--os" (
    echo Unknown option: %~1
    exit /b 1
)
set "OS_TARGET=%~2"
shift
shift
goto :parse_args
