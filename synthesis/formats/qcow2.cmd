@echo off
REM # qcow2.cmd
REM ## Overview
REM Packages raw disk images, sysroots, or declarative `--profile` specifications into compressed virtual machine disk images (qcow2, vmdk, vdi) on Windows.
REM ## Usage
REM qcow2.cmd [--profile <path|preset>] [input_image_or_sysroot] [output_image] [target_format]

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

if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)

echo %* | findstr /I /C:"--profile" /C:"-p " >nul 2>&1
if not errorlevel 1 (
    set "_QFMT=qcow2"
    echo %* | findstr /I /C:"vmdk" >nul 2>&1 && set "_QFMT=vmdk"
    echo %* | findstr /I /C:"vdi" >nul 2>&1 && set "_QFMT=vdi"
    set "STACK="
    call "!SCRIPT_DIR!\_profile_dispatch.cmd" "!_QFMT!" %*
    exit /b !ERRORLEVEL!
)

call "!LIBSCRIPT_ROOT_DIR!\engine\common\vm_builder.cmd" "!LIBSCRIPT_ROOT_DIR!\synthesis\formats\qcow2.sh" %*
exit /b !ERRORLEVEL!

REM ## show_help
REM Displays usage instructions for qcow2.cmd.
:show_help
echo Usage: %~nx0 [--profile ^<path^|preset^>] [input_image_or_sysroot] [output_image] [target_format]
echo Synthesizes compressed VM disk image.
exit /b 0
