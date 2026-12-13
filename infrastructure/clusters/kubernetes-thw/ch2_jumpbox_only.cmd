@echo off
REM # ch2_jumpbox_only.cmd
REM ## Overview
REM Automates Ch2 of Kubernetes the Hard Way.
REM ## Usage
REM Executes the steps for Ch2.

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
set "DIR=!SCRIPT_DIR!"

call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends wget curl vim openssl git tar
if not exist "%DIR%\kubernetes-the-hard-way\.git" (
  if exist "%DIR%\kubernetes-the-hard-way" rmdir /s /q "%DIR%\kubernetes-the-hard-way" >nul 2>&1
  git clone --depth 1 https://github.com/kelseyhightower/kubernetes-the-hard-way.git "%DIR%\kubernetes-the-hard-way"
)
cd /d "%DIR%\kubernetes-the-hard-way"
if not exist downloads mkdir downloads
rem On Windows, downloading the Linux binaries so we can scp them to the nodes later.
rem We use AMD64 by default.
set ARCH=amd64
if /I "%PROCESSOR_ARCHITECTURE%"=="ARM64" set ARCH=arm64
for /f "tokens=*" %%a in (downloads-%ARCH%.txt) do (
  rem get filename from URL
  for %%F in ("%%a") do set "FILENAME=%%~nxF"
  if not exist "downloads\!FILENAME!" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%%a" "downloads\!FILENAME!"
  )
)

if not exist downloads\client mkdir downloads\client
if not exist downloads\cni-plugins mkdir downloads\cni-plugins
if not exist downloads\controller mkdir downloads\controller
if not exist downloads\worker mkdir downloads\worker

if exist "downloads\crictl-v1.32.0-linux-%ARCH%.tar.gz" (
  tar -xzf "downloads\crictl-v1.32.0-linux-%ARCH%.tar.gz" -C downloads\worker\
)
rem Using libscript_download for kubectl.exe since the linux one won't work locally on Windows
if not exist "downloads\client\kubectl.exe" (
  call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "https://dl.k8s.io/release/v1.32.0/bin/windows/amd64/kubectl.exe" "downloads\client\kubectl.exe"
)
copy /Y "downloads\client\kubectl.exe" "%SystemRoot%\System32\kubectl.exe" >nul 2>&1
kubectl version --client
cd ..
