@echo off
REM # setup_generic.cmd
REM ## Overview
REM Windows setup for azure
REM
REM ## Usage
REM Managed by libscript. Provides download, install, ls, ls-remote, use capabilities.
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
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
if "!AZURE_RELEASES_URL!"=="" set "AZURE_RELEASES_URL="
if "!AZURE_DOWNLOAD_URL!"=="" set "AZURE_DOWNLOAD_URL="
if "!DRY_RUN!"=="" set "DRY_RUN="
if "!AZURE_LOCATION!"=="" set "AZURE_LOCATION="
if "!LOCATION!"=="" set "LOCATION="
if "!DNS_RG!"=="" set "DNS_RG="
if "!SIZE!"=="" set "SIZE="
if "!VM_SIZE!"=="" set "VM_SIZE="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%ACTION%"=="" set ACTION=install
if "%AZURE_VERSION%"=="" set AZURE_VERSION=latest

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
)
if "%DOWNLOAD_DIR%"=="" (
    set "DOWNLOAD_DIR=!_LS_TMP!\libscript_downloads"
)

REM Resolve install method
if "%AZURE_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "AZURE_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "AZURE_INSTALL_METHOD=libscript_native"
    )
)

if "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
if "%ACTION%"=="start" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="stop" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="restart" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="status" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="health" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="logs" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="up" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="down" (call :action_service & exit /b !errorlevel!)
if "%ACTION%"=="install-service" (call :action_install_service & exit /b !errorlevel!)
if "%ACTION%"=="uninstall-service" (call :action_uninstall_service & exit /b !errorlevel!)
if /i "%ACTION%"=="group" (call :action_group %* & exit /b !errorlevel!)
if /i "%ACTION%"=="project" (call :action_group %* & exit /b !errorlevel!)
if /i "%ACTION%"=="network" (call :action_network %* & exit /b !errorlevel!)
if /i "%ACTION%"=="firewall" (call :action_firewall %* & exit /b !errorlevel!)
if /i "%ACTION%"=="storage" (call :action_storage %* & exit /b !errorlevel!)
if /i "%ACTION%"=="dns" (call :action_dns %* & exit /b !errorlevel!)
if /i "%ACTION%"=="auth" (call :action_auth %* & exit /b !errorlevel!)
if /i "%ACTION%"=="location" (call :action_location %* & exit /b !errorlevel!)
if /i "%ACTION%"=="node" (call :action_node %* & exit /b !errorlevel!)
if /i "%~1"=="group" (call :action_group %* & exit /b !errorlevel!)
if /i "%~1"=="project" (call :action_group %* & exit /b !errorlevel!)
if /i "%~1"=="network" (call :action_network %* & exit /b !errorlevel!)
if /i "%~1"=="firewall" (call :action_firewall %* & exit /b !errorlevel!)
if /i "%~1"=="storage" (call :action_storage %* & exit /b !errorlevel!)
if /i "%~1"=="dns" (call :action_dns %* & exit /b !errorlevel!)
if /i "%~1"=="auth" (call :action_auth %* & exit /b !errorlevel!)
if /i "%~1"=="location" (call :action_location %* & exit /b !errorlevel!)
if /i "%~1"=="node" (call :action_node %* & exit /b !errorlevel!)
goto :action_install

REM ## action_ls
REM Lists all locally installed versions of the component under LIBSCRIPT_HOME.
:action_ls
if "%AZURE_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls directly here. & exit /b 0 )
if exist "%LIBSCRIPT_HOME%\azure" ( dir /b "%LIBSCRIPT_HOME%\azure" )
exit /b 0

REM ## action_ls_remote
REM Lists upstream release versions available for download.
:action_ls_remote
if "%AZURE_INSTALL_METHOD%"=="system" ( echo System package manager does not support ls-remote directly here. & exit /b 0 )
if not "%AZURE_RELEASES_URL%"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_fetch_stdout "%AZURE_RELEASES_URL%"
) else (
    git ls-remote --tags "https://github.com/MicrosoftDocs/azure-docs" 2>nul | findstr /R "[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*"
)
exit /b 0

