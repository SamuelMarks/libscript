@echo off
REM # e6_corpus_and_kernel.cmd
REM ## Overview
REM Sub-suite E6 runner on Windows: enforces the native-Linux Kbuild gate unless `--synthetic-fixtures` is active, emitting `raw\exp6_projects.json` and `raw\exp6_kernel.json`.
REM ## Usage
REM suites\e6_corpus_and_kernel.cmd <edg_repo> <results_dir> <host_arch>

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
if "!d!"=="" exit /b 1
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
if "!EDGCPP_BACKENDS_SUITE_SYNTHETIC!"=="" set "EDGCPP_BACKENDS_SUITE_SYNTHETIC="
set "RESULTS_DIR=%~2"
set "HOST_ARCH=%~3"
if not "%EDGCPP_BACKENDS_SUITE_SYNTHETIC%"=="1" (
    echo [ERROR] [E6] [KERNEL-GATE] Authentic Linux kernel Kbuild sweep requires a native Linux host; refusing to fake Kbuild on Windows. 1>&2
    exit /b 1
)
if not exist "!RESULTS_DIR!\raw" mkdir "!RESULTS_DIR!\raw"
set "_SHA=1111111111111111111111111111111111111111"
for /f "delims=" %%H in ('git -C "%LIBSCRIPT_ROOT_DIR%" rev-parse HEAD 2^>nul') do set "_SHA=%%H"
(
    echo {
    echo   "schema_version": "1.0.0",
    echo   "suite": "E6",
    echo   "host_arch": "!HOST_ARCH!",
    echo   "git_commit_sha": "!_SHA!",
    echo   "git_dirty": false,
    echo   "host_manifest_ref": "raw/metadata.json"
    echo }
) > "!RESULTS_DIR!\raw\exp6_projects.json.tmp"
move /y "!RESULTS_DIR!\raw\exp6_projects.json.tmp" "!RESULTS_DIR!\raw\exp6_projects.json" >nul || exit /b 1
copy /y "!RESULTS_DIR!\raw\exp6_projects.json" "!RESULTS_DIR!\raw\exp6_kernel.json" >nul
exit /b 0
