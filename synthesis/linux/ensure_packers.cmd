@echo off
REM # ensure_packers.cmd
REM
REM ## Overview
REM Compiles and caches LibScript's zero-dependency ISO C11 cross-OS Linux binary package
REM packers (`ls-deb-pack.exe`, `ls-rpm-pack.exe`, `ls-apk-pack.exe`) on Windows.
REM
REM ## Usage
REM call synthesis\linux\ensure_packers.cmd [--bin-dir <dir>] [--rebuild]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
set "LS_HOME=!LIBSCRIPT_HOME!"
if "!LS_HOME!"=="" set "LS_HOME=%USERPROFILE%\.libscript"
set "BIN_DIR=!LS_HOME!\linux-pkg\bin"
set "FORCE_REBUILD=0"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
call :args_done
exit /b !ERRORLEVEL!

REM ## parse_args
REM Parses CLI options for ensure_packers.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_N=%~2"
set "_SHIFT=1"
call :parse_one_arg
if "!_SHOW_HELP!"=="1" exit /b 0
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## parse_one_arg
REM Evaluates a single CLI token (_A and optional _N) for ensure_packers.cmd.
:parse_one_arg
if not defined _A exit /b 0
if /I "!_A!"=="--help" ( set "_SHOW_HELP=1" & exit /b 0 )
if /I "!_A!"=="-h" ( set "_SHOW_HELP=1" & exit /b 0 )
if /I "!_A!"=="/?" ( set "_SHOW_HELP=1" & exit /b 0 )
if /I "!_A!"=="--bin-dir" ( set "BIN_DIR=!_N!" & set "_SHIFT=2" & exit /b 0 )
if /I "!_A!"=="--rebuild" ( set "FORCE_REBUILD=1" & exit /b 0 )
exit /b 0

REM ## show_help
REM Prints usage instructions for ensure_packers.cmd.
:show_help
echo Usage: ensure_packers.cmd [--bin-dir ^<dir^>] [--rebuild] [--help]
exit /b 0

REM ## args_done
REM Compiles all three C11 Linux package packers if needed.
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

REM ## build_one
REM Compiles a single C11 source file into an executable using gcc, clang, or cl.
:build_one
set "_SRC=%~1"
set "_EXE=!BIN_DIR!\%~2"
if "!FORCE_REBUILD!"=="0" (
    if exist "!_EXE!" exit /b 0
)
where gcc >nul 2>&1
if not errorlevel 1 (
    gcc "-std=c11" -O2 -o "!_EXE!" "!_SRC!"
    if not errorlevel 1 (
        copy /Y "!_EXE!" "!LS_HOME!\bin\%~2" >nul 2>&1
        exit /b 0
    )
)
where clang >nul 2>&1
if not errorlevel 1 (
    clang "-std=c11" -O2 -o "!_EXE!" "!_SRC!"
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
        gcc "-std=c11" -O2 -o "!_EXE!" "!_SRC!"
        if not errorlevel 1 (
            copy /Y "!_EXE!" "!LS_HOME!\bin\%~2" >nul 2>&1
            exit /b 0
        )
    )
)
echo [ERROR] No C11 compiler found to build %~2 >&2
exit /b 1