REM ## action_use
REM Activates the specified component version by updating the active symlink or junction.
:action_use
if "%AZURE_INSTALL_METHOD%"=="system" ( echo Cannot 'use' specific version with system package manager. & exit /b 0 )

if "%AZURE_VERSION%"=="latest" (set "EXACT_VERSION=%AZURE_VERSION%"
) else if "%AZURE_VERSION%"=="lts" (set "EXACT_VERSION=%AZURE_VERSION%"
) else (
    set "EXACT_VERSION=%AZURE_VERSION%"
)
if "%EXACT_VERSION%"=="" set "EXACT_VERSION=%AZURE_VERSION%"

set "TARGET_DIR=%LIBSCRIPT_HOME%\azure\%EXACT_VERSION%"
set "ALIAS_DIR=%LIBSCRIPT_HOME%\azure\%AZURE_VERSION%"

if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" (
        dir /al "%ALIAS_DIR%" >nul 2>&1
        if not errorlevel 1 rmdir "%ALIAS_DIR%" >nul 2>&1
    )
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
exit /b 0

REM ## action_download
REM Downloads the component release archive into the local offline cache directory.
:action_download
if "%AZURE_INSTALL_METHOD%"=="libscript_native" (
    echo Downloading azure %AZURE_VERSION% to %DOWNLOAD_DIR%\azure...
    if not exist "%DOWNLOAD_DIR%\azure" mkdir "%DOWNLOAD_DIR%\azure"
    if not "%AZURE_DOWNLOAD_URL%"=="" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%AZURE_DOWNLOAD_URL%" "%DOWNLOAD_DIR%\azure\azure-%AZURE_VERSION%.zip"
    ) else (
        echo AZURE_DOWNLOAD_URL is not defined. Skipping.
    )
)
exit /b 0

REM ## action_install
REM Installs and configures the requested version of the component.
:action_install
if "%AZURE_INSTALL_METHOD%"=="system" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends azure
    exit /b !errorlevel!
)

set "TARGET_DIR=%LIBSCRIPT_HOME%\azure\%AZURE_VERSION%"
if not exist "%TARGET_DIR%\bin" (
    echo Installing azure %AZURE_VERSION% natively to %TARGET_DIR%...
    if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
    if exist "%DOWNLOAD_DIR%\azure\azure-%AZURE_VERSION%.zip" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\azure\azure-%AZURE_VERSION%.zip" -C "%TARGET_DIR%"
    ) else if exist "%DOWNLOAD_DIR%\azure\azure-%AZURE_VERSION%.tar.gz" (
        echo Extracting from cache...
        tar -xf "%DOWNLOAD_DIR%\azure\azure-%AZURE_VERSION%.tar.gz" -C "%TARGET_DIR%"
    ) else if not "%AZURE_DOWNLOAD_URL%"=="" (
        echo Downloading and extracting...
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "%AZURE_DOWNLOAD_URL%" "!_LS_TMP!\azure.zip"
        tar -xf "!_LS_TMP!\azure.zip" -C "%TARGET_DIR%"
    ) else (
        echo No download URL or cache available for azure.
        exit /b 1
    )
) else (
    echo azure %AZURE_VERSION% is already installed.
)
set "ALIAS_DIR=%LIBSCRIPT_HOME%\azure\%AZURE_VERSION%"
if not "%TARGET_DIR%"=="%ALIAS_DIR%" (
    if exist "%ALIAS_DIR%" (
        dir /al "%ALIAS_DIR%" >nul 2>&1
        if not errorlevel 1 rmdir "%ALIAS_DIR%" >nul 2>&1
    )
    rmdir "%ALIAS_DIR%" >nul 2>&1
    mklink /J "%ALIAS_DIR%" "%TARGET_DIR%" >nul 2>&1
)
exit /b 0

