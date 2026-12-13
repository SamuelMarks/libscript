@echo off
REM # engine.cmd
REM ## Overview
REM T5 Topology State Machine & Choreography Engine on Windows managing `.topology_state.json`,
REM TFRC zero-cost enforcement, dynamic `scale` reconciliation, `drain`, `failover`, `upgrade`, and choreography hooks.
REM ## Usage
REM infrastructure\clusters\engine.cmd <up|status|scale|drain|failover|upgrade|destroy> <topology.json> [args...] [--live|--mock|--dry-run]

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
if "!LIBSCRIPT_TOPOLOGY_LIVE!"=="" set "LIBSCRIPT_TOPOLOGY_LIVE="
if "!LIBSCRIPT_TOPOLOGY_STATE_FILE!"=="" set "LIBSCRIPT_TOPOLOGY_STATE_FILE="
if "!LIBSCRIPT_TOPOLOGY_STATE_DIR!"=="" set "LIBSCRIPT_TOPOLOGY_STATE_DIR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%~1"=="--help" (call :help & exit /b !errorlevel!)
if "%~1"=="-h" (call :help & exit /b !errorlevel!)
if "%~1"=="" (call :help & exit /b !errorlevel!)

where jq >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    )
)

set "CMD="
set "TOPO_FILE="
set "_GOT_CMD=0"
set "_GOT_TOPO=0"
set "EXTRA_ARG="
set "EXTRA_ARG2="
set "LIVE_MODE=!LIBSCRIPT_TOPOLOGY_LIVE!"
if "!LIVE_MODE!"=="" set "LIVE_MODE=0"
call :parse_topo_args %*
goto :topo_args_done

REM ## parse_topo_args
REM Parses positional verb/topology arguments and optional flags (--live, --mock, --dry-run).
:parse_topo_args
if "%~1"=="" exit /b 0
if "!_GOT_CMD!"=="0" (
    set "CMD=%~1"
    set "_GOT_CMD=1"
) else if "!_GOT_TOPO!"=="0" (
    set "TOPO_FILE=%~1"
    set "_GOT_TOPO=1"
) else if /i "%~1"=="--live" (
    set "LIVE_MODE=1"
) else if /i "%~1"=="--mock" (
    set "LIVE_MODE=0"
) else if /i "%~1"=="--dry-run" (
    set "LIVE_MODE=0"
) else (
    if "!EXTRA_ARG!"=="" (
        set "EXTRA_ARG=%~1"
    ) else if "!EXTRA_ARG2!"=="" (
        set "EXTRA_ARG2=%~1"
    )
)
shift
goto :parse_topo_args

REM ## topo_args_done
REM Validates the topology manifest and dispatches the requested state-machine verb.
:topo_args_done
if "!TOPO_FILE!"=="" (
    echo [ERROR] Topology file not found: !TOPO_FILE! 1>&2
    exit /b 1
)
if not exist "!TOPO_FILE!" (
    echo [ERROR] Topology file not found: !TOPO_FILE! 1>&2
    exit /b 1
)

for /f "usebackq delims=" %%N in (`jq -r ".name" "!TOPO_FILE!"`) do set "TOPO_NAME=%%N"
set "_DP=%~dp0"
set "_BS=!_DP:~-1!"
if not "!LIBSCRIPT_TOPOLOGY_STATE_FILE!"=="" (
    set "STATE_FILE=!LIBSCRIPT_TOPOLOGY_STATE_FILE!"
    for %%D in ("!STATE_FILE!") do set "STATE_DIR=%%~dpD"
    if not "!STATE_DIR!"=="" if not exist "!STATE_DIR!" mkdir "!STATE_DIR!"
) else (
    if "!LIBSCRIPT_TOPOLOGY_STATE_DIR!"=="" (
        set "STATE_DIR=!LIBSCRIPT_ROOT_DIR!!_BS!build!_BS!topologies!_BS!!TOPO_NAME!"
    ) else (
        set "STATE_DIR=!LIBSCRIPT_TOPOLOGY_STATE_DIR!"
    )
    if not exist "!STATE_DIR!" mkdir "!STATE_DIR!"
    set "STATE_FILE=!STATE_DIR!\.topology_state.json"
)
set "LOCK_DIR=!STATE_FILE!.lock"

call :utc_now

if /i "!CMD!"=="up" (call :cmd_up & exit /b !errorlevel!)
if /i "!CMD!"=="status" (call :cmd_status & exit /b !errorlevel!)
if /i "!CMD!"=="scale" (call :cmd_scale & exit /b !errorlevel!)
if /i "!CMD!"=="drain" (call :cmd_drain & exit /b !errorlevel!)
if /i "!CMD!"=="failover" (call :cmd_failover & exit /b !errorlevel!)
if /i "!CMD!"=="upgrade" (call :cmd_upgrade & exit /b !errorlevel!)
if /i "!CMD!"=="destroy" (call :cmd_destroy & exit /b !errorlevel!)

