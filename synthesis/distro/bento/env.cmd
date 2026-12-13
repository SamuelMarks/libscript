@echo off
REM # env.cmd
REM
REM ## Overview
REM Windows environment configuration for Bento Builder stack, exporting BENTO_DIR and RUBYLIB so
REM Bento::VagrantMsdos and Bento::VagrantFreedos load cleanly inside Vagrant on Windows.
REM
REM ## Usage
REM Call this script to configure the Bento Builder environment on Windows.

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
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "bento-builder"

call "!LIBSCRIPT_ROOT_DIR!\_lib\virtualization\qemu\env.cmd"
call "!LIBSCRIPT_ROOT_DIR!\_lib\virtualization\virtualbox\env.cmd"
call "!LIBSCRIPT_ROOT_DIR!\_lib\iac\packer\env.cmd"
call "!LIBSCRIPT_ROOT_DIR!\_lib\iac\vagrant\env.cmd"

set "_RESOLVED_BENTO=!BENTO_DIR!"
if "!_RESOLVED_BENTO!"=="" (
    for %%D in ("!LIBSCRIPT_ROOT_DIR!\..\bento" "%USERPROFILE%\bento") do (
        if "!_RESOLVED_BENTO!"=="" if exist "%%~fD\os_pkrvars\" set "_RESOLVED_BENTO=%%~fD"
        if "!_RESOLVED_BENTO!"=="" if exist "%%~fD\bento.gemspec" set "_RESOLVED_BENTO=%%~fD"
    )
) else if exist "!_RESOLVED_BENTO!\" (
    for %%D in ("!_RESOLVED_BENTO!") do set "_RESOLVED_BENTO=%%~fD"
)

set "_RESOLVED_RUBYLIB=!RUBYLIB!"
if not "!_RESOLVED_BENTO!"=="" if exist "!_RESOLVED_BENTO!\lib\" (
    set "_RUBY_PADDED=;!_RESOLVED_RUBYLIB!;"
    for %%L in ("!_RESOLVED_BENTO!\lib") do (
        if /i "!_RUBY_PADDED:;%%~L;=!"=="!_RUBY_PADDED!" (
            if "!_RESOLVED_RUBYLIB!"=="" (
                set "_RESOLVED_RUBYLIB=%%~L"
            ) else (
                set "_RESOLVED_RUBYLIB=%%~L;!_RESOLVED_RUBYLIB!"
            )
        )
    )
)

endlocal & (
    set "PATH=%PATH%"
    if not "%_RESOLVED_BENTO%"=="" set "BENTO_DIR=%_RESOLVED_BENTO%"
    if not "%_RESOLVED_RUBYLIB%"=="" set "RUBYLIB=%_RESOLVED_RUBYLIB%"
)
exit /b 0
