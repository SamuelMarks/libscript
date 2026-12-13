@echo off
REM # ch8_jumpbox_to_server.cmd
REM ## Overview
REM Automates Ch8 of Kubernetes the Hard Way.
REM ## Usage
REM Executes the steps for Ch8.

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
if defined TEMP (set "_LS_TMP=!TEMP!") else if defined TMP (set "_LS_TMP=!TMP!") else (set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp")
if "!LIBSCRIPT_DATA_DIR!"=="" set "LIBSCRIPT_DATA_DIR=!_LS_TMP!\libscript_data"
set "MACHINES_TXT=%DIR%\kubernetes-the-hard-way\machines.txt"
for /f "tokens=1,3" %%i in ('type "%MACHINES_TXT%" ^| findstr /C:"server"' ) do if "%%j"=="server" set SERVER_IP=%%i
if "!SERVER_IP!"=="" set SERVER_IP=192.168.56.10

for %%f in ("downloads\controller\kube-apiserver" "downloads\controller\kube-controller-manager" "downloads\controller\kube-scheduler" "downloads\client\kubectl" "units\kube-apiserver.service" "units\kube-controller-manager.service" "units\kube-scheduler.service" "configs\kube-scheduler.yaml" "configs\kube-apiserver-to-kubelet.yaml") do (
  set "STACK="
  call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%DIR%\kubernetes-the-hard-way\%%~f" "root@server" "~/"
)
ssh root@server "mkdir -p /etc/kubernetes/config /var/lib/kubernetes/; mv -f kube-apiserver kube-controller-manager kube-scheduler kubectl /usr/local/bin/ || true; cp -f ca.crt ca.key kube-api-server.key kube-api-server.crt service-accounts.key service-accounts.crt encryption-config.yaml /var/lib/kubernetes/; mv -f kube-apiserver.service /etc/systemd/system/kube-apiserver.service || true; cp -f kube-controller-manager.kubeconfig /var/lib/kubernetes/ || true; mv -f kube-controller-manager.service /etc/systemd/system/ || true; cp -f kube-scheduler.kubeconfig /var/lib/kubernetes/ || true; mv -f kube-scheduler.yaml /etc/kubernetes/config/ || true; mv -f kube-scheduler.service /etc/systemd/system/ || true; if [ -f $HOME/libscript/engine/common/service.sh ]; then SCRIPT_NAME=$HOME/libscript/engine/common/service.sh . $HOME/libscript/engine/common/service.sh; libscript_service daemon-reload kube-apiserver || true; for _ksvc in kube-apiserver kube-controller-manager kube-scheduler; do libscript_service enable \$_ksvc || true; libscript_service start \$_ksvc || true; done; fi; sleep 10; kubectl cluster-info --kubeconfig admin.kubeconfig || true; kubectl apply -f kube-apiserver-to-kubelet.yaml --kubeconfig admin.kubeconfig || true"
curl --cacert "%LIBSCRIPT_DATA_DIR%\ca.crt" https://!SERVER_IP!:6443/version || true