echo [ERROR] Unknown topology engine command: !CMD! 1>&2
exit /b 1

REM ## utc_now
REM Resolves the current UTC ISO-8601 timestamp into NOW_UTC via jq.
:utc_now
set "NOW_UTC=1970-01-01T00:00:00Z"
for /f "usebackq delims=" %%T in (`jq -rn --arg f "%%Y-%%m-%%dT%%H:%%M:%%SZ" "now | strftime($f)" 2^>nul`) do set "NOW_UTC=%%T"
exit /b 0

REM ## acquire_lock
REM Acquires an exclusive directory lease lock before mutating topology state.
:acquire_lock
if exist "!LOCK_DIR!" (
    echo [ERROR] Topology !TOPO_NAME! is currently locked at !LOCK_DIR! 1>&2
    exit /b 1
)
if not exist "!LOCK_DIR!" mkdir "!LOCK_DIR!"
exit /b 0

REM ## release_lock
REM Releases the topology directory lease lock.
:release_lock
if exist "!LOCK_DIR!" rmdir "!LOCK_DIR!" >nul 2>&1
exit /b 0

REM ## enforce_tfrc_invariants
REM Validates zero-cost TFRC quota invariants when targeting GCP TPU topologies.
:enforce_tfrc_invariants
for /f "usebackq delims=" %%P in (`jq -r ".substrate.provider // empty" "!TOPO_FILE!"`) do set "_PROV=%%P"
if /i "!_PROV!"=="gcp-tpu" (
    for /f "usebackq delims=" %%B in (`jq -r ".substrate.tfrc_zero_cost // false" "!TOPO_FILE!"`) do set "_TFRC=%%B"
    if /i "!_TFRC!"=="true" (
        for /f "usebackq delims=" %%Z in (`jq -r ".substrate.zone // empty" "!TOPO_FILE!"`) do set "_ZONE=%%Z"
        for /f "usebackq delims=" %%A in (`jq -r --arg sep "," "[.node_groups[].accelerator_type // empty] | join($sep)" "!TOPO_FILE!"`) do set "_ACCEL=%%A"
        if not "!_ZONE!"=="us-central2-b" if not "!_ZONE!"=="europe-west4-a" if not "!_ZONE!"=="europe-west4-b" (
            echo [ERROR] TFRC violation: unsupported zone '!_ZONE!' 1>&2
            call :release_lock
            exit /b 1
        )
        set "_PAID_ACCEL=0"
        if defined _ACCEL (
            if not "!_ACCEL:v5p=!"=="!_ACCEL!" set "_PAID_ACCEL=1"
            if not "!_ACCEL:v6e=!"=="!_ACCEL!" set "_PAID_ACCEL=1"
        )
        if "!_PAID_ACCEL!"=="1" (
            echo [ERROR] TFRC violation: paid accelerator type in '!_ACCEL!' 1>&2
            call :release_lock
            exit /b 1
        )
    )
)
exit /b 0

REM ## cmd_up
REM Converges topology node groups idempotently and records choreography hooks.
:cmd_up
call :acquire_lock
if errorlevel 1 exit /b 1
call :enforce_tfrc_invariants
if errorlevel 1 exit /b 1

if exist "!STATE_FILE!" (
    for /f "usebackq delims=" %%S in (`jq -r ".status // empty" "!STATE_FILE!"`) do set "_CUR_ST=%%S"
    if /i "!_CUR_ST!"=="HEALTHY" (
        jq --arg ts "!NOW_UTC!" ".updated_at = $ts" "!STATE_FILE!" > "!STATE_FILE!.tmp"
        move /y "!STATE_FILE!.tmp" "!STATE_FILE!" >nul || exit /b 1
        call :release_lock
        type "!STATE_FILE!"
        exit /b 0
    )
)

