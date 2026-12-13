@echo off
REM # test.cmd
REM
REM ## Overview
REM Test suite for Bento Builder stack on Windows, verifying hypervisor components, BENTO_DIR and
REM RUBYLIB 2x idempotency, Bento DOS plugin presence, and idempotent DOS box build routing.
REM
REM ## Usage
REM call synthesis\distro\bento\test.cmd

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

echo === Checking Bento Builder environment ^& DOS plugin routing on Windows ===
set "TEST_TMP=!_LS_TMP!\ls_bento_bld_%RANDOM%_%RANDOM%"
if not exist "!TEST_TMP!\bento\lib\bento" mkdir "!TEST_TMP!\bento\lib\bento"
if not exist "!TEST_TMP!\bento\builds\build_complete" mkdir "!TEST_TMP!\bento\builds\build_complete"
if not exist "!TEST_TMP!\bin" mkdir "!TEST_TMP!\bin"

echo # gemspec> "!TEST_TMP!\bento\bento.gemspec"
echo # msdos> "!TEST_TMP!\bento\lib\bento\vagrant_msdos.rb"
echo # freedos> "!TEST_TMP!\bento\lib\bento\vagrant_freedos.rb"
echo MOCK-BOX> "!TEST_TMP!\bento\builds\build_complete\msdos-4.0-x86_64.qemu.box"
echo @exit /b 0> "!TEST_TMP!\bin\vagrant.cmd"

REM wincheck disable=CMD2013
set "BENTO_DIR=!TEST_TMP!\bento"
set "RUBYLIB="
set "STACK="
call "!SCRIPT_DIR!\env.cmd"
set "RUBYLIB_1=!RUBYLIB!"
set "STACK="
call "!SCRIPT_DIR!\env.cmd"
set "RUBYLIB_2=!RUBYLIB!"
if "!RUBYLIB_1!"=="" ( call :fail_test & exit /b !errorlevel! )
if not "!RUBYLIB_1!"=="!RUBYLIB_2!" ( call :fail_test & exit /b !errorlevel! )

set "ORIG_PATH=!PATH!"
set "_P_PADDED=;!PATH!;"
for %%B in ("!TEST_TMP!\bin") do (
    if /i "!_P_PADDED:;%%~B;=!"=="!_P_PADDED!" set "PATH=%%~B;!PATH!"
)
set "STACK="
call "!SCRIPT_DIR!\cli.cmd" build msdos-4.0 "--bento-dir=!TEST_TMP!\bento" > "!TEST_TMP!\bld.log" 2>&1
if errorlevel 1 ( call :fail_test & exit /b !errorlevel! )
findstr /C:"[SKIP] msdos-4.0 box already built" "!TEST_TMP!\bld.log" >nul
if errorlevel 1 ( call :fail_test & exit /b !errorlevel! )
set "PATH=!ORIG_PATH!"

if exist "!LIBSCRIPT_ROOT_DIR!\..\bento\bento.gemspec" (
    if not exist "!LIBSCRIPT_ROOT_DIR!\..\bento\lib\bento\vagrant_msdos.rb" ( call :fail_test & exit /b !errorlevel! )
    if not exist "!LIBSCRIPT_ROOT_DIR!\..\bento\lib\bento\vagrant_freedos.rb" ( call :fail_test & exit /b !errorlevel! )
)

if exist "!TEST_TMP!" rmdir /s /q "!TEST_TMP!" >nul 2>&1
echo === All Bento Builder checks completed successfully^^! ===
exit /b 0

REM ## fail_test
REM Cleans up temporary test directory and exits with status 1.
:fail_test
if defined ORIG_PATH set "PATH=!ORIG_PATH!"
if exist "!TEST_TMP!" rmdir /s /q "!TEST_TMP!" >nul 2>&1
echo [FAIL] Bento Builder Windows test failed. 1>&2
exit /b 1
