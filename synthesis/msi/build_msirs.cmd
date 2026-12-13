@echo off
REM # build_msirs.cmd
REM ## Overview
REM Orchestrates building the nodejs .msi via msi-rs on the guest.
REM ## Usage
REM build_msirs.cmd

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

call :build_msirs
exit /b 0

REM ## build_msirs
REM Orchestrates the building of the nodejs MSI artifact using the compiled msi-rs toolchain.
:build_msirs
set COMPONENT=nodejs
set VERSION=20.17.0
set "STAGE_ROOT=!LIBSCRIPT_ROOT_DIR!\tmp\stage_component_%COMPONENT%_offline"

if not exist "!LIBSCRIPT_ROOT_DIR!\cache\runtimes" mkdir "!LIBSCRIPT_ROOT_DIR!\cache\runtimes"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "https://nodejs.org/dist/v%VERSION%/node-v%VERSION%-win-x64.zip" "!LIBSCRIPT_ROOT_DIR!\cache\runtimes\node-v%VERSION%-win-x64.zip"

if exist "%STAGE_ROOT%" rmdir /s /q "%STAGE_ROOT%"
if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin"
tar -xf "!LIBSCRIPT_ROOT_DIR!\cache\runtimes\node-v%VERSION%-win-x64.zip" -C "%STAGE_ROOT%"

for /d %%I in ("%STAGE_ROOT%\node-*") do (
    xcopy /s /e /i /y "%%I\*" "%STAGE_ROOT%"
    rmdir /s /q "%%I"
)

if exist "%STAGE_ROOT%\node.exe" if not exist "%STAGE_ROOT%\bin\node.exe" (
    copy /y "%STAGE_ROOT%\node.exe" "%STAGE_ROOT%\bin\node.exe"
)

set "MAIN_WXS=%STAGE_ROOT%\%COMPONENT%_offline_main.wxs"
set "PAYLOAD_WXS=%STAGE_ROOT%\%COMPONENT%_offline_payload.wxs"

call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\template_component_msi.cmd" --component "%COMPONENT%" --version "%VERSION%" --variant offline --out "%MAIN_WXS%"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\harvest_payload.cmd" --source-dir "%STAGE_ROOT%" --wix-fragment "%PAYLOAD_WXS%" --component-group PayloadComponents --directory-id INSTALLFOLDER

echo [INFO] Syncing files to guest...
cd /d "!LIBSCRIPT_ROOT_DIR!\vagrant\windows-11"
call vagrant rsync
for /f "tokens=2" %%i in ('vagrant ssh-config ^| findstr /C:"Port "') do set PORT=%%i
cd /d "!SCRIPT_DIR!"

set VM_IP=127.0.0.1
set "KEY=%USERPROFILE%\.vagrant.d\insecure_private_key"
set SSH_CMD=ssh -p %PORT% -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "%KEY%" vagrant@%VM_IP%
set SCP_CMD=scp -P %PORT% -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "%KEY%"

echo [INFO] Building MSI via msi-rs on guest...
(
echo @echo off
echo cd /d C:\libscript\tmp\stage_component_nodejs_offline ^|^| exit /b 1
echo call C:\libscript\_lib\package-managers\msi-rs\env.cmd ^>nul 2^>^&1
echo where candle.exe ^>nul 2^>^&1 ^|^| call C:\libscript\libscript.cmd install msi-rs latest
echo call C:\libscript\_lib\package-managers\msi-rs\env.cmd ^>nul 2^>^&1
echo candle.exe -nologo -arch x64 -out nodejs_offline_main.wixobj nodejs_offline_main.wxs ^|^| exit /b 1
echo candle.exe -nologo -arch x64 -out nodejs_offline_payload.wixobj nodejs_offline_payload.wxs ^|^| exit /b 1
echo light.exe -nologo -sval -ext WixUIExtension -out nodejs-msirs.msi nodejs_offline_main.wixobj nodejs_offline_payload.wixobj ^|^| exit /b 1
echo if not exist nodejs-msirs.msi exit /b 1
echo copy /y nodejs-msirs.msi C:\libscript\tmp\nodejs-msirs.msi ^>nul
echo echo Successfully built nodejs-msirs.msi
) > "!LIBSCRIPT_ROOT_DIR!\tmp\build_msirs_guest.cmd"

%SCP_CMD% "!LIBSCRIPT_ROOT_DIR!\tmp\build_msirs_guest.cmd" vagrant@%VM_IP%:C:/build_msirs_guest.cmd
%SSH_CMD% "cmd.exe /c C:\build_msirs_guest.cmd"
exit /b !errorlevel!
