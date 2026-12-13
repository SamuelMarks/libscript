@echo off
REM # elf_verneed_patch.cmd
REM
REM ## Overview
REM Option A Win32 boundary proforma for ELF64 `.gnu.version_r` (`SHT_GNU_verneed`)
REM symbol version patching, which applies strictly to Linux ELF64 binaries.
REM
REM ## Usage
REM call "%LIBSCRIPT_ROOT_DIR%\engine\common\elf_verneed_patch.cmd" :libscript_patch_elf_verneed <elf_path> <old=new>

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

goto :libscript_patch_elf_verneed

REM ## libscript_patch_elf_verneed
REM Exits with Option A unsupported architecture code 86 on Windows PE hosts.
:libscript_patch_elf_verneed
echo [ERROR] ELF64 .gnu.version_r binary patching applies only to Linux ELF hosts. 1>&2
exit /b 86