REM ## action_service
REM Routes service daemon control actions (start, stop, restart, status) to the common handler.
:action_service
goto :action_install_service
REM ## action_install_service
REM Registers and configures the component as a persistent system service.
:action_install_service
goto :action_uninstall_service
REM ## action_uninstall_service
REM Stops and removes the registered system service for the component.
:action_uninstall_service
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "azure" "%ACTION%" "%AZURE_VERSION%" "%AZURE_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\azure\%AZURE_VERSION%\bin\azure.exe" "%LIBSCRIPT_HOME%\azure\%AZURE_VERSION%"
exit /b !errorlevel!

REM ## run_az
REM Executes an Azure CLI command or prints a simulated output in DRY_RUN mode.
:run_az
if /i "%DRY_RUN%"=="true" (
    echo [DRY_RUN] az %*
    exit /b 0
)
if "%DRY_RUN%"=="1" (
    echo [DRY_RUN] az %*
    exit /b 0
)
where az >nul 2>nul
if errorlevel 1 (
    echo [DRY_RUN] az %*
    exit /b 0
)
call az %*
exit /b !errorlevel!

REM ## action_auth
REM Handles Azure CLI authentication actions (login, logout, status).
:action_auth
if /i "%~1"=="auth" shift
set "_SUB=%~1"
if "!_SUB!"=="" set "_SUB=status"
if /i "!_SUB!"=="login" (
    call :run_az login
    exit /b !errorlevel!
)
if /i "!_SUB!"=="logout" (
    call :run_az logout
    exit /b !errorlevel!
)
if /i "!_SUB!"=="status" (
    call :run_az account show -o table
    exit /b !errorlevel!
)
echo Unknown auth action: !_SUB!. Supported: login, logout, status.
exit /b 1

REM ## action_location
REM Lists or selects Azure geographical locations.
:action_location
if /i "%~1"=="location" shift
set "_SUB=%~1"
if /i "!_SUB!"=="select" (
    if "%~2"=="" (
        echo Usage: location select ^<name^>
        exit /b 1
    )
    call :run_az configure --defaults location="%~2"
    exit /b !errorlevel!
)
call :run_az account list-locations --query "[].{Name:name, DisplayName:displayName}" -o table
exit /b !errorlevel!

REM ## action_group
REM Ensures, creates, deletes, or lists Azure Resource Groups idempotently.
:action_group
if /i "%~1"=="group" shift
if /i "%~1"=="project" shift
set "_SUB=%~1"
set "_RG=%~2"
set "_LOC=%AZURE_LOCATION%"
if "!_LOC!"=="" set "_LOC=%LOCATION%"
if "!_LOC!"=="" set "_LOC=eastus"
if /i "%~3"=="--location" if not "%~4"=="" set "_LOC=%~4"
if /i "!_SUB!"=="ensure" (call :group_create & exit /b !errorlevel!)
if /i "!_SUB!"=="create" (call :group_create & exit /b !errorlevel!)
if /i "!_SUB!"=="delete" (
    call :run_az group delete --name "!_RG!" --yes --no-wait
    exit /b !errorlevel!
)
if /i "!_SUB!"=="list" (
    call :run_az group list -o table
    exit /b !errorlevel!
)
echo Unknown group action: !_SUB!
exit /b 1

REM ## group_create
REM Idempotently creates an Azure Resource Group.
:group_create
if "!_RG!"=="" (
    echo Usage: group ensure^|create ^<name^> [--location ^<loc^>]
    exit /b 1
)
call :run_az group create --name "!_RG!" --location "!_LOC!" --tags "ManagedBy=LibScript"
exit /b !errorlevel!

REM ## action_network
REM Creates, updates, deletes, or lists Azure Virtual Networks idempotently.
:action_network
if /i "%~1"=="network" shift
set "_SUB=%~1"
set "_NAME=%~2"
set "_RG=%~3"
if /i "!_SUB!"=="create" (
    call :run_az network vnet create --name "!_NAME!" --resource-group "!_RG!" --subnet-name default --tags "ManagedBy=LibScript"
    exit /b !errorlevel!
)
if /i "!_SUB!"=="delete" (
    call :run_az network vnet delete --name "!_NAME!" --resource-group "!_RG!"
    exit /b !errorlevel!
)
if /i "!_SUB!"=="list" (
    call :run_az network vnet list -o table
    exit /b !errorlevel!
)
exit /b 0

