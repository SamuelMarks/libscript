@echo off
REM # test.cmd
REM ## Overview
REM Test suite for the tokei component on Windows verifying version and JSON SLOC output.
REM
REM ## Usage
REM _lib\utilities\tokei\test.cmd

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

call "!SCRIPT_DIR!\env.cmd"
tokei --version
if errorlevel 1 exit /b 1
set "_TK_TMP=!_LS_TMP!\libscript_tokei_smoke_%RANDOM%"
if not exist "!_TK_TMP!" mkdir "!_TK_TMP!"
echo fn main() {} > "!_TK_TMP!\main.rs"
tokei --output json "!_TK_TMP!" > "!_TK_TMP!\out.json"
findstr /I /C:"Rust" "!_TK_TMP!\out.json" >nul 2>&1
set "_TK_RC=!errorlevel!"
rmdir /s /q "!_TK_TMP!" >nul 2>&1
exit /b !_TK_RC!
