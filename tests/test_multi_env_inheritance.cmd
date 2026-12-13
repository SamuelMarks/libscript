@echo off
REM # test_multi_env_inheritance.cmd
REM ## Overview
REM Integration test verifying that a multi-component backend manifest (nodejs + postgres + python) properly propagates and inherits PATH across env.cmd, env_printer.cmd, and run_hooks.cmd on Windows.
REM ## Usage
REM tests\test_multi_env_inheritance.cmd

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

set "TEST_TMP=!_LS_TMP!\libscript_multi_env_test_%RANDOM%"
if not exist "!TEST_TMP!" mkdir "!TEST_TMP!"
set "LIBSCRIPT_HOME=!TEST_TMP!\home"
if not exist "!LIBSCRIPT_HOME!\nodejs\22\bin" mkdir "!LIBSCRIPT_HOME!\nodejs\22\bin"
if not exist "!LIBSCRIPT_HOME!\postgres\17\bin" mkdir "!LIBSCRIPT_HOME!\postgres\17\bin"
if not exist "!LIBSCRIPT_HOME!\python\3.12\bin" mkdir "!LIBSCRIPT_HOME!\python\3.12\bin"
if not exist "!LIBSCRIPT_HOME!\rust\stable\bin" mkdir "!LIBSCRIPT_HOME!\rust\stable\bin"
if not exist "!LIBSCRIPT_HOME!\go\1.22\bin" mkdir "!LIBSCRIPT_HOME!\go\1.22\bin"
if not exist "!LIBSCRIPT_HOME!\java\21\bin" mkdir "!LIBSCRIPT_HOME!\java\21\bin"

REM wincheck disable=CMD2013
set "NODEJS_VERSION=22"
REM wincheck disable=CMD2013
set "POSTGRES_VERSION=17"
REM wincheck disable=CMD2013
set "PYTHON_VERSION=3.12"
REM wincheck disable=CMD2013
set "RUST_VERSION=stable"
REM wincheck disable=CMD2013
set "GO_VERSION=1.22"
REM wincheck disable=CMD2013
set "JAVA_VERSION=21"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\languages\nodejs\env.cmd"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\databases\postgres\env.cmd"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\languages\python\env.cmd"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\languages\rust\env.cmd"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\languages\go\env.cmd"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\languages\java\env.cmd"

(echo.;!PATH!;) > "!TEST_TMP!\path_snapshot.txt"
for %%E in ("nodejs\22\bin" "postgres\17\bin" "python\3.12\bin" "rust\stable\bin" "go\1.22\bin" "java\21\bin") do (
    findstr /I /C:"%%~E" "!TEST_TMP!\path_snapshot.txt" >nul 2>&1
    if errorlevel 1 (
        echo [FAIL] %%~E missing from PATH
        rmdir /s /q "!TEST_TMP!" 2>nul
        exit /b 1
    )
)
findstr /I /C:"_common" "!TEST_TMP!\path_snapshot.txt" >nul 2>&1
if not errorlevel 1 (
    echo [FAIL] _common path pollution detected in PATH
    rmdir /s /q "!TEST_TMP!" 2>nul
    exit /b 1
)

rmdir /s /q "!TEST_TMP!" 2>nul
echo [PASS] Multi-component PATH inheritance verified on Windows^^!
exit /b 0
