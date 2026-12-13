@echo off
REM # resolve_location.cmd
REM
REM ## Overview
REM Translates Windows MSI location variables into absolute paths on Windows.
REM
REM ## Usage
REM   call resolve_location.cmd "[ProgramFiles64Folder]LibScript\MySQL"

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
if "!ProgramW6432!"=="" set "ProgramW6432="

set "INPUT=%~1"
if "%INPUT%"=="" (
    echo Usage: %0 ^<path_with_variables^> >&2
    exit /b 1
)

REM Replace forward slashes with backslashes
set "OUTPUT=!INPUT:/=\!"

REM Resolve based on standard msi-rs abstractions
if defined ProgramW6432 (
    set "OUTPUT=!OUTPUT:[ProgramFiles64Folder]=%ProgramW6432%\!"
) else (
    set "OUTPUT=!OUTPUT:[ProgramFiles64Folder]=%ProgramFiles%\!"
)
set "OUTPUT=!OUTPUT:[ProgramFilesFolder]=%ProgramFiles%\!"
set "OUTPUT=!OUTPUT:[CommonAppDataFolder]=%ProgramData%\!"
set "OUTPUT=!OUTPUT:[AppDataFolder]=%APPDATA%\!"
set "OUTPUT=!OUTPUT:[LocalAppDataFolder]=%LOCALAPPDATA%\!"

REM Clean up any double backslashes
set "OUTPUT=!OUTPUT:\\=\!"

echo.!OUTPUT!
exit /b 0
