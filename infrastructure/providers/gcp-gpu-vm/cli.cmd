@echo off
REM # cli.cmd
REM ## Overview
REM Command-line interface for managing GCP GPU virtual machines on Windows.
REM ## Usage
REM Wraps `gcloud compute instances` to provision, start, stop, and SSH into GPU VMs. Run `libscript gcp-gpu-vm <action> [args...]`.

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
if "!GPU_ZONE!"=="" set "GPU_ZONE="
if "!GCP_PROJECT_ID!"=="" set "GCP_PROJECT_ID="
if "!GPU_DATA_DISK_SIZE!"=="" set "GPU_DATA_DISK_SIZE="
if "!LIBSCRIPT_TAG_ENABLE!"=="" set "LIBSCRIPT_TAG_ENABLE="
if "!LIBSCRIPT_TAG_KEY!"=="" set "LIBSCRIPT_TAG_KEY="
if "!LIBSCRIPT_TAG_VALUE!"=="" set "LIBSCRIPT_TAG_VALUE="

set "LOG_CMD=!LIBSCRIPT_ROOT_DIR!\engine\common\log.cmd"
if not exist "!LOG_CMD!" (
    echo [ERROR] Could not find log.cmd
    exit /b 1
)

set "ACTION=%~1"
set "GPU_NAME=%~2"

if "%ACTION%"=="--help" (
    echo Usage: gcp-gpu-vm ^<create^|delete^|start^|stop^|ssh^|install^|test^> [name]
    exit /b 0
)
if "%ACTION%"=="-h" (
    echo Usage: gcp-gpu-vm ^<create^|delete^|start^|stop^|ssh^|install^|test^> [name]
    exit /b 0
)
if "%ACTION%"=="/?" (
    echo Usage: gcp-gpu-vm ^<create^|delete^|start^|stop^|ssh^|install^|test^> [name]
    exit /b 0
)
if "%ACTION%"=="install" (
    call "!SCRIPT_DIR!\setup.cmd" %*
    exit /b !errorlevel!
)
if "%ACTION%"=="test" (
    call "!SCRIPT_DIR!\test.cmd" %*
    exit /b !errorlevel!
)
for %%V in (logs status use env ls ls-remote download uninstall install-service uninstall-service which exec run) do (
    if /i "%ACTION%"=="%%V" (
        echo [ERROR] Action '%%V' requires capability 'versioned-artifact' or 'service-daemon' ^(gcp-gpu-vm capabilities: ["cloud-operator"]^). >&2
        exit /b 1
    )
)

if "%GPU_ZONE%"=="" (
    call "!LOG_CMD!" :log_error "GPU_ZONE must be explicitly specified."
    exit /b 1
)

if "%GCP_PROJECT_ID%"=="" (
    call "!LOG_CMD!" :log_error "GCP_PROJECT_ID must be explicitly specified to prevent accidental provisioning."
    exit /b 1
)
set "PROJECT_FLAG=--project=%GCP_PROJECT_ID%"

if "%GPU_MACHINE_TYPE%"=="" set "GPU_MACHINE_TYPE=n1-standard-4"
if "%GPU_ACCELERATOR%"=="" set "GPU_ACCELERATOR=type=nvidia-tesla-t4,count=1"
if "%GPU_IMAGE_PROJECT%"=="" set "GPU_IMAGE_PROJECT=deeplearning-platform-release"
if "%GPU_IMAGE_FAMILY%"=="" set "GPU_IMAGE_FAMILY=common-cu121-debian-11"

if "%GPU_DATA_DISK_TYPE%"=="" set "GPU_DATA_DISK_TYPE=pd-balanced"

if "%ACTION%"=="create" (call :create & exit /b !errorlevel!)
if "%ACTION%"=="delete" (call :delete & exit /b !errorlevel!)
if "%ACTION%"=="start" (call :start & exit /b !errorlevel!)
if "%ACTION%"=="stop" (call :stop & exit /b !errorlevel!)
if "%ACTION%"=="ssh" (call :ssh %* & exit /b !errorlevel!)

call "!LOG_CMD!" :log_error "Unknown or missing action: %ACTION%. Supported: create, delete, start, stop, ssh."
exit /b 1

