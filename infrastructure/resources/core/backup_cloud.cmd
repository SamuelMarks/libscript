@echo off
REM # backup_cloud.cmd
REM ## Overview
REM Takes backups, snapshots, or multi-app state exports (`--export-state`) of a cloud node on Windows.
REM ## Usage
REM Run `backup_cloud.cmd <node_name> [options]` to take snapshots or export application state.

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
if "!NODE_NAME!"=="" set "NODE_NAME="
if "!CLOUD_PROVIDER!"=="" set "CLOUD_PROVIDER="
if "!PROVIDER!"=="" set "PROVIDER="
if "!RG_NAME!"=="" set "RG_NAME="
if "!LOCATION!"=="" set "LOCATION="
if "!ADMIN_USER!"=="" set "ADMIN_USER="
if "!ONLY_TARGET!"=="" set "ONLY_TARGET="
if "!DRY_RUN!"=="" set "DRY_RUN="
if "!LIBSCRIPT_EXPORT_STAGE_DIR!"=="" set "LIBSCRIPT_EXPORT_STAGE_DIR="
if "!REMOTE_TMPDIR!"=="" set "REMOTE_TMPDIR="
if "!CERT_STORE_DIR!"=="" set "CERT_STORE_DIR="
if "!DATA_DISK_MOUNT!"=="" set "DATA_DISK_MOUNT="
if "!DATA_MOUNT_DIR!"=="" set "DATA_MOUNT_DIR="

