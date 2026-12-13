@echo off
REM # test_experiment_harness.cmd
REM ## Overview
REM Windows unit test suite for `experiments\_common\harness.cmd` verifying SIGPLAN `RULE-1` through `RULE-7`.
REM ## Usage
REM tests\test_experiment_harness.cmd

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
if "!d!"=="" exit /b 1
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "_W=!_LS_TMP!\test_exp_harness_%RANDOM%"
if not exist "!_W!" mkdir "!_W!"
(
    echo 90
    echo 10
    echo 50
) > "!_W!\s.txt"
call "%LIBSCRIPT_ROOT_DIR%\experiments\_common\harness.cmd" :libscript_exp_compute_stats "!_W!\s.txt" "!_W!\stats.json"
if errorlevel 1 exit /b 1
findstr /R /C:".median_p50_ns.: 50" "!_W!\stats.json" >nul 2>&1
if errorlevel 1 exit /b 1
REM wincheck disable=CMD2013
set "LIBSCRIPT_BENCH_FAKE_TRANSLATED_ISA=1"
call "%LIBSCRIPT_ROOT_DIR%\experiments\_common\harness.cmd" :libscript_exp_assert_native_isa
if not errorlevel 1 exit /b 1
REM wincheck disable=CMD2013
set "LIBSCRIPT_BENCH_FAKE_TRANSLATED_ISA=0"
call "%LIBSCRIPT_ROOT_DIR%\experiments\_common\harness.cmd" :libscript_exp_assert_native_isa
if errorlevel 1 exit /b 1
echo   DLL Name: KERNEL32.dll> "!_W!\pe.txt"
call "%LIBSCRIPT_ROOT_DIR%\experiments\_common\harness.cmd" :libscript_exp_audit_pe_dependents "--from-text" "!_W!\pe.txt" "!_W!\pe.json" || exit /b 1
findstr /R /C:".pure_win32_subsystem.: true" "!_W!\pe.json" >nul 2>&1 || exit /b 1
echo   DLL Name: KERNEL32.dll> "!_W!\pe.txt"
call "%LIBSCRIPT_ROOT_DIR%\experiments\_common\harness.cmd" :libscript_exp_audit_pe_dependents "--from-text" "!_W!\pe.txt" "!_W!\pe.json" || exit /b 1
findstr /R /C:".pure_win32_subsystem.: true" "!_W!\pe.json" >nul 2>&1 || exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\experiments\_common\harness.cmd" :libscript_exp_compute_median_stddev "!_W!\s.txt" "!_W!\bad_opt.json" "50" "-O0" "-O2" >nul 2>&1
if not errorlevel 1 exit /b 1
rmdir /s /q "!_W!" >nul 2>&1
echo [PASS] Windows SIGPLAN RULE-1..RULE-7 harness tests succeeded^^!
exit /b 0
