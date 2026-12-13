@echo off
REM # precommit_dance.cmd
REM ## Overview
REM Runs the pre-commit hook dance in CI to ensure code quality on Windows.
REM ## Usage
REM Execute this script without arguments.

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

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)
if "%~1"=="/?" (call :help & exit /b !errorlevel!)
if "%~1"=="-?" (call :help & exit /b !errorlevel!)
goto :main

REM ## help
REM Displays usage instructions.
:help
echo Usage: %~nx0
echo Runs the pre-commit hook dance in CI to ensure code quality on Windows.
exit /b 0

REM ## main
REM Executes pre-commit hooks dance in CI environment.
:main
echo ^>^>^> RUNNING PRE-COMMIT DANCE ^<^<^<

REM Ensure we run from the git repository root
cd /d "%LIBSCRIPT_ROOT_DIR%"

REM Stage all tracked files so the pre-commit hook thinks they are staged
git add -u

REM Run the pre-commit script across the repository
call .githooks\pre-commit.cmd --all
if "%ERRORLEVEL%" neq "0" (
    echo Error: The pre-commit hook failed with exit code !ERRORLEVEL!.
    exit /b 1
)

REM Check if anything changed in index or working tree
git diff --no-ext-diff --cached --exit-code
if "%ERRORLEVEL%" neq "0" (
    echo Error: The pre-commit hook modified staged files. Please run the pre-commit hook locally and commit the changes.
    git status --short -uno
    exit /b 1
)
git diff --no-ext-diff --exit-code
if "%ERRORLEVEL%" neq "0" (
    echo Error: The pre-commit hook modified working tree files. Please run the pre-commit hook locally and commit the changes.
    git status --short -uno
    exit /b 1
)

echo Pre-commit dance completed successfully.
exit /b 0