REM ## create
REM Creates and provisions the requested cloud or storage resource.
:create
if "%GPU_NAME%"=="" (
    call "!LOG_CMD!" :log_error "Usage: gpu-vm create <name>"
    exit /b 1
)
set "DISK_FLAG="
if not "%GPU_DATA_DISK_SIZE%"=="" (
    set "DISK_FLAG=--disk=name=%GPU_NAME%-data,mode=rw,boot=no,device-name=%GPU_NAME%-data"
    gcloud compute disks describe "%GPU_NAME%-data" --zone="%GPU_ZONE%" %PROJECT_FLAG% >nul 2>&1
    if errorlevel 1 (
        call "!LOG_CMD!" :log_info "Creating persistent data disk %GPU_NAME%-data (%GPU_DATA_DISK_SIZE%GB, %GPU_DATA_DISK_TYPE%)..."
        
        set "TAGS_ARG="
        if exist "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" (
            call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" :init
            if "!LIBSCRIPT_TAG_ENABLE!"=="true" (
                set "TAGS_ARG=--labels=!LIBSCRIPT_TAG_KEY!=!LIBSCRIPT_TAG_VALUE!"
            )
        )
        
        gcloud compute disks create "%GPU_NAME%-data" --size="%GPU_DATA_DISK_SIZE%GB" --type="%GPU_DATA_DISK_TYPE%" --zone="%GPU_ZONE%" %PROJECT_FLAG% !TAGS_ARG!
    ) else (
        call "!LOG_CMD!" :log_info "Data disk %GPU_NAME%-data already exists."
    )
)

call "!LOG_CMD!" :log_info "Checking if GPU VM %GPU_NAME% exists in zone %GPU_ZONE%..."
gcloud compute instances describe "%GPU_NAME%" --zone="%GPU_ZONE%" %PROJECT_FLAG% >nul 2>&1
if "%errorlevel%" equ "0" (
    call "!LOG_CMD!" :log_info "GPU VM %GPU_NAME% already exists. Skipping creation."
) else (
    call "!LOG_CMD!" :log_info "Creating GPU VM %GPU_NAME% (%GPU_MACHINE_TYPE%, %GPU_ACCELERATOR%) in %GPU_ZONE%..."
    
    set "TAGS_ARG="
    if exist "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" :init
        if "!LIBSCRIPT_TAG_ENABLE!"=="true" (
            set "TAGS_ARG=--labels=!LIBSCRIPT_TAG_KEY!=!LIBSCRIPT_TAG_VALUE!"
        )
    )
    
    gcloud compute instances create "%GPU_NAME%" --zone="%GPU_ZONE%" --machine-type="%GPU_MACHINE_TYPE%" --accelerator="%GPU_ACCELERATOR%" --image-project="%GPU_IMAGE_PROJECT%" --image-family="%GPU_IMAGE_FAMILY%" "--maintenance-policy=TERMINATE" %DISK_FLAG% %PROJECT_FLAG% !TAGS_ARG!
    call "!LOG_CMD!" :log_info "GPU VM %GPU_NAME% created successfully."
)
exit /b 0

REM ## delete
REM Deletes the specified cloud or storage resource.
:delete
if "%GPU_NAME%"=="" (
    call "!LOG_CMD!" :log_error "Usage: gpu-vm delete <name>"
    exit /b 1
)
if exist "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" :libscript_verify_managed gcp gpu-vm "%GPU_NAME%" "%GPU_ZONE%"
    if errorlevel 1 exit /b 1
)
call "!LOG_CMD!" :log_info "Deleting GPU VM %GPU_NAME% in zone %GPU_ZONE%..."
gcloud compute instances describe "%GPU_NAME%" --zone="%GPU_ZONE%" %PROJECT_FLAG% >nul 2>&1
if "%errorlevel%" equ "0" (
    gcloud compute instances delete "%GPU_NAME%" --zone="%GPU_ZONE%" %PROJECT_FLAG% --quiet
) else (
    call "!LOG_CMD!" :log_info "GPU VM %GPU_NAME% already deleted or not found."
)
call "!LOG_CMD!" :log_info "GPU VM %GPU_NAME% deleted."
gcloud compute disks describe "%GPU_NAME%-data" --zone="%GPU_ZONE%" %PROJECT_FLAG% >nul 2>&1
if "%errorlevel%" equ "0" (
    if exist "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\infrastructure\resources\core\tags.cmd" :libscript_verify_managed gcp volume "%GPU_NAME%-data" "%GPU_ZONE%"
        if errorlevel 1 exit /b 1
    )
    call "!LOG_CMD!" :log_info "Deleting attached data disk %GPU_NAME%-data..."
    gcloud compute disks delete "%GPU_NAME%-data" --zone="%GPU_ZONE%" %PROJECT_FLAG% --quiet
)
exit /b 0

