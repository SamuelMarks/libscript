@echo off
REM # ch12_jumpbox_only.cmd
REM ## Overview
REM Automates Ch12 of Kubernetes the Hard Way.
REM ## Usage
REM Executes the steps for Ch12.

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

cd /d "%DIR%\kubernetes-the-hard-way"
kubectl create secret generic %DIR%\\kubernetes-the-hard-way --from-literal="mykey=mydata"
ssh root@server "etcdctl get /registry/secrets/default/%DIR%\\kubernetes-the-hard-way | hexdump -C"
kubectl create deployment nginx "--image=nginx"
kubectl rollout status deployment/nginx

for /f "tokens=*" %%a in ('kubectl get pod -l app^=nginx -o jsonpath^="{.items[0].metadata.name}"') do set POD_NAME=%%a
start "" /b kubectl port-forward "%POD_NAME%" 8080:80 <nul
timeout /t 5
curl -I http://127.0.0.1:8080
rem Taskkill won't trivially kill just this process without knowing PID, assuming test tear-down handles it.
kubectl logs "%POD_NAME%"
kubectl exec -ti "%POD_NAME%" -- nginx -v
cd ..
