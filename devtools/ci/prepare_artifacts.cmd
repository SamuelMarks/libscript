@echo off
REM # prepare_artifacts.cmd
REM ## Overview
REM Validates generated installer artifact packages and produces cryptographic SHA256 checksums (.cmda256) for release distribution.
REM ## Usage
REM prepare_artifacts.cmd devtools/ci/prepare_artifacts.cmd <artifact_path> [artifact_path...]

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


if "%~1"=="" (
    call :no_args
    exit /b !errorlevel!
)
if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
goto :main

REM ## show_help
REM Displays usage instructions and supported command-line options.
:show_help
echo Usage: %~nx0 ^<artifact_path^> [artifact_path...]
echo Validates artifact files and produces companion .sha256 checksum files.
echo.
echo Options:
echo   --help, -h, /?, -?  Show this help message.
exit /b 0

REM ## no_args
REM Handles missing artifact path arguments error.
:no_args
echo [ERROR] No artifact paths specified. >&2
call :show_help >&2
exit /b 1

REM ## main
REM Iterates over all artifact file paths passed on the command line.
:main
set "ERRORS=0"
call :process_loop %*
goto :finish

REM ## process_loop
REM Iterates through build artifacts to compute checksums and stage release files.
:process_loop
if "%~1"=="" exit /b 0
call :process_single "%~1"
if "%ERRORLEVEL%" neq "0" set /a ERRORS+=1
shift
goto :process_loop

REM ## process_single
REM Verifies an artifact file exists and produces its SHA256 hash.
:process_single
set "TARGET_FILE=%~f1"
set "FILE_NAME=%~nx1"
set "SHA_FILE=%TARGET_FILE%.sha256"

if not exist "%TARGET_FILE%" (
    echo [ERROR] Artifact not found: %TARGET_FILE% >&2
    exit /b 1
)

REM Get file size
for %%A in ("%TARGET_FILE%") do set "FILE_SIZE=%%~zA"
if "%FILE_SIZE%"=="0" (
    echo [ERROR] Artifact file is empty: %TARGET_FILE% >&2
    exit /b 1
)
REM wincheck disable=CMD2003
if !FILE_SIZE! LSS 1024 (
    echo [FAIL] Artifact is abnormally small ^(!FILE_SIZE! bytes ^< 1 KB^): %TARGET_FILE% >&2
    exit /b 1
)
echo "%FILE_NAME%" | findstr /I /C:"offline" | findstr /I /C:".msi" /C:".pkg" /C:".dmg" >nul 2>&1
if not errorlevel 1 (
    REM wincheck disable=CMD2003
    if !FILE_SIZE! LSS 1048576 (
        echo [FAIL] Offline installer artifact is abnormally small ^(!FILE_SIZE! bytes ^< 1 MB^): %TARGET_FILE% >&2
        exit /b 1
    )
)
set "_EXT=%~x1"
if /i "!_EXT!"==".pkg" if exist "!LIBSCRIPT_ROOT_DIR!\devtools\audit\pkg_dmg_validation.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\pkg_dmg_validation.cmd" "%TARGET_FILE%"
    if errorlevel 1 exit /b 1
)
if /i "!_EXT!"==".dmg" if exist "!LIBSCRIPT_ROOT_DIR!\devtools\audit\pkg_dmg_validation.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\pkg_dmg_validation.cmd" "%TARGET_FILE%"
    if errorlevel 1 exit /b 1
)
if /i "!_EXT!"==".deb" if exist "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "%TARGET_FILE%"
    if errorlevel 1 exit /b 1
)
if /i "!_EXT!"==".rpm" if exist "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "%TARGET_FILE%"
    if errorlevel 1 exit /b 1
)
if /i "!_EXT!"==".apk" if exist "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\linux_pkg_validation.cmd" "%TARGET_FILE%"
    if errorlevel 1 exit /b 1
)

set "SHA256_HASH="
REM Prefer PowerShell .NET SHA256 if available
where powershell >nul 2>&1
if "%ERRORLEVEL%" equ "0" (
    for /f "usebackq delims=" %%H in (`powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[System.IO.File]::OpenRead('%TARGET_FILE%');$h=[System.BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash($s)).Replace('-','').ToLower();$s.Close();$h" 2^>nul`) do (
        set "SHA256_HASH=%%H"
    )
)

REM Fallback to certutil if powershell not available or failed
if not defined SHA256_HASH (
    where certutil >nul 2>&1
    if "!ERRORLEVEL!" equ "0" (
        for /f "tokens=* skip=1" %%H in ('certutil -hashfile "%TARGET_FILE%" SHA256 2^>nul') do (
            if not defined SHA256_HASH (
                set "line=%%H"
                if "!line:CertUtil=!"=="!line!" set "SHA256_HASH=!line: =!"
            )
        )
    )
)

if not defined SHA256_HASH (
    echo [ERROR] Unable to compute SHA256 hash for %TARGET_FILE% >&2
    exit /b 1
)

> "%SHA_FILE%" echo %SHA256_HASH%  %FILE_NAME%
echo [INFO] Successfully prepared: %TARGET_FILE% (%FILE_SIZE% bytes, SHA256: %SHA256_HASH%)
exit /b 0

REM ## finish
REM Concludes execution and exits with aggregate error status.
:finish
REM wincheck disable=CMD2003
if %ERRORS% gtr 0 exit /b 1
exit /b 0
