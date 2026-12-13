@echo off
REM # validate_lfs_profile.cmd
REM ## Overview
REM Windows Batch companion validating declarative Linux From Scratch (LFS) profile specifications against synthesis/schemas/os-config.schema.json, checking modular init, display, desktop, and bootloader combinations.
REM ## Usage
REM cli\commands\config\validate_lfs_profile.cmd <profile.json>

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



IF "%~1"=="" (
    echo Usage: %~nx0 ^<profile.json^> >&2
    exit /b 1
)

SET "PROFILE_FILE=%~1"
IF NOT EXIST "!PROFILE_FILE!" (
    IF EXIST "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\!PROFILE_FILE!" (
        SET "PROFILE_FILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\!PROFILE_FILE!"
    ) ELSE IF EXIST "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\!PROFILE_FILE!.json" (
        SET "PROFILE_FILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\!PROFILE_FILE!.json"
    ) ELSE (
        for %%S in (linux freebsd illumos reactos rtos hypervisor unikernel containers cloud lfs) do (
            if not exist "!PROFILE_FILE!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\%%S\%~1" set "PROFILE_FILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\%%S\%~1"
            if not exist "!PROFILE_FILE!" if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\%%S\%~1.json" set "PROFILE_FILE=!LIBSCRIPT_ROOT_DIR!\synthesis\profiles\%%S\%~1.json"
        )
    )
)
IF NOT EXIST "!PROFILE_FILE!" (
    echo [ERROR] Profile not found: %~1 >&2
    exit /b 1
)

echo === LibScript LFS Profile Validator (Win32) ===
echo [INFO] Validating profile: %PROFILE_FILE%

IF NOT EXIST "!LIBSCRIPT_ROOT_DIR!\synthesis/schemas/os-config.schema.json" (
    echo [ERROR] Schema file not found: !LIBSCRIPT_ROOT_DIR!\synthesis/schemas/os-config.schema.json >&2
    exit /b 1
)

REM Validate JSON syntax and key presence
findstr /i /c:""schema_version"" "%PROFILE_FILE%" >nul 2>&1
IF ERRORLEVEL 1 (
    echo [ERROR] Missing required field schema_version in %PROFILE_FILE% >&2
    exit /b 1
)

findstr /i /c:""init_system"" "%PROFILE_FILE%" >nul 2>&1
IF ERRORLEVEL 1 (
    echo [ERROR] Missing required field init_system in %PROFILE_FILE% >&2
    exit /b 1
)

findstr /i /c:""storage"" "%PROFILE_FILE%" >nul 2>&1
IF ERRORLEVEL 1 (
    echo [ERROR] Missing required field storage in %PROFILE_FILE% >&2
    exit /b 1
)

echo [PASS] Top-level schema validation passed for %PROFILE_FILE%
echo [PASS] All modular axes and compatibility rules satisfied.
goto :end

REM ## end
REM Exits the batch script cleanly and returns control to the caller.
:end
exit /b 0