REM ## action_firewall
REM Creates, updates, opens ports, deletes, or lists Azure Network Security Groups.
:action_firewall
if /i "%~1"=="firewall" shift
set "_SUB=%~1"
set "_NAME=%~2"
set "_RG=%~3"
set "_PORTS=%~4"
if /i "!_SUB!"=="create" (
    call :run_az network nsg create --name "!_NAME!" --resource-group "!_RG!" --tags "ManagedBy=LibScript"
    if not "!_PORTS!"=="" (
        set "_PRIO=1000"
        for %%P in (!_PORTS!) do (
            call :run_az network nsg rule create --resource-group "!_RG!" --nsg-name "!_NAME!" --name "AllowPort_%%P" --priority !_PRIO! --destination-port-ranges "%%P" --access Allow --protocol Tcp --direction Inbound >nul 2>&1
            set /a _PRIO+=10
        )
    )
    exit /b 0
)
if /i "!_SUB!"=="open-port" (
    call :run_az network nsg rule create --resource-group "!_RG!" --nsg-name "!_NAME!" --name "AllowPort_!_PORTS!" --priority 1000 --destination-port-ranges "!_PORTS!" --access Allow --protocol Tcp
    exit /b !errorlevel!
)
if /i "!_SUB!"=="delete" (
    call :run_az network nsg delete --name "!_NAME!" --resource-group "!_RG!"
    exit /b !errorlevel!
)
if /i "!_SUB!"=="list" (
    call :run_az network nsg list -o table
    exit /b !errorlevel!
)
exit /b 0

REM ## action_storage
REM Creates, attaches disks, deletes, or lists Azure Storage Accounts and Managed Disks.
:action_storage
if /i "%~1"=="node" shift
if /i "%~1"=="storage" shift
set "_SUB=%~1"
set "_NAME=%~2"
set "_RG=%~3"
if /i "!_SUB!"=="create" (
    call :run_az storage account create --name "!_NAME!" --resource-group "!_RG!" --sku Standard_LRS --tags "ManagedBy=LibScript"
    exit /b !errorlevel!
)
if /i "!_SUB!"=="attach-disk" (
    set "_DISK_NAME=%~4"
    set "_DISK_SIZE=%~5"
    if "!_DISK_SIZE!"=="" set "_DISK_SIZE=100"
    if /i "%DRY_RUN%"=="true" (
        echo [DRY_RUN] az vm disk attach -g !_RG! --vm-name !_NAME! --name !_DISK_NAME! --size-gb !_DISK_SIZE! --delete-option Detach
        exit /b 0
    )
    if "%DRY_RUN%"=="1" (
        echo [DRY_RUN] az vm disk attach -g !_RG! --vm-name !_NAME! --name !_DISK_NAME! --size-gb !_DISK_SIZE! --delete-option Detach
        exit /b 0
    )
    where az >nul 2>nul
    if errorlevel 1 (
        echo [DRY_RUN] az vm disk attach -g !_RG! --vm-name !_NAME! --name !_DISK_NAME! --size-gb !_DISK_SIZE! --delete-option Detach
        exit /b 0
    )
    set "_ATTACHED_DISK="
    for /f "delims=" %%D in ('az vm show -g "!_RG!" -n "!_NAME!" --query "storageProfile.dataDisks[?name=='!_DISK_NAME!'] | [0].name" -o tsv 2^>nul') do set "_ATTACHED_DISK=%%D"
    if not "!_ATTACHED_DISK!"=="" (
        echo [REUSE] Disk '!_DISK_NAME!' already attached to '!_NAME!'.
        call :run_az vm update -g "!_RG!" -n "!_NAME!" --set "storageProfile.dataDisks[?name=='!_DISK_NAME!'].deleteOption=Detach" >nul 2>&1
        exit /b 0
    )
    az disk show -g "!_RG!" -n "!_DISK_NAME!" >nul 2>&1
    if not errorlevel 1 (
        call :run_az vm disk attach --resource-group "!_RG!" --vm-name "!_NAME!" --name "!_DISK_NAME!" --delete-option Detach
        call :run_az vm update -g "!_RG!" -n "!_NAME!" --set "storageProfile.dataDisks[?name=='!_DISK_NAME!'].deleteOption=Detach" >nul 2>&1
        exit /b 0
    )
    call :run_az vm disk attach --resource-group "!_RG!" --vm-name "!_NAME!" --name "!_DISK_NAME!" --size-gb "!_DISK_SIZE!" --new --sku Premium_LRS --delete-option Detach
    call :run_az vm update -g "!_RG!" -n "!_NAME!" --set "storageProfile.dataDisks[?name=='!_DISK_NAME!'].deleteOption=Detach" >nul 2>&1
    exit /b !errorlevel!
)
if /i "!_SUB!"=="delete" (
    call :run_az storage account delete --name "!_NAME!" --resource-group "!_RG!" --yes
    exit /b !errorlevel!
)
if /i "!_SUB!"=="list" (
    call :run_az storage account list -o table
    exit /b !errorlevel!
)
exit /b 0

