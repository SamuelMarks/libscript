@echo off
REM # discover_runtimes.cmd
REM
REM ## Overview
REM Scans the host system to discover installed toolchains and runtimes (e.g., Python).
REM Checks standard system locations, PATH, and previous libscript installation paths.
REM
REM ## Usage
REM   call discover_runtimes.cmd [--json | --eval]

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

set "MODE=%~1"
if "%MODE%"=="" set "MODE=--eval"

set "PY_PATH="

REM ## discover_python
REM Probes for Python in standard PATH, Registry, and legacy libscript bundles.
call :discover_python

if "%MODE%"=="--json" (
    echo {
    echo   "python": {
    if defined PY_PATH (
        echo     "path": "!PY_PATH:\=\\!",
        echo     "found": true
    ) else (
        echo     "found": false
    )
    echo   }
    echo }
    exit /b 0
)

if "%MODE%"=="--eval" (
    if defined PY_PATH (
        echo python_path="%PY_PATH%"
    )
    exit /b 0
)

echo Usage: %0 [--json ^| --eval] >&2
exit /b 1

REM ## discover_python
REM Searches standard system paths for installed Python runtimes and reports their versions.
:discover_python
REM Try PATH
for %%P in (python.exe) do set "PY_PATH=%%~$PATH:P"
if defined PY_PATH exit /b 0

REM Try libscript bundled paths
set "COMMON_PATHS=C:\libscript\python\python.exe C:\Program Files\libscript\python\python.exe"
for %%P in (%COMMON_PATHS%) do (
    if exist "%%P" (
        set "PY_PATH=%%P"
        exit /b 0
    )
)
exit /b 0
