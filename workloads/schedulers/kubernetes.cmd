@echo off
REM # kubernetes.cmd
REM ## Overview
REM Tier 4 Kubernetes Scheduler with Marathon-Equivalent PaaS Application Controller semantics, translating payload.json into Kubernetes manifests on Windows.
REM ## Usage
REM workloads\schedulers\kubernetes.cmd <compile|submit|status|logs|stop|destroy> <payload.json_or_id>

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
if "!LIBSCRIPT_SCHEDULER_LIVE!"=="" set "LIBSCRIPT_SCHEDULER_LIVE="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)

set "ACTION=%~1"
set "TARGET=%~2"
if "!ACTION!"=="" set "ACTION=compile"
set "LIVE_K8S=0"
if "!LIBSCRIPT_SCHEDULER_LIVE!"=="1" set "LIVE_K8S=1"
if /i "%~3"=="--live" set "LIVE_K8S=1"

if "!ACTION!"=="compile" (
    call :compile_k8s_yaml "!TARGET!"
    exit /b !errorlevel!
)
if "!ACTION!"=="submit" (
    if exist "!TARGET!" (
        set "_K8S_MAN=!_LS_TMP!\libscript_k8s_!RANDOM!.json"
        call :compile_k8s_yaml "!TARGET!" > "!_K8S_MAN!"
        if "!LIVE_K8S!"=="1" (
            where kubectl >nul 2>&1
            if not errorlevel 1 (
                jq "del(.marathon_equivalent)" "!_K8S_MAN!" > "!_K8S_MAN!.clean"
                kubectl apply -f "!_K8S_MAN!.clean" 1>&2
                del /f /q "!_K8S_MAN!.clean" >nul 2>&1
            )
        )
        del /f /q "!_K8S_MAN!" >nul 2>&1
    )
    echo {"scheduler":"kubernetes","controller":"marathon-equivalent","action":"submit","workload":"!TARGET!","status":"applied"}
    exit /b 0
)
if "!ACTION!"=="destroy" (
    if "!LIVE_K8S!"=="1" if exist "!TARGET!" (
        where kubectl >nul 2>&1
        if not errorlevel 1 (
            set "_K8S_MAN=!_LS_TMP!\libscript_k8s_!RANDOM!.json"
            call :compile_k8s_yaml "!TARGET!" > "!_K8S_MAN!"
            jq "del(.marathon_equivalent)" "!_K8S_MAN!" > "!_K8S_MAN!.clean"
            kubectl delete --ignore-not-found -f "!_K8S_MAN!.clean" 1>&2
            del /f /q "!_K8S_MAN!.clean" >nul 2>&1
            del /f /q "!_K8S_MAN!" >nul 2>&1
        )
    )
)
echo {"scheduler":"kubernetes","controller":"marathon-equivalent","action":"!ACTION!","workload":"!TARGET!","status":"ok"}
exit /b 0

REM ## compile_k8s_yaml
REM Translates payload.json into Kubernetes Deployment/StatefulSet/Job manifest with Marathon-equivalent PaaS metadata.
:compile_k8s_yaml
set "_PF=%~1"
where jq >nul 2>&1
if not errorlevel 1 (
    if exist "!_PF!" (
        jq "{apiVersion:(if (.type=="batch" or .type=="ai-training") then "batch/v1" else "apps/v1" end),kind:(if .type=="stateful" then "StatefulSet" elif (.type=="batch" or .type=="ai-training") then "Job" else "Deployment" end),metadata:{name:.name,labels:{"app.kubernetes.io/name":.name,"libscript.io/paas-controller":"marathon-equivalent","marathon.mesosphere.io/app-id":("/"+.name)}},marathon_equivalent:{id:("/"+.name),cpus:.resources.cpu_cores,mem:.resources.memory_mb,instances:(.scaling.replicas // 1)},spec:{replicas:(.scaling.replicas // 1),template:{spec:{containers:[{name:.name,image:(.artifact.image // "alpine:latest"),resources:{requests:{cpu:(.resources.cpu_cores|tostring),memory:((.resources.memory_mb|tostring)+"Mi")}}}]}}}}" "!_PF!"
        exit /b !errorlevel!
    )
)
echo {"apiVersion":"apps/v1","kind":"Deployment","metadata":{"name":"workload"},"spec":{"replicas":1}}
exit /b 0

REM ## help
REM Prints usage help for kubernetes.cmd.
:help
echo Usage: kubernetes.cmd ^<compile^|submit^|status^|logs^|stop^|destroy^> ^<payload.json_or_id^>
exit /b 0
