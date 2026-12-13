@echo off
REM # test_scheduler_translations.cmd
REM ## Overview
REM Verifies payload.json compilation and 6-verb lifecycle across K8s (with Marathon-equivalent PaaS controller), Apache Mesos + Marathon, Nomad, Native Inits, Slurm/Ray, and XPK on Windows.
REM ## Usage
REM tests\test_scheduler_translations.cmd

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

for %%S in (kubernetes mesos nomad native xpk slurm_ray) do (
    for %%V in (compile submit status logs stop destroy) do (
        call "%LIBSCRIPT_ROOT_DIR%\workloads\engine.cmd" %%V "%LIBSCRIPT_ROOT_DIR%\workloads\payloads\ai\vllm\payload.json" --scheduler %%S >nul
        if errorlevel 1 exit /b 1
    )
)
echo [PASS] Tier 4 scheduler translations verified across K8s (Marathon-equivalent), Mesos+Marathon, Nomad, Native, XPK, and Slurm/Ray.
exit /b 0