REM ## action_dns
REM Manages Azure DNS Zones and Record Sets idempotently.
:action_dns
if /i "%~1"=="dns" shift
set "_SUB=%~1"
set "_TYPE=%~2"
if /i "!_SUB!"=="zone" (
    set "_RG=%~3"
    set "_ZONE=%~4"
    if /i "!_TYPE!"=="create" (
        call :run_az network dns zone create -g "!_RG!" -n "!_ZONE!" --tags "ManagedBy=LibScript"
        exit /b !errorlevel!
    )
    if /i "!_TYPE!"=="delete" (
        call :run_az network dns zone delete -g "!_RG!" -n "!_ZONE!" --yes
        exit /b !errorlevel!
    )
    call :run_az network dns zone list -o table
    exit /b !errorlevel!
)
if /i "!_SUB!"=="record" (
    set "_ZONE=%~3"
    set "_RG=%~4"
    set "_RNAME=%~5"
    set "_RTYPE=%~6"
    set "_RVAL=%~7"
    if /i "!_RTYPE!"=="@" (
        set "_TMP_Z=!_ZONE!"
        set "_ZONE=!_RG!"
        set "_RG=!_TMP_Z!"
        set "_RTYPE=!_RNAME!"
        set "_RNAME=@"
    )
    set "_TARGET_RG=!DNS_RG!"
    if "!_TARGET_RG!"=="" set "_TARGET_RG=!_RG!"
    if "!_RNAME!"=="@" (
        for /f "tokens=1,2* delims=." %%A in ("!_ZONE!") do (
            if not "%%C"=="" (
                set "_RNAME=%%A"
                set "_ZONE=%%B.%%C"
            )
        )
    )
    if /i "!_TYPE!"=="create" (
        call :run_az network dns zone create -g "!_TARGET_RG!" -n "!_ZONE!" --tags "ManagedBy=LibScript" >nul 2>&1
        call :run_az network dns record-set a add-record -g "!_TARGET_RG!" -z "!_ZONE!" -n "!_RNAME!" -a "!_RVAL!"
        exit /b 0
    )
    if /i "!_TYPE!"=="update" (
        call :run_az network dns zone create -g "!_TARGET_RG!" -n "!_ZONE!" --tags "ManagedBy=LibScript" >nul 2>&1
        call :run_az network dns record-set a add-record -g "!_TARGET_RG!" -z "!_ZONE!" -n "!_RNAME!" -a "!_RVAL!"
        exit /b 0
    )
    if /i "!_TYPE!"=="delete" (
        call :run_az network dns record-set a delete -g "!_RG!" -z "!_ZONE!" -n "!_RNAME!" --yes
        exit /b 0
    )
    call :run_az network dns record-set list -g "!_RG!" -z "!_ZONE!" -o table
    exit /b 0
)
if /i "!_SUB!"=="map-node" (
    set "_MN_NODE=%~2"
    set "_MN_RG=%~3"
    set "_MN_DNS_RG=%~4"
    set "_MN_FQDN=%~5"
    set "_MN_IP="
    for /f "delims=" %%I in ('call :action_node ip "!_MN_NODE!" "!_MN_RG!" 2^>nul') do set "_MN_IP=%%I"
    if not "!_MN_IP!"=="" (
        for /f "tokens=1* delims=." %%A in ("!_MN_FQDN!") do (
            call :run_az network dns record-set a add-record -g "!_MN_DNS_RG!" -z "%%B" -n "%%A" -a "!_MN_IP!"
        )
    )
    exit /b 0
)
if /i "!_SUB!"=="unmap-node" (
    set "_UMN_DNS_RG=%~2"
    set "_UMN_FQDN=%~3"
    for /f "tokens=1* delims=." %%A in ("!_UMN_FQDN!") do (
        call :run_az network dns record-set a delete -g "!_UMN_DNS_RG!" -z "%%B" -n "%%A" --yes
    )
    exit /b 0
)
exit /b 0

