@echo off
REM # test.cmd
REM ## Overview
REM Smoke validation and idempotent dry-run + LaTeX synthesis check for the `gemma-4-sql` experiment plugin on Windows.
REM ## Usage
REM test.cmd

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
REM Validates suite.json and executes dry-run + render-latex smoke verification.
:root_found
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\experiments\engine.cmd" validate "gemma-4-sql" >nul
if errorlevel 1 exit /b !errorlevel!
set "_smoke_tmp=!_LS_TMP!\gemma_4_sql_smoke_%RANDOM%"
if not exist "!_smoke_tmp!" mkdir "!_smoke_tmp!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\experiments\gemma-4-sql\benchmark_experiments.cmd" --dry-run "--repo-dir=!_smoke_tmp!" "--results-dir=!_smoke_tmp!\out" >nul
if errorlevel 1 ( rmdir /s /q "!_smoke_tmp!" >nul 2>&1 & exit /b 1 )
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\experiments\gemma-4-sql\benchmark_experiments.cmd" --render-latex "--repo-dir=!_smoke_tmp!" "--results-dir=!_smoke_tmp!\out" >nul
if errorlevel 1 ( rmdir /s /q "!_smoke_tmp!" >nul 2>&1 & exit /b 1 )
if not exist "!_smoke_tmp!\out\comparison_summary.json" ( rmdir /s /q "!_smoke_tmp!" >nul 2>&1 & exit /b 1 )
if not exist "!_smoke_tmp!\out\generated_metrics.tex" ( rmdir /s /q "!_smoke_tmp!" >nul 2>&1 & exit /b 1 )
rmdir /s /q "!_smoke_tmp!" >nul 2>&1
exit /b 0
