@echo off
REM # setup.cmd
REM ## Overview
REM Orchestrates the setup and installation process for the OpenVPN networking stack on Windows. Installs the official OpenVPN package via winget and provisions executable shims.
REM ## Usage
REM Execute this script to install and configure openvpn on the local system.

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if exist "%USERPROFILE%\.libscript\openvpn\latest\bin\openvpn.cmd" exit /b 0
if exist "%USERPROFILE%\.libscript\openvpn\latest\bin\openvpn.exe" exit /b 0
where openvpn >nul 2>&1
if "%errorlevel%" equ "0" exit /b 0

if exist "%ProgramFiles%\OpenVPN\bin\openvpn.exe" (
    call :create_shims
    exit /b !errorlevel!
)
if exist "%ProgramFiles(x86)%\OpenVPN\bin\openvpn.exe" (
    call :create_shims
    exit /b !errorlevel!
)

echo Installing OpenVPN via pkg_mgr...
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends openvpn

if not exist "%ProgramFiles%\OpenVPN\bin\openvpn.exe" if not exist "%ProgramFiles(x86)%\OpenVPN\bin\openvpn.exe" (
    if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "https://swupdate.openvpn.org/community/releases/OpenVPN-2.6.12-I001-arm64.msi" "!_LS_TMP!\openvpn-arm64.msi"
        if exist "!_LS_TMP!\openvpn-arm64.msi" (
            msiexec.exe /i "!_LS_TMP!\openvpn-arm64.msi" /qn /norestart ADDLOCAL="OpenVPN,OpenSSL"
            if not exist "%ProgramFiles%\OpenVPN\bin\openvpn.exe" (
                msiexec.exe /a "!_LS_TMP!\openvpn-arm64.msi" /qn TARGETDIR="!_LS_TMP!\openvpn_extract"
            )
        )
    )
    if exist "!_LS_TMP!\openvpn_extract" (
        pushd "!_LS_TMP!\openvpn_extract" && (
            for /r %%X in (openvpn.exe) do (
                if exist "%%~fX" (
                    if not exist "%USERPROFILE%\.libscript\openvpn\latest\bin" mkdir "%USERPROFILE%\.libscript\openvpn\latest\bin"
                    for %%D in ("%%~dpX.") do xcopy /E /I /Y "%%~fD\*" "%USERPROFILE%\.libscript\openvpn\latest\bin" >nul 2>&1
                )
            )
            popd
        )
    )
)
call :create_shims
exit /b !errorlevel!

REM ## create_shims
REM Creates executable command shims in the local binary directory.
:create_shims
set "OPENVPN_EXE="
if exist "%ProgramFiles%\OpenVPN\bin\openvpn.exe" set "OPENVPN_EXE=%ProgramFiles%\OpenVPN\bin\openvpn.exe"
if exist "%ProgramFiles(x86)%\OpenVPN\bin\openvpn.exe" set "OPENVPN_EXE=%ProgramFiles(x86)%\OpenVPN\bin\openvpn.exe"
if exist "%USERPROFILE%\.libscript\openvpn\latest\bin\openvpn.exe" set "OPENVPN_EXE=%USERPROFILE%\.libscript\openvpn\latest\bin\openvpn.exe"

if defined OPENVPN_EXE (
    set "DEST_DIR=%USERPROFILE%\.libscript\openvpn\latest\bin"
    if not exist "!DEST_DIR!" mkdir "!DEST_DIR!"
    (
        echo @echo off
        echo "!OPENVPN_EXE!" %%*
    ) > "!DEST_DIR!\openvpn.cmd"

    if not exist "%USERPROFILE%\.local\bin" mkdir "%USERPROFILE%\.local\bin"
    copy /y "!DEST_DIR!\openvpn.cmd" "%USERPROFILE%\.local\bin\openvpn.cmd" >nul 2>&1
    echo OpenVPN installed successfully.
    exit /b 0
)

echo Failed to install OpenVPN.
exit /b 1