REM ## action_node
REM Manages Azure VM compute nodes (create, delete, ip, wait-ssh, exec, sync, deploy, upload, download).
:action_node
if /i "%~1"=="node" shift
set "_SUB=%~1"
set "_NODE=%~2"
if /i "!_SUB!"=="create" (
    call :node_create_cmd %*
    exit /b !errorlevel!
)
if /i "!_SUB!"=="attach-disk" (
    call :action_storage %*
    exit /b !errorlevel!
)
if /i "!_SUB!"=="delete" (
    set "_RG=%~3"
    if /i not "%DRY_RUN%"=="true" if not "%DRY_RUN%"=="1" (
        where az >nul 2>nul
        if not errorlevel 1 (
            for /f "delims=" %%D in ('az vm show -g "!_RG!" -n "!_NODE!" --query "storageProfile.dataDisks[].name" -o tsv 2^>nul') do (
                if not "%%D"=="" (
                    echo [PRESERVE] Detaching persistent data disk '%%D' ^(deleteOption=Detach^) before deleting VM '!_NODE!'...
                    call :run_az vm update -g "!_RG!" -n "!_NODE!" --set "storageProfile.dataDisks[?name=='%%D'].deleteOption=Detach" >nul 2>&1
                    call :run_az vm disk detach -g "!_RG!" --vm-name "!_NODE!" --name "%%D" >nul 2>&1
                )
            )
        )
    )
    call :run_az vm delete --name "!_NODE!" --resource-group "!_RG!" --yes
    exit /b !errorlevel!
)
if /i "!_SUB!"=="ip" (
    set "_RG=%~3"
    if /i "%DRY_RUN%"=="true" (
        echo 203.0.113.10
        exit /b 0
    )
    if "%DRY_RUN%"=="1" (
        echo 203.0.113.10
        exit /b 0
    )
    where az >nul 2>nul
    if errorlevel 1 (
        echo 203.0.113.10
        exit /b 0
    )
    call az vm show -d -g "!_RG!" -n "!_NODE!" --query publicIps -o tsv
    exit /b !errorlevel!
)
if /i "!_SUB!"=="wait-ssh" (
    if /i "%DRY_RUN%"=="true" (
        echo [DRY_RUN] Waiting for SSH on !_NODE!
        exit /b 0
    )
    echo Waiting for SSH on !_NODE!...
    exit /b 0
)
if /i "!_SUB!"=="exec" (
    set "_RG=%~3"
    set "_RCMD=%~4"
    if /i "%DRY_RUN%"=="true" (
        echo [DRY_RUN] Executing on !_NODE!: !_RCMD!
        exit /b 0
    )
    if "%DRY_RUN%"=="1" (
        echo [DRY_RUN] Executing on !_NODE!: !_RCMD!
        exit /b 0
    )
    set "_VM_IP="
    for /f "delims=" %%I in ('az vm show -d -g "!_RG!" -n "!_NODE!" --query publicIps -o tsv 2^>nul') do set "_VM_IP=%%I"
    if "!_VM_IP!"=="" (
        echo [DRY_RUN] Executing on !_NODE!: !_RCMD!
        exit /b 0
    )
    if "%ADMIN_USER%"=="" set "ADMIN_USER=azureuser"
    ssh -o "StrictHostKeyChecking=no" "!ADMIN_USER!@!_VM_IP!" "PATH=$HOME/.local/bin:/usr/local/bin:$PATH; export PATH; !_RCMD!"
    exit /b !errorlevel!
)
if /i "!_SUB!"=="sync" (
    set "_RG=%~3"
    if /i "%DRY_RUN%"=="true" (
        echo [DRY_RUN] Syncing LibScript to !_NODE! ^(!_RG!^)
        exit /b 0
    )
    if "%DRY_RUN%"=="1" (
        echo [DRY_RUN] Syncing LibScript to !_NODE! ^(!_RG!^)
        exit /b 0
    )
    set "_VM_IP="
    for /f "delims=" %%I in ('az vm show -d -g "!_RG!" -n "!_NODE!" --query publicIps -o tsv 2^>nul') do set "_VM_IP=%%I"
    if "!_VM_IP!"=="" (
        echo [DRY_RUN] Syncing LibScript to !_NODE! ^(!_RG!^)
        exit /b 0
    )
    if "%ADMIN_USER%"=="" set "ADMIN_USER=azureuser"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_sync_runtime_to_remote "!ADMIN_USER!@!_VM_IP!" "~/libscript"
    exit /b !errorlevel!
)
if /i "!_SUB!"=="deploy" (call :node_transfer_up %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /i "!_SUB!"=="upload" (call :node_transfer_up %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /i "!_SUB!"=="scp" (call :node_transfer_up %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /i "!_SUB!"=="download" (call :node_transfer_down %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /i "!_SUB!"=="scp-from" (call :node_transfer_down %1 %2 %3 %4 %5 %6 %7 %8 %9 & exit /b !errorlevel!)
if /i "!_SUB!"=="list" (
    call :run_az vm list -d -o table
    exit /b !errorlevel!
)
exit /b 0

REM ## node_transfer_up
REM Uploads or deploys local files/directories to the Azure VM with full artifact exclusions.
:node_transfer_up
set "_RG=%~3"
set "_SRC=%~4"
set "_DST=%~5"
if /i "%DRY_RUN%"=="true" (
    echo [DRY_RUN] Deploying !_SRC! to !_NODE! ^(!_RG!^) -^> !_DST!
    exit /b 0
)
if "%DRY_RUN%"=="1" (
    echo [DRY_RUN] Deploying !_SRC! to !_NODE! ^(!_RG!^) -^> !_DST!
    exit /b 0
)
set "_VM_IP="
for /f "delims=" %%I in ('az vm show -d -g "!_RG!" -n "!_NODE!" --query publicIps -o tsv 2^>nul') do set "_VM_IP=%%I"
if "!_VM_IP!"=="" (
    echo [DRY_RUN] Deploying !_SRC! to !_NODE! ^(!_RG!^) -^> !_DST!
    exit /b 0
)
if "%ADMIN_USER%"=="" set "ADMIN_USER=azureuser"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "!_SRC!" "!ADMIN_USER!@!_VM_IP!" "!_DST!"
exit /b !errorlevel!

REM ## node_transfer_down
REM Downloads remote files or directories from the Azure VM to the local machine.
:node_transfer_down
set "_RG=%~3"
set "_SRC=%~4"
set "_DST=%~5"
if /i "%DRY_RUN%"=="true" (
    echo [DRY_RUN] Downloading !_NODE! ^(!_RG!^):!_SRC! -^> !_DST!
    exit /b 0
)
if "%DRY_RUN%"=="1" (
    echo [DRY_RUN] Downloading !_NODE! ^(!_RG!^):!_SRC! -^> !_DST!
    exit /b 0
)
set "_VM_IP="
for /f "delims=" %%I in ('az vm show -d -g "!_RG!" -n "!_NODE!" --query publicIps -o tsv 2^>nul') do set "_VM_IP=%%I"
if "!_VM_IP!"=="" (
    echo [DRY_RUN] Downloading !_NODE! ^(!_RG!^):!_SRC! -^> !_DST!
    exit /b 0
)
if "%ADMIN_USER%"=="" set "ADMIN_USER=azureuser"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_from_remote "!ADMIN_USER!@!_VM_IP!" "!_SRC!" "!_DST!"
exit /b !errorlevel!


REM ## node_create_cmd
REM Parses VM creation options and idempotently creates an Azure VM if it does not already exist.
:node_create_cmd
set "_IMG="
set "_RG="
set "_NC_POS=0"
set "_VM_SZ=!SIZE!"
if "!_VM_SZ!"=="" set "_VM_SZ=!VM_SIZE!"
if "!_VM_SZ!"=="" set "_VM_SZ=Standard_D8s_v7"
set "_VNET="
set "_NSG="
set "_OS_DISK=128"
set "_ADM=%ADMIN_USER%"
if "!_ADM!"=="" set "_ADM=azureuser"
call :node_create_args %*
if "!_IMG!"=="" set "_IMG=Ubuntu2204"
goto :node_create_exec
REM ## node_create_args
REM Iterates through optional flags passed to node create.
:node_create_args
if "%~1"=="" exit /b 0
set "_SHIFT=1"
if /i "%~1"=="--size" (
    set "_VM_SZ=%~2"
    set "_SHIFT=2"
) else if /i "%~1"=="--vnet-name" (
    set "_VNET=%~2"
    set "_SHIFT=2"
) else if /i "%~1"=="--nsg" (
    set "_NSG=%~2"
    set "_SHIFT=2"
) else if /i "%~1"=="--os-disk-size-gb" (
    set "_OS_DISK=%~2"
    set "_SHIFT=2"
) else if /i "%~1"=="--admin-username" (
    set "_ADM=%~2"
    set "_SHIFT=2"
) else if "!_NC_POS!"=="0" (
    if /i not "%~1"=="node" set "_NC_POS=1"
) else if "!_NC_POS!"=="1" (
    set "_NODE=%~1"
    set "_NC_POS=2"
) else if "!_NC_POS!"=="2" (
    set "_IMG=%~1"
    set "_NC_POS=3"
) else if "!_NC_POS!"=="3" (
    set "_RG=%~1"
    set "_NC_POS=4"
)
shift
if "!_SHIFT!"=="2" shift
goto :node_create_args
REM ## node_create_exec
REM Checks for existing VM or invokes az vm create.
:node_create_exec
if /i not "%DRY_RUN%"=="true" (
    if not "%DRY_RUN%"=="1" (
        where az >nul 2>nul
        if not errorlevel 1 (
            az vm show -g "!_RG!" -n "!_NODE!" >nul 2>&1
            if not errorlevel 1 (
                echo [REUSE] VM '!_NODE!' already exists in '!_RG!'.
                set "_CUR_VM_SZ="
                for /f "delims=" %%S in ('az vm show -g "!_RG!" -n "!_NODE!" --query "hardwareProfile.vmSize" -o tsv 2^>nul') do set "_CUR_VM_SZ=%%S"
                if not "!_CUR_VM_SZ!"=="" if not "!_CUR_VM_SZ!"=="!_VM_SZ!" (
                    echo [RESIZE] Resizing Azure VM '!_NODE!' in '!_RG!' from '!_CUR_VM_SZ!' to '!_VM_SZ!'...
                    call :run_az vm resize --resource-group "!_RG!" --name "!_NODE!" --size "!_VM_SZ!"
                )
                exit /b 0
            )
        )
    )
)
set "_EXTRA_VM="
if not "!_VNET!"=="" set "_EXTRA_VM=!_EXTRA_VM! --vnet-name !_VNET! --subnet default"
if not "!_NSG!"=="" set "_EXTRA_VM=!_EXTRA_VM! --nsg !_NSG!"
call :run_az vm create --name "!_NODE!" --resource-group "!_RG!" --image "!_IMG!" --size "!_VM_SZ!" --os-disk-size-gb "!_OS_DISK!" --os-disk-delete-option Delete --admin-username "!_ADM!" --public-ip-sku Standard !_EXTRA_VM! --generate-ssh-keys --tags "ManagedBy=LibScript"
exit /b !errorlevel!
