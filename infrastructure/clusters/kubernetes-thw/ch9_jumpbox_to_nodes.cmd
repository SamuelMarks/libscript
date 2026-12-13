@echo off
REM # ch9_jumpbox_to_nodes.cmd
REM ## Overview
REM Automates Ch9 of Kubernetes the Hard Way.
REM ## Usage
REM Executes the steps for Ch9.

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

set "MACHINES_TXT=%DIR%\kubernetes-the-hard-way\machines.txt"
set "NODE_ENTRIES="
for /f "tokens=3,4" %%a in ('type "%MACHINES_TXT%" ^| findstr /C:"node-"') do (
  set "NODE_ENTRIES=!NODE_ENTRIES! %%a;%%b"
)
if "!NODE_ENTRIES!"=="" (
  set "NODE_ENTRIES=node-0;10.200.0.0/24 node-1;10.200.1.0/24"
)

for %%E in (!NODE_ENTRIES!) do (
  for /f "tokens=1,2 delims=;" %%H in ("%%E") do (
    REM wincheck disable=CMD2013
    set "SUBNET=%%I"
    powershell -Command "$text = Get-Content '%DIR%\\kubernetes-the-hard-way\configs\10-bridge.conf' -Raw; $text = $text -replace 'SUBNET', $env:SUBNET; Set-Content -Path '%DIR%\\kubernetes-the-hard-way\10-bridge-%%H.conf' -Value $text"
    powershell -Command "$text = Get-Content '%DIR%\\kubernetes-the-hard-way\configs\kubelet-config.yaml' -Raw; $text = $text -replace 'SUBNET', $env:SUBNET; Set-Content -Path '%DIR%\\kubernetes-the-hard-way\kubelet-config-%%H.yaml' -Value $text"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%DIR%\kubernetes-the-hard-way\10-bridge-%%H.conf" "root@%%H" "~/"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%DIR%\kubernetes-the-hard-way\kubelet-config-%%H.yaml" "root@%%H" "~/"
    ssh root@%%H "cp -f 10-bridge-%%H.conf 10-bridge.conf && cp -f kubelet-config-%%H.yaml kubelet-config.yaml"
  )
)

for %%E in (!NODE_ENTRIES!) do (
  for /f "tokens=1 delims=;" %%H in ("%%E") do (
    ssh root@%%H "mkdir -p ~/cni-plugins"
    for %%f in ("downloads\worker\*" "downloads\client\kubectl" "configs\99-loopback.conf" "configs\containerd-config.toml" "configs\kube-proxy-config.yaml" "units\containerd.service" "units\kubelet.service" "units\kube-proxy.service") do (
      set "STACK="
      call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%DIR%\kubernetes-the-hard-way\%%~f" "root@%%H" "~/"
    )
    for %%f in ("%DIR%\kubernetes-the-hard-way\downloads\cni-plugins\*") do (
      set "STACK="
      call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%%~f" "root@%%H" "~/cni-plugins/"
    )
  )
)

for %%E in (!NODE_ENTRIES!) do (
  for /f "tokens=1 delims=;" %%H in ("%%E") do (
    call :bootstrap_worker_node "%%H"
  )
)

ssh root@server "kubectl get nodes --kubeconfig admin.kubeconfig" || true
exit /b 0

REM ## bootstrap_worker_node
REM Configures CNI, containerd, kubelet, and kube-proxy on a worker node over SSH.
:bootstrap_worker_node
setlocal DisableDelayedExpansion
ssh root@%~1 "if [ -f $HOME/libscript/engine/common/pkg_mgr.sh ]; then SCRIPT_NAME=$HOME/libscript/engine/common/pkg_mgr.sh . $HOME/libscript/engine/common/pkg_mgr.sh && libscript_depends socat conntrack ipset kmod || true; fi; if swapon --show | grep -q 'NAME'; then swapoff -a; fi; mkdir -p /etc/cni/net.d /opt/cni/bin /var/lib/kubelet /var/lib/kube-proxy /var/lib/kubernetes /var/run/kubernetes; cp -f crictl kube-proxy kubelet runc /usr/local/bin/ || true; cp -f containerd containerd-shim-runc-v2 containerd-stress /bin/ || true; cp -rf cni-plugins/* /opt/cni/bin/ || true; cp -f 10-bridge.conf 99-loopback.conf /etc/cni/net.d/ || true; modprobe br-netfilter || true; if ! grep -q 'br-netfilter' /etc/modules-load.d/modules.conf; then echo 'br-netfilter' >> /etc/modules-load.d/modules.conf; fi; echo 'net.bridge.bridge-nf-call-iptables = 1' > /etc/sysctl.d/kubernetes.conf; echo 'net.bridge.bridge-nf-call-ip6tables = 1' >> /etc/sysctl.d/kubernetes.conf; sysctl -p /etc/sysctl.d/kubernetes.conf || true; mkdir -p /etc/containerd/; cp -f containerd-config.toml /etc/containerd/config.toml || true; cp -f containerd.service /etc/systemd/system/ || true; cp -f kubelet-config.yaml /var/lib/kubelet/ || true; cp -f kubelet.service /etc/systemd/system/ || true; cp -f kube-proxy-config.yaml /var/lib/kube-proxy/ || true; cp -f kube-proxy.service /etc/systemd/system/ || true; if [ -f $HOME/libscript/engine/common/service.sh ]; then SCRIPT_NAME=$HOME/libscript/engine/common/service.sh . $HOME/libscript/engine/common/service.sh; libscript_service daemon-reload containerd || true; for _ksvc in containerd kubelet kube-proxy; do libscript_service enable \$_ksvc || true; libscript_service start \$_ksvc || true; done; fi"
endlocal
exit /b 0