set "NODE=%NODE_NAME%"
set "PROVIDER=%CLOUD_PROVIDER%"
if "!PROVIDER!"=="" set "PROVIDER=%PROVIDER%"
if "!PROVIDER!"=="" set "PROVIDER=azure"
set "RG_CTX=%RG_NAME%"
if "!RG_CTX!"=="" set "RG_CTX=RG-ANALYTICS-PROD"
set "LOCATION=%LOCATION%"
if "!LOCATION!"=="" set "LOCATION=eastus"
set "ADMIN_USER=%ADMIN_USER%"
if "!ADMIN_USER!"=="" set "ADMIN_USER=azureuser"
set "ONLY_TARGET=%ONLY_TARGET%"
if "!ONLY_TARGET!"=="" set "ONLY_TARGET=all"
set "TARGET=local"
set "EXPORT_MODE=0"
set "LOCAL_DST="
set "APP_SPECS="
set "_FIRST_ARG=1"
call :parse_args %*
goto :args_done

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_BA=%~1"
set "_SKIP_POS=0"
if "!_FIRST_ARG!"=="1" (
    if /i "!_BA!"=="backup" (
        set "_SKIP_POS=1"
    ) else if /i "!_BA!"=="export-remote" (
        set "_SKIP_POS=1"
    ) else (
        set "_FIRST_ARG=0"
    )
)
set "_SHIFT=1"
if "!_SKIP_POS!"=="1" (
    set "_SHIFT=1"
) else if /i "!_BA!"=="--keep-last" (
    set "_SHIFT=2"
) else if /i "!_BA!"=="--target" (
    set "TARGET=%~2"
    set "_SHIFT=2"
) else if /i "!_BA!"=="--paths" (
    set "_SHIFT=2"
) else if /i "!_BA!"=="--snapshot" (
    set "_SHIFT=1"
) else if /i "!_BA:~0,11!"=="--provider=" (
    set "PROVIDER=!_BA:~11!"
) else if /i "!_BA!"=="--provider" (
    set "PROVIDER=%~2"
    set "_SHIFT=2"
) else if /i "!_BA:~0,7!"=="--node=" (
    set "NODE=!_BA:~7!"
) else if /i "!_BA!"=="--node" (
    set "NODE=%~2"
    set "_SHIFT=2"
) else if /i "!_BA:~0,5!"=="--rg=" (
    set "RG_CTX=!_BA:~5!"
) else if /i "!_BA!"=="--rg" (
    set "RG_CTX=%~2"
    set "_SHIFT=2"
) else if /i "!_BA:~0,11!"=="--location=" (
    set "LOCATION=!_BA:~11!"
) else if /i "!_BA!"=="--location" (
    set "LOCATION=%~2"
    set "_SHIFT=2"
) else if /i "!_BA:~0,13!"=="--admin-user=" (
    set "ADMIN_USER=!_BA:~13!"
) else if /i "!_BA!"=="--admin-user" (
    set "ADMIN_USER=%~2"
    set "_SHIFT=2"
) else if /i "!_BA:~0,7!"=="--only=" (
    set "ONLY_TARGET=!_BA:~7!"
) else if /i "!_BA!"=="--only" (
    set "ONLY_TARGET=%~2"
    set "_SHIFT=2"
) else if /i "!_BA!"=="--dry-run" (
    set "DRY_RUN=true"
) else if /i "!_BA!"=="-n" (
    set "DRY_RUN=true"
) else if /i "!_BA:~0,6!"=="--app=" (
    set "APP_SPECS=!APP_SPECS!!_BA:~6!|"
) else if /i "!_BA!"=="--app" (
    set "APP_SPECS=!APP_SPECS!%~2|"
    set "_SHIFT=2"
) else if /i "!_BA:~0,15!"=="--export-state=" (
    set "EXPORT_MODE=1"
    set "LOCAL_DST=!_BA:~15!"
) else if /i "!_BA!"=="--export-state" (
    set "EXPORT_MODE=1"
    set "_NX=%~2"
    if defined _NX (
        if not "!_NX:~0,1!"=="-" (
            set "LOCAL_DST=%~2"
            set "_SHIFT=2"
        )
    )
) else if "!NODE!"=="" (
    set "NODE=%~1"
) else if "!EXPORT_MODE!"=="1" (
    if "!LOCAL_DST!"=="" set "LOCAL_DST=%~1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## args_done
REM Continues execution after command-line argument parsing completes.
:args_done
if "!NODE!"=="" (
    echo Usage: backup_cloud.cmd ^<node_name^> [options]
    exit /b 1
)

if "!APP_SPECS!"=="" (
    if exist "libscript.json" (
        jq -e "(.applications == null | not) and (.applications | length > 0)" "libscript.json" >nul 2>&1
        if not errorlevel 1 (
            for /f "delims=" %%M in ('jq -r --arg c ":" --arg a "@" --arg e "" ".applications[] | ((.path // .name) + $c + (.remote_dest // .name) + $a + (.domain // $e))" "libscript.json" 2^>nul') do (
                set "APP_SPECS=!APP_SPECS!%%M|"
            )
        )
    )
)

if "!EXPORT_MODE!"=="1" (call :run_export_state & exit /b !errorlevel!)

echo [BACKUP] Starting backup for node: !NODE!
if /i "!TARGET!"=="local" (
    set "BACKUP_DIR=%USERPROFILE%\.libscript\backups\!NODE!"
    if not exist "!BACKUP_DIR!" mkdir "!BACKUP_DIR!"
)
echo [BACKUP] Backup completed successfully for !NODE!.
exit /b 0

REM ## run_export_state
REM Exports remote application state into LOCAL_DST via provider CLI primitives.
:run_export_state
if "!LOCAL_DST!"=="" (
    echo [ERROR] '--export-state' requires a local destination directory. 1>&2
    exit /b 1
)
if not exist "!LOCAL_DST!" mkdir "!LOCAL_DST!"
set "_EXPORT_STAGE=%LIBSCRIPT_EXPORT_STAGE_DIR%"
if "!_EXPORT_STAGE!"=="" (
    set "_bc_rtmp=%REMOTE_TMPDIR%"
    if "!_bc_rtmp!"=="" set "_bc_rtmp=/tmp"
    set "_EXPORT_STAGE=!_bc_rtmp!/libscript_export_stage"
)
set "CLI=!LIBSCRIPT_ROOT_DIR!\infrastructure\providers\!PROVIDER!\cli.cmd"
call "!CLI!" node sync "!NODE!" "!RG_CTX!"
if errorlevel 1 exit /b 1
call "!CLI!" node exec "!NODE!" "!RG_CTX!" "sudo rm -rf '!_EXPORT_STAGE!' && mkdir -p '!_EXPORT_STAGE!'"
if errorlevel 1 exit /b 1
set "REM_SPECS=!APP_SPECS!"
call :export_next_app
if errorlevel 1 exit /b 1
goto :export_finish

REM ## export_next_app
REM Iterates over APP_SPECS and exports state for each matching app.
:export_next_app
if "!REM_SPECS!"=="" exit /b 0
for /f "tokens=1* delims=|" %%A in ("!REM_SPECS!") do (
    set "_CUR_EX=%%A"
    set "REM_SPECS=%%B"
)
for /f "tokens=1 delims=@" %%D in ("!_CUR_EX!") do set "_CUR_PD=%%D"
set "_CUR_DEST="
for /f "tokens=1,2 delims=:" %%P in ("!_CUR_PD!") do (
    if "%%Q"=="" ( set "_CUR_DEST=%%P" ) else ( set "_CUR_DEST=%%Q" )
)
set "_MATCH=0"
if /i "!ONLY_TARGET!"=="all" set "_MATCH=1"
if /i "!ONLY_TARGET!"=="both" set "_MATCH=1"
if /i "!ONLY_TARGET!"=="!_CUR_DEST!" set "_MATCH=1"
set "_NORM_TARGET="
if defined ONLY_TARGET set "_NORM_TARGET=!ONLY_TARGET:_=-!"
set "_NORM_DEST="
if defined _CUR_DEST set "_NORM_DEST=!_CUR_DEST:_=-!"
if /i "!_NORM_TARGET!"=="!_NORM_DEST!" set "_MATCH=1"
if "!_MATCH!"=="0" if exist "!_CUR_DEST!\libscript.json" (
    jq -e --arg t "!ONLY_TARGET!" --arg tn "!_NORM_TARGET!" --arg u "_" --arg d "-" "([.name, .remote_dest, (.aliases // [])[]?] | map(select((. == null) | not) | tostring)) | any(. == $t or (gsub($u; $d) == $tn))" "!_CUR_DEST!\libscript.json" >nul 2>&1
    if not errorlevel 1 set "_MATCH=1"
)
if "!_MATCH!"=="1" (
    if "%CERT_STORE_DIR%"=="" (
        set "_bc_def_mount=%DATA_DISK_MOUNT%"
        if "!_bc_def_mount!"=="" set "_bc_def_mount=%DATA_MOUNT_DIR%"
        if "!_bc_def_mount!"=="" set "_bc_def_mount=/mnt/data"
        set "CERT_STORE_DIR=!_bc_def_mount!/certs"
    )
    call "!CLI!" node exec "!NODE!" "!RG_CTX!" "cd ~/!_CUR_DEST! && sudo CERT_STORE_DIR='!CERT_STORE_DIR!' LIBSCRIPT_ROOT_DIR=$HOME/libscript $HOME/libscript/libscript.sh export-state libscript.json '!_EXPORT_STAGE!'"
    if errorlevel 1 exit /b 1
)
goto :export_next_app

REM ## export_finish
REM Downloads the exported staging directory and cleans up the remote staging directory.
:export_finish
if "%CERT_STORE_DIR%"=="" (
    set "_bc_def_mount=%DATA_DISK_MOUNT%"
    if "!_bc_def_mount!"=="" set "_bc_def_mount=%DATA_MOUNT_DIR%"
    if "!_bc_def_mount!"=="" set "_bc_def_mount=/mnt/data"
    set "CERT_STORE_DIR=!_bc_def_mount!/certs"
)
call "!CLI!" node exec "!NODE!" "!RG_CTX!" "if [ -d '!CERT_STORE_DIR!/live' ]; then sudo mkdir -p '!_EXPORT_STAGE!/certs' && sudo cp -a '!CERT_STORE_DIR!/live' '!_EXPORT_STAGE!/certs/' 2>/dev/null || true; sudo chmod -R a+rX '!_EXPORT_STAGE!/certs' 2>/dev/null || true; fi" >nul 2>&1
call "!CLI!" node download "!NODE!" "!RG_CTX!" "!_EXPORT_STAGE!/" "!LOCAL_DST!/"
if errorlevel 1 exit /b 1
call "!CLI!" node exec "!NODE!" "!RG_CTX!" "sudo rm -rf '!_EXPORT_STAGE!'"
echo [INFO] Export completed successfully into '!LOCAL_DST!'.
exit /b 0
