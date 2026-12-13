@echo off
REM # cli.cmd
REM ## Overview
REM Suite-agnostic CLI router on Windows delegating `libscript.cmd experiment <verb>` to `experiments\engine.cmd`.
REM ## Usage
REM cli.cmd <list|scaffold|validate|provision|sync|run|collect|render-latex|update-readme|test|teardown> [suite-id] [args...]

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
if exist "!d!\libscript.cmd" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
if exist "!d!\ROOT" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" ( echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2 & exit /b 1 )
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
if "%~1"=="" ( call "!LIBSCRIPT_ROOT_DIR!\experiments\engine.cmd" list & exit /b !errorlevel! )
for %%P in (list scaffold validate provision sync run collect render-latex update-readme test teardown --help -h) do (
    if /i "%~1"=="%%P" (
        call "!LIBSCRIPT_ROOT_DIR!\experiments\engine.cmd" %*
        exit /b !errorlevel!
    )
)
call "!LIBSCRIPT_ROOT_DIR!\experiments\cli\experiment_cloud.cmd" %*
exit /b !errorlevel!