REM ## start
REM Starts the stopped cloud virtual machine instance.
:start
if "%GPU_NAME%"=="" (
    call "!LOG_CMD!" :log_error "Usage: gpu-vm start <name>"
    exit /b 1
)
call "!LOG_CMD!" :log_info "Starting GPU VM %GPU_NAME% in zone %GPU_ZONE%..."
gcloud compute instances start "%GPU_NAME%" --zone="%GPU_ZONE%" %PROJECT_FLAG%
exit /b 0

REM ## stop
REM Stops the running cloud virtual machine instance.
:stop
if "%GPU_NAME%"=="" (
    call "!LOG_CMD!" :log_error "Usage: gpu-vm stop <name>"
    exit /b 1
)
call "!LOG_CMD!" :log_info "Stopping GPU VM %GPU_NAME% in zone %GPU_ZONE%..."
gcloud compute instances stop "%GPU_NAME%" --zone="%GPU_ZONE%" %PROJECT_FLAG%
exit /b 0

REM ## ssh
REM Opens an interactive SSH session or runs a remote command on the target cloud VM.
:ssh
if "%GPU_NAME%"=="" (
    call "!LOG_CMD!" :log_error "Usage: gpu-vm ssh <name> [--detached] [--forward-port <local>:<remote>] [command]"
    exit /b 1
)
set "DETACHED="
set "FORWARD_PORT="
set "REST_ARGS="
set "_SSH_POS=0"
set "_IN_CMD=0"
call :arg_loop %*
goto :done_ssh_args

REM ## arg_loop
REM Parses command-line arguments and populates configuration variables.
:arg_loop
if "%~1"=="" exit /b 0
set "_SHIFT=1"
if "!_SSH_POS!"=="0" (
    set "_SSH_POS=1"
) else if "!_SSH_POS!"=="1" (
    set "_SSH_POS=2"
) else if "!_IN_CMD!"=="1" (
    set "REST_ARGS=!REST_ARGS! %1"
) else if "%~1"=="--detached" (
    set "DETACHED=true"
) else if "%~1"=="--forward-port" (
    set "FORWARD_PORT=%~2"
    set "_SHIFT=2"
) else (
    set "_IN_CMD=1"
    set "REST_ARGS=!REST_ARGS! %1"
)
shift
if "!_SHIFT!"=="2" shift
goto :arg_loop

REM ## done_ssh_args
REM Executes the SSH command once all passthrough arguments have been collected.
:done_ssh_args
set "SSH_FLAGS="
if not "!FORWARD_PORT!"=="" (
    set "SSH_FLAGS=--ssh-flag=-L!FORWARD_PORT!"
    call "!LOG_CMD!" :log_info "Forwarding port !FORWARD_PORT!..."
)
set "_RCMD_STR="
if defined REST_ARGS set "_RCMD_STR=!REST_ARGS:~1!"
if "!_RCMD_STR!"=="" (
    gcloud compute ssh "%GPU_NAME%" --zone="%GPU_ZONE%" %PROJECT_FLAG% !SSH_FLAGS!
) else (
    if "!DETACHED!"=="true" (
        call "!LOG_CMD!" :log_info "Running command in detached tmux session 'ml-session'"
        gcloud compute ssh "%GPU_NAME%" --zone="%GPU_ZONE%" %PROJECT_FLAG% !SSH_FLAGS! --command "tmux new-session -d -s ml-session '!_RCMD_STR!'"
    ) else (
        gcloud compute ssh "%GPU_NAME%" --zone="%GPU_ZONE%" %PROJECT_FLAG% !SSH_FLAGS! --command "!_RCMD_STR!"
    )
)
exit /b 0
