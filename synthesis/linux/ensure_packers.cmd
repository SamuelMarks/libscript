@echo off
:: # ensure_packers.cmd
::
:: ## Overview
:: Compiles and caches LibScript's zero-dependency ISO C11 cross-OS Linux binary package
:: packers (`ls-deb-pack.exe`, `ls-rpm-pack.exe`, `ls-apk-pack.exe`) on Windows.
::
:: ## Usage
:: call synthesis\linux\ensure_packers.cmd [--bin-dir <dir>] [--rebuild]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "LS_HOME=%LIBSCRIPT_HOME%"
if "!LS_HOME!"=="" set "LS_HOME=%USERPROFILE%\.libscript"
set "BIN_DIR=!LS_HOME!\linux-pkg\bin"
set "FORCE_REBUILD=0"
goto :parse_args

:: ## parse_args
:: Parses CLI options for ensure_packers.cmd.
:parse_args
if "%~1"=="" goto :args_done
if /I "%~1"=="--help" goto :show_help
if /I "%~1"=="-h" goto :show_help
if /I "%~1"=="/?" goto :show_help
if /I "%~1"=="--bin-dir" (
    set "BIN_DIR=%~2"
    shift & shift
    goto :parse_args
)
if /I "%~1"=="--rebuild" (
    set "FORCE_REBUILD=1"
    shift
    goto :parse_args
)
shift
goto :parse_args

:: ## show_help
:: Prints usage instructions for ensure_packers.cmd.
:show_help
echo Usage: ensure_packers.cmd [--bin-dir ^<dir^>] [--rebuild] [--help]
exit /b 0

:: ## args_done
:: Compiles all three C11 Linux package packers if needed.
:args_done
if not exist "!BIN_DIR!" mkdir "!BIN_DIR!"
if not exist "!LS_HOME!\bin" mkdir "!LS_HOME!\bin"

call :build_one "!SCRIPT_DIR!\src\deb_packer.c" "ls-deb-pack.exe"
if errorlevel 1 exit /b 1
call :build_one "!SCRIPT_DIR!\src\rpm_packer.c" "ls-rpm-pack.exe"
if errorlevel 1 exit /b 1
call :build_one "!SCRIPT_DIR!\src\apk_packer.c" "ls-apk-pack.exe"
if errorlevel 1 exit /b 1

echo(!BIN_DIR!
exit /b 0

:: ## build_one
:: Compiles a single C11 source file into an executable using gcc, clang, or cl.
:build_one
set "_SRC=%~1"
set "_EXE=!BIN_DIR!\%~2"
if "!FORCE_REBUILD!"=="0" (
    if exist "!_EXE!" exit /b 0
)
where gcc >nul 2>&1
if not errorlevel 1 (
    gcc -std=c11 -O2 -o "!_EXE!" "!_SRC!"
    if not errorlevel 1 (
        copy /Y "!_EXE!" "!LS_HOME!\bin\%~2" >nul 2>&1
        exit /b 0
    )
)
where clang >nul 2>&1
if not errorlevel 1 (
    clang -std=c11 -O2 -o "!_EXE!" "!_SRC!"
    if not errorlevel 1 (
        copy /Y "!_EXE!" "!LS_HOME!\bin\%~2" >nul 2>&1
        exit /b 0
    )
)
where cl >nul 2>&1
if not errorlevel 1 (
    cl /nologo /O2 /Fe:"!_EXE!" "!_SRC!" >nul 2>&1
    if not errorlevel 1 (
        copy /Y "!_EXE!" "!LS_HOME!\bin\%~2" >nul 2>&1
        exit /b 0
    )
)
if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install c latest >nul 2>&1
    where gcc >nul 2>&1
    if not errorlevel 1 (
        gcc -std=c11 -O2 -o "!_EXE!" "!_SRC!"
        if not errorlevel 1 (
            copy /Y "!_EXE!" "!LS_HOME!\bin\%~2" >nul 2>&1
            exit /b 0
        )
    )
)
echo [ERROR] No C11 compiler found to build %~2 >&2
exit /b 1
