@echo off
REM # verify_signature.cmd
REM ## Overview
REM Verifies cryptographic signatures and upstream checksum manifests (such as Node.js SHASUMS256.txt)
REM for downloaded artifacts on Windows, guarded by `_LIBSCRIPT_IN_VERIFY_SIG=1` against recursion.
REM ## Usage
REM Called internally by `pkg_mgr.cmd` (`:libscript_download`) during artifact fetching on Windows.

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
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="

call :libscript_verify_signature "%~1" "%~2"
exit /b !errorlevel!

REM ## vs_url_contains
REM Checks whether URL %~1 contains case-insensitive substring %~2.
:vs_url_contains
echo "%~1" | findstr /I /C:"%~2" >nul 2>&1
exit /b %errorlevel%

REM ## libscript_verify_signature
REM Validates cryptographic signatures and Node.js SHASUMS256.txt digests for downloaded artifacts.
:libscript_verify_signature
set "_VS_FILE=%~1"
set "_VS_URL=%~2"
if "!_VS_FILE!"=="" exit /b 1
if "!_VS_URL!"=="" exit /b 1
if not exist "!_VS_FILE!" exit /b 1

call :vs_url_contains "!_VS_URL!" "nodejs.org/dist/"
if errorlevel 1 exit /b 0
call :vs_url_contains "!_VS_URL!" "SHASUMS256.txt"
if not errorlevel 1 exit /b 0

set "_VS_CLEAN_URL=!_VS_URL!"
for /f "tokens=1 delims=?#" %%Q in ("!_VS_URL!") do set "_VS_CLEAN_URL=%%Q"
set "_VS_FNAME="
for %%U in ("!_VS_CLEAN_URL:/=\!") do set "_VS_FNAME=%%~nxU"
if "!_VS_FNAME!"=="" exit /b 0
set "_VS_BASE_URL=!_VS_CLEAN_URL!"
for %%F in ("/!_VS_FNAME!") do set "_VS_BASE_URL=!_VS_CLEAN_URL:%%~F=!"
if "!_VS_BASE_URL!"=="!_VS_CLEAN_URL!" exit /b 0

set "_VS_SUMS_URL=!_VS_BASE_URL!/SHASUMS256.txt"
set "_VS_TMP_DIR=%TEMP%"
if "!_VS_TMP_DIR!"=="" set "_VS_TMP_DIR=%TMP%"
if "!_VS_TMP_DIR!"=="" set "_VS_TMP_DIR=!LIBSCRIPT_ROOT_DIR!\tmp"
if not exist "!_VS_TMP_DIR!" mkdir "!_VS_TMP_DIR!"
set "_VS_TMP_SUMS=!_VS_TMP_DIR!\libscript_shasums_!RANDOM!_!RANDOM!.txt"

REM wincheck disable=CMD2013
set "_LIBSCRIPT_IN_VERIFY_SIG=1"
set "_VS_ST=!STACK!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_VS_SUMS_URL!" "!_VS_TMP_SUMS!" "SKIP"
set "_VS_DL_RC=!errorlevel!"
set "STACK=!_VS_ST!"
if not "!_VS_DL_RC!"=="0" (
    if exist "!_VS_TMP_SUMS!" del /f /q "!_VS_TMP_SUMS!" >nul 2>&1
    if "%LIBSCRIPT_OFFLINE%"=="1" exit /b 0
    exit /b 1
)

set "_VS_EXPECTED="
for /f "usebackq tokens=1,2" %%H in ("!_VS_TMP_SUMS!") do (
    set "_VS_ENT=%%I"
    if "!_VS_ENT:~0,1!"=="*" set "_VS_ENT=!_VS_ENT:~1!"
    if /i "!_VS_ENT!"=="!_VS_FNAME!" set "_VS_EXPECTED=%%H"
)
if exist "!_VS_TMP_SUMS!" del /f /q "!_VS_TMP_SUMS!" >nul 2>&1
if "!_VS_EXPECTED!"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\log.cmd" :log_error "Entry !_VS_FNAME! not found in !_VS_SUMS_URL!"
    exit /b 1
)

call :vs_compute_sha256 "!_VS_FILE!"
if "!_VS_ACTUAL!"=="" exit /b 0
if /i not "!_VS_ACTUAL!"=="!_VS_EXPECTED!" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\log.cmd" :log_error "Node.js SHASUMS256.txt mismatch for !_VS_FNAME!. Expected: !_VS_EXPECTED!, Got: !_VS_ACTUAL!"
    exit /b 1
)
exit /b 0

REM ## vs_compute_sha256
REM Computes lowercase SHA-256 hex digest of %~1 into _VS_ACTUAL using sha256sum, toybox, certutil, or PowerShell.
:vs_compute_sha256
set "_VCS_F=%~1"
set "_VS_ACTUAL="
set "_VCS_HOME=%LIBSCRIPT_HOME%"
if "!_VCS_HOME!"=="" set "_VCS_HOME=%USERPROFILE%\.libscript"
where sha256sum >nul 2>&1
if not errorlevel 1 (
    for /f "tokens=1" %%A in ('sha256sum "!_VCS_F!" 2^>nul') do if "!_VS_ACTUAL!"=="" set "_VS_ACTUAL=%%A"
)
if "!_VS_ACTUAL!"=="" if exist "!_VCS_HOME!\bin\sha256sum.exe" (
    for /f "tokens=1" %%A in ('"!_VCS_HOME!\bin\sha256sum.exe" "!_VCS_F!" 2^>nul') do if "!_VS_ACTUAL!"=="" set "_VS_ACTUAL=%%A"
)
if "!_VS_ACTUAL!"=="" if exist "!_VCS_HOME!\toybox\default\bin\toybox.exe" (
    for /f "tokens=1" %%A in ('"!_VCS_HOME!\toybox\default\bin\toybox.exe" sha256sum "!_VCS_F!" 2^>nul') do if "!_VS_ACTUAL!"=="" set "_VS_ACTUAL=%%A"
)
if "!_VS_ACTUAL!"=="" (
    where certutil >nul 2>&1
    if not errorlevel 1 (
        for /f "skip=1 tokens=1" %%A in ('certutil -hashfile "!_VCS_F!" SHA256 2^>nul') do if "!_VS_ACTUAL!"=="" set "_VS_ACTUAL=%%A"
    )
)
if "!_VS_ACTUAL!"=="" (
    where powershell >nul 2>&1
    if not errorlevel 1 (
        for /f "usebackq tokens=*" %%A in (`powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$s=[System.IO.File]::OpenRead('!_VCS_F!');$h=[System.BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash($s)).Replace('-','').ToLower();$s.Close();$h" 2^>nul`) do set "_VS_ACTUAL=%%A"
    )
)
exit /b 0