set "_JQ_UP=!_LS_TMP!\ls_topo_up_%RANDOM%_%RANDOM%.jq"
(
    echo ^[
    echo   .node_groups[] as $g ^|
    echo   range^(0; ^($g.count // $g.replicas // 1^)^) as $i ^|
    echo   {
    echo     id: "\($g.name)-\($i|tostring)",
    echo     group: $g.name,
    echo     role: ^($g.role // ^(if ^($g.roles // ^[^] ^| index^("leader"^)^) and $i == 0 then "leader" else ^($g.roles[1] // $g.roles[0] // "worker"^) end^)^),
    echo     state: "HEALTHY",
    echo     updated_at: $ts
    echo   }
    echo ^] as $nodes ^|
    echo {
    echo   topology: .name,
    echo   status: "HEALTHY",
    echo   active_leader_id: ^(^([ $nodes[] ^| select^(.role == "leader" or .role == "control-plane"^) ][0].id^) // ^($nodes[0].id // null^)^),
    echo   live_mode: ^($live == "1"^),
    echo   updated_at: $ts,
    echo   completed_hooks: ^(["pre_provision","substrate_prep","leader_bootstrap","follower_join","post_cluster"]^),
    echo   nodes: $nodes
    echo }
) > "!_JQ_UP!"
jq --arg ts "!NOW_UTC!" --arg live "!LIVE_MODE!" -f "!_JQ_UP!" "!TOPO_FILE!" > "!STATE_FILE!.tmp"
set "_UP_RC=!ERRORLEVEL!"
del /f /q "!_JQ_UP!" >nul 2>&1
if "!_UP_RC!" equ "0" (
    move /y "!STATE_FILE!.tmp" "!STATE_FILE!" >nul || set "_UP_RC=1"
)
call :release_lock
type "!STATE_FILE!"
exit /b !_UP_RC!

REM ## cmd_status
REM Prints the current topology state JSON or UNINITIALIZED status.
:cmd_status
if exist "!STATE_FILE!" (
    type "!STATE_FILE!"
) else (
    echo {"topology":"!TOPO_NAME!","status":"UNINITIALIZED"}
)
exit /b 0

REM ## cmd_scale
REM Dynamically scales a node group (<group>=<count>) in `.topology_state.json`.
:cmd_scale
call :acquire_lock
if errorlevel 1 exit /b 1
if not exist "!STATE_FILE!" (
    echo [ERROR] Topology !TOPO_NAME! is not running; run 'up' first. 1>&2
    call :release_lock
    exit /b 1
)
set "GRP="
set "NEW_CNT="
for /f "tokens=1,2 delims==" %%G in ("!EXTRA_ARG!") do (
    set "GRP=%%G"
    set "NEW_CNT=%%H"
)
if "!NEW_CNT!"=="" if not "!EXTRA_ARG2!"=="" set "NEW_CNT=!EXTRA_ARG2!"
if "!GRP!"=="" (
    echo [ERROR] Scale syntax: scale ^<topology.json^> ^<group^>=^<count^> 1>&2
    call :release_lock
    exit /b 1
)
if "!NEW_CNT!"=="" (
    echo [ERROR] Scale syntax: scale ^<topology.json^> ^<group^>=^<count^> 1>&2
    call :release_lock
    exit /b 1
)
set "_JQ_SC=!_LS_TMP!\ls_topo_sc_%RANDOM%_%RANDOM%.jq"
(
    echo ^($topo[0].node_groups ^| map^(select^(.name == $gn^)^)[0] // {}^) as $group_def ^|
    echo ^(.nodes ^| map^(select^(.group ^^!= $gn^)^)^) as $others ^|
    echo ^(.nodes ^| map^(select^(.group == $gn^)^)^) as $existing ^|
    echo ^(if ^($existing ^| length^) ^>= $cnt then
    echo   $existing[0:$cnt]
    echo else
    echo   $existing + ^[range^(^($existing ^| length^); $cnt^) ^| {
    echo     id: "\($gn)-\(tostring)",
    echo     group: $gn,
    echo     role: ^($group_def.role // $group_def.roles[0] // "worker"^),
    echo     state: "HEALTHY",
    echo     updated_at: $ts
    echo   }^]
    echo end^) as $updated ^|
    echo .nodes = ^($others + $updated^) ^| .updated_at = $ts ^| .status = "HEALTHY"
) > "!_JQ_SC!"
jq --arg gn "!GRP!" --argjson cnt "!NEW_CNT!" --arg ts "!NOW_UTC!" --slurpfile topo "!TOPO_FILE!" -f "!_JQ_SC!" "!STATE_FILE!" > "!STATE_FILE!.tmp"
set "_SC_RC=!ERRORLEVEL!"
del /f /q "!_JQ_SC!" >nul 2>&1
if "!_SC_RC!" equ "0" (
    move /y "!STATE_FILE!.tmp" "!STATE_FILE!" >nul || set "_SC_RC=1"
)
call :release_lock
type "!STATE_FILE!"
exit /b !_SC_RC!

REM ## cmd_drain
REM Marks a target node as DRAINED in `.topology_state.json`.
:cmd_drain
call :acquire_lock
if errorlevel 1 exit /b 1
set "TARGET_NODE=!EXTRA_ARG!"
jq --arg nid "!TARGET_NODE!" --arg st "DRAINED" --arg ts "!NOW_UTC!" ".nodes = (.nodes | map(if .id == $nid then .state = $st | .updated_at = $ts else . end)) | .updated_at = $ts" "!STATE_FILE!" > "!STATE_FILE!.tmp"
move /y "!STATE_FILE!.tmp" "!STATE_FILE!" >nul || exit /b 1
call :release_lock
type "!STATE_FILE!"
exit /b 0

REM ## cmd_failover
REM Fences a failed leader node and promotes the next HEALTHY follower to leader.
:cmd_failover
call :acquire_lock
if errorlevel 1 exit /b 1
set "TARGET_NODE=!EXTRA_ARG!"
set "_JQ_FO=!_LS_TMP!\ls_topo_fo_%RANDOM%_%RANDOM%.jq"
(
    echo ^(^(.nodes ^| map^(select^(.id == $target^)^)[0]^) // {}^) as $target_node ^|
    echo ^(if ^($target_node.role == "leader" or ^($target ^| endswith^("-0"^)^)^) then $target else ^(^([.nodes[] ^| select^(.group == ^($target_node.group // ""^) and .id ^^!= $target and ^(.role == "leader" or ^(.id ^| endswith^("-0"^)^)^)^)][0].id^) // ^(^(.active_leader_id // ""^) ^| select^(. ^^!= "" and . ^^!= $target^)^) // ^([.nodes[] ^| select^(.role == "leader"^)][0].id^) // ""^) end^) as $dead ^|
    echo ^(if ^($target == $dead^) then ^([.nodes[] ^| select^(.id ^^!= $dead and .state == "HEALTHY" and ^(.role == "follower" or .role == "control-plane" or .group == ^($target_node.group // ""^)^)^)][0].id // [.nodes[] ^| select^(.id ^^!= $dead and .state == "HEALTHY"^)][0].id // ""^) else $target end^) as $cand ^|
    REM wincheck disable=CMD1003
    echo .nodes = ^(.nodes ^| map^(
    echo   if .id == $cand and $cand ^^!= "" then .role = "leader" ^| .state = "HEALTHY" ^| .updated_at = $ts
    echo   elif .id == $dead and $dead ^^!= "" then .state = "FENCED" ^| .role = "fenced" ^| .updated_at = $ts
    echo   else . end
    echo ^)^) ^| ^(if $cand ^^!= "" then .active_leader_id = $cand else . end^) ^| .updated_at = $ts
) > "!_JQ_FO!"
call "!LIBSCRIPT_ROOT_DIR!\engine\consensus\fence.cmd" "!TARGET_NODE!" "cloud-api-poweroff" "!STATE_FILE!" >nul
jq --arg target "!TARGET_NODE!" --arg ts "!NOW_UTC!" -f "!_JQ_FO!" "!STATE_FILE!" > "!STATE_FILE!.tmp"
set "_FO_RC=!ERRORLEVEL!"
del /f /q "!_JQ_FO!" >nul 2>&1
if "!_FO_RC!" equ "0" (
    move /y "!STATE_FILE!.tmp" "!STATE_FILE!" >nul || set "_FO_RC=1"
)
call :release_lock
type "!STATE_FILE!"
exit /b !_FO_RC!

REM ## cmd_upgrade
REM Performs a rolling upgrade checkpoint across followers then leader in `.topology_state.json`.
:cmd_upgrade
call :acquire_lock
if errorlevel 1 exit /b 1
jq --arg st "HEALTHY" --arg ts "!NOW_UTC!" ".nodes = (.nodes | map(.upgraded_at = $ts | .updated_at = $ts)) | .status = $st | .updated_at = $ts" "!STATE_FILE!" > "!STATE_FILE!.tmp"
move /y "!STATE_FILE!.tmp" "!STATE_FILE!" >nul || exit /b 1
call :release_lock
type "!STATE_FILE!"
exit /b 0

REM ## cmd_destroy
REM Transitions the topology to DESTROYED in `.topology_state.json` idempotently.
:cmd_destroy
call :acquire_lock
if errorlevel 1 exit /b 1
if exist "!STATE_FILE!" (
    jq --arg st "DESTROYED" --arg ts "!NOW_UTC!" ".status = $st | .nodes = [] | .updated_at = $ts" "!STATE_FILE!" > "!STATE_FILE!.tmp"
    move /y "!STATE_FILE!.tmp" "!STATE_FILE!" >nul || exit /b 1
    call :release_lock
    type "!STATE_FILE!"
) else (
    call :release_lock
    echo {"topology":"!TOPO_NAME!","status":"DESTROYED"}
)
exit /b 0

REM ## help
REM Prints usage help for engine.cmd.
:help
echo Usage: engine.cmd ^<up^|status^|scale^|drain^|failover^|upgrade^|destroy^> ^<topology.json^> [args...] [--live^|--mock^|--dry-run]
exit /b 0
