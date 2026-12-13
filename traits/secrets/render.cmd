@echo off
REM # render.cmd
REM ## Overview
REM Delegates safe template rendering to engine\common\envsubst_safe.cmd and find_replace.cmd on Windows.
REM ## Usage
REM traits\secrets\render.cmd <template_file> <output_file> [secrets_kv_file]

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
set "TPL_FILE="
set "OUT_FILE="
set "SECRETS_FILE="
set "_REN_HELP=0"
call :parse_render_args %*
if "!_REN_HELP!"=="1" (
    call :help
    exit /b !errorlevel!
)
goto :render_ready

REM ## parse_render_args
REM Parses positional or named template, output, and optional secrets KV arguments.
:parse_render_args
if "%~1"=="" exit /b 0
set "_ra=%~1"
if /i "!_ra!"=="--help" set "_REN_HELP=1"
if /i "!_ra!"=="-h" set "_REN_HELP=1"
if "!_REN_HELP!"=="1" exit /b 0
set "_REN_SH=1"
if /i "!_ra!"=="--template" (
    set "TPL_FILE=%~2"
    set "_REN_SH=2"
) else if /i "!_ra:~0,11!"=="--template=" (
    set "TPL_FILE=!_ra:~11!"
) else if /i "!_ra!"=="--out" (
    set "OUT_FILE=%~2"
    set "_REN_SH=2"
) else if /i "!_ra!"=="--output" (
    set "OUT_FILE=%~2"
    set "_REN_SH=2"
) else if /i "!_ra:~0,6!"=="--out=" (
    set "OUT_FILE=!_ra:~6!"
) else if /i "!_ra:~0,9!"=="--output=" (
    set "OUT_FILE=!_ra:~9!"
) else if /i "!_ra!"=="--source" (
    set "SECRETS_FILE=%~2"
    set "_REN_SH=2"
) else if /i "!_ra!"=="--secrets" (
    set "SECRETS_FILE=%~2"
    set "_REN_SH=2"
) else if /i "!_ra:~0,9!"=="--source=" (
    set "SECRETS_FILE=!_ra:~9!"
) else if /i "!_ra:~0,10!"=="--secrets=" (
    set "SECRETS_FILE=!_ra:~10!"
) else if "!TPL_FILE!"=="" (
    set "TPL_FILE=!_ra!"
) else if "!OUT_FILE!"=="" (
    set "OUT_FILE=!_ra!"
) else if "!SECRETS_FILE!"=="" (
    set "SECRETS_FILE=!_ra!"
)
shift
if "!_REN_SH!"=="2" shift
goto :parse_render_args

REM ## render_ready
REM Validates inputs and renders either via find_replace.cmd (secrets KV) or envsubst_safe.cmd.
:render_ready
if "!TPL_FILE!"=="" (call :help_err & exit /b !errorlevel!)
if "!OUT_FILE!"=="" (call :help_err & exit /b !errorlevel!)

for %%D in ("!OUT_FILE!") do set "_OUT_DIR=%%~dpD"
if not "!_OUT_DIR!"=="" if not exist "!_OUT_DIR!" mkdir "!_OUT_DIR!"

if not "!SECRETS_FILE!"=="" if exist "!SECRETS_FILE!" (
    copy /y "!TPL_FILE!" "!OUT_FILE!" >nul
    for /f "usebackq eol=# tokens=1,* delims==" %%K in ("!SECRETS_FILE!") do (
        if not "%%~K"=="" (
            call "!LIBSCRIPT_ROOT_DIR!\engine\common\find_replace.cmd" :find_replace "${%%~K}" "%%~L" "!OUT_FILE!" > "!OUT_FILE!.tmp"
            if errorlevel 1 (
                del /f /q "!OUT_FILE!.tmp" >nul 2>&1
                exit /b 1
            )
            move /y "!OUT_FILE!.tmp" "!OUT_FILE!" >nul || exit /b 1
        )
    )
    exit /b 0
)

call "!LIBSCRIPT_ROOT_DIR!\engine\common\envsubst_safe.cmd" "!TPL_FILE!" "!OUT_FILE!"
exit /b !errorlevel!

REM ## help
REM Prints usage help for render.cmd.
:help
echo Usage: render.cmd ^<template_file^> ^<output_file^> [secrets_kv_file]
exit /b 0

REM ## help_err
REM Prints usage help and exits with code 1.
:help_err
echo Usage: render.cmd ^<template_file^> ^<output_file^> [secrets_kv_file] 1>&2
exit /b 1
