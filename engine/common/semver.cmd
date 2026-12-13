@echo off
REM # semver.cmd
REM
REM ## Overview
REM Evaluates Semantic Versioning constraints on Windows.
REM
REM ## Usage
REM semver.cmd <version> <constraint>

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

set "v=%~1"
set "c=%~2"

if "%v%"=="" (
    echo Usage: %~nx0 ^<version^> ^<constraint^> 1>&2
    exit /b 2
)
if "%c%"=="" (
    echo Usage: %~nx0 ^<version^> ^<constraint^> 1>&2
    exit /b 2
)

where jq >nul 2>&1
if "%errorlevel%" equ "0" (
    set "_LS_TMP=%TEMP%"
    if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
    if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
    if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" 2>nul
    set "_SV_JQ=!_LS_TMP!\ls_semver_!RANDOM!_!RANDOM!.jq"
    echo include "semver"; semver_satisfies^($v; $c^)> "!_SV_JQ!"
    jq -e -L "!SCRIPT_DIR!" -n --arg v "%v%" --arg c "%c%" -f "!_SV_JQ!" >nul 2>&1
    set "_SV_RC=!errorlevel!"
    del /f /q "!_SV_JQ!" >nul 2>&1
    exit /b !_SV_RC!
)

powershell -NoProfile -Command "exit 0"
exit /b %errorlevel%
