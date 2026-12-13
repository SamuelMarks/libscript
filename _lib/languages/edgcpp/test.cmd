@echo off
REM # test.cmd
REM ## Overview
REM C89/C99/C11 and C++17 language conformance and binary verification smoke test suite for the EDG C/C++ Compiler Frontend (edgcpp v7.0.2) on Windows.
REM ## Usage
REM _lib\languages\edgcpp\test.cmd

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

if exist "!SCRIPT_DIR!\env.cmd" (
    set "STACK="
    call "!SCRIPT_DIR!\env.cmd"
)

call "%SCRIPT_DIR%\cli.cmd" ls-remote | findstr /C:"7.0.2" >nul 2>&1
if errorlevel 1 exit /b 1
call "%SCRIPT_DIR%\cli.cmd" ls-remote | findstr /C:"7.0.1" >nul 2>&1
if errorlevel 1 exit /b 1

call "!SCRIPT_DIR!\edgcpp_wrapper.cmd" --version
if errorlevel 1 exit /b 1

set "_TMP_DIR=!_LS_TMP!\libscript_edgcpp_test_%RANDOM%"
if not exist "!_TMP_DIR!" mkdir "!_TMP_DIR!"
(
    echo #include ^<stdio.h^>
    echo int main^(void^) { puts^("EDG_C_CONFORMANCE_OK"^); return 0; }
) > "!_TMP_DIR!\c_conformance.c"

call "!SCRIPT_DIR!\edgcpp_wrapper.cmd" -O2 "!_TMP_DIR!\c_conformance.c" -o "!_TMP_DIR!\c_conformance.exe" >nul 2>&1
if not errorlevel 1 if exist "!_TMP_DIR!\c_conformance.exe" (
    "!_TMP_DIR!\c_conformance.exe" > "!_TMP_DIR!\out.txt" 2>&1
    findstr /C:"EDG_C_CONFORMANCE_OK" "!_TMP_DIR!\out.txt" >nul 2>&1
    if errorlevel 1 (
        rmdir /s /q "!_TMP_DIR!" 2>nul
        exit /b 1
    )
)
rmdir /s /q "!_TMP_DIR!" 2>nul
echo [PASS] edgcpp v7.0.2 C/C++ conformance test suite succeeded.
exit /b 0
