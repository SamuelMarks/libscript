@echo off
REM # template_component_msi.cmd
REM ## Overview
REM Generates a pure WiX XML (.wxs) manifest for a standalone LibScript component MSI. Utilizes deterministic GUIDs and reference-counted services from synthesis\msi\guid_registry.json. Supports 100% pure Windows Installer with zero external .exe dependencies.
REM ## Usage
REM call synthesis\msi\template_component_msi.cmd --component <name> --version <version> --out <file.wxs> [--source-dir <dir>] [--help]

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
if "!LIBSCRIPT_TARGET_ARCH!"=="" set "LIBSCRIPT_TARGET_ARCH="
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="

set "COMPONENT="
set "VERSION=1.0.0"
set "VARIANT=offline"
set "OUT_FILE="
if defined LIBSCRIPT_TARGET_ARCH (
    set "TARGET_ARCH=%LIBSCRIPT_TARGET_ARCH%"
) else (
    if not defined TARGET_ARCH set "TARGET_ARCH=x64"
)
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :parse_done

REM ## parse_args
REM Iterates over command line arguments and populates options.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--component" (
    set "COMPONENT=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--version" (
    set "VERSION=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--variant" (
    set "VARIANT=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--online" (
    set "VARIANT=online"
) else if /i "!_A!"=="--offline" (
    set "VARIANT=offline"
) else if /i "!_A!"=="--out" (
    set "OUT_FILE=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--source-dir" (
    set "_SHIFT=2"
) else if /i "!_A!"=="--help" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_SHOW_HELP=1"
    exit /b 0
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays usage documentation and supported parameters.
:show_help
echo Standalone Component WiX Generator
echo.
echo Usage:
echo   call synthesis\msi\template_component_msi.cmd [OPTIONS]
echo.
echo Options:
echo   --component ^<name^>   Component name (mysql, redis, mongodb, python, nodejs, meilisearch)
echo   --version ^<ver^>      Version string (e.g. 8.0.39, default: 1.0.0)
echo   --variant ^<var^>      Installer variant: online or offline (default: offline)
echo   --online             Shorthand for --variant online
echo   --offline            Shorthand for --variant offline
echo   --out ^<file.wxs^>     Output WiX file path
echo   --source-dir ^<dir^>   Payload directory containing files to bundle
echo   --help, -h           Show this help text
exit /b 0

REM ## parse_done
REM Validates parameters, queries guid_registry.json, and generates WiX XML manifest.
:parse_done
if "%COMPONENT%"=="" (
    echo [ERROR] --component is required. >&2
    exit /b 1
)
if "%OUT_FILE%"=="" (
    echo [ERROR] --out is required. >&2
    exit /b 1
)

set "REGISTRY_JSON=!LIBSCRIPT_ROOT_DIR!\synthesis\msi\guid_registry.json"
if not exist "%REGISTRY_JSON%" (
    echo [ERROR] Registry file not found: %REGISTRY_JSON% >&2
    exit /b 1
)

call :resolve_jq_bin
if "!JQ_BIN!"=="" (
    echo [ERROR] jq is required for template_component_msi.cmd ^(run: libscript.cmd depends jq^) >&2
    exit /b 1
)

set "UPGRADE_CODE="
set "COMPONENT_GUID="
set "TITLE=%COMPONENT%"
set "SERVICE_NAME="
set "DEFAULT_PORT="
set "SHARED_ATTR="

for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r --arg c "%COMPONENT%" ".components[$c].upgrade_code // empty" "%REGISTRY_JSON%"" 2^>nul`) do set "UPGRADE_CODE=%%A"
for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r --arg c "%COMPONENT%" ".components[$c].component_guid // empty" "%REGISTRY_JSON%"" 2^>nul`) do set "COMPONENT_GUID=%%A"
for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r --arg c "%COMPONENT%" --arg amp "&" --arg e_amp "&amp;" "(.components[$c].title // $c) | gsub($e_amp; $amp) | gsub($amp; $e_amp)" "%REGISTRY_JSON%"" 2^>nul`) do set "TITLE=%%A"
for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r --arg c "%COMPONENT%" ".components[$c].service_name // empty" "%REGISTRY_JSON%"" 2^>nul`) do set "SERVICE_NAME=%%A"
for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r --arg c "%COMPONENT%" --arg empty "" "(.components[$c].default_port // $empty) | tostring" "%REGISTRY_JSON%"" 2^>nul`) do set "DEFAULT_PORT=%%A"
for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r --arg c "%COMPONENT%" --arg y "yes" --arg n "no" "if ((.components[$c].shared_dll_ref_count // true) == false | not) then $y else $n end" "%REGISTRY_JSON%"" 2^>nul`) do (
    if "%%A"=="yes" set "SHARED_ATTR=SharedDllRefCount="yes""
)

if "%UPGRADE_CODE%"=="" (
    echo [ERROR] Component %COMPONENT% not found in registry %REGISTRY_JSON% >&2
    exit /b 1
)

REM Generate deterministic ProductCode
set "PRODUCT_CODE="
for /f "usebackq delims=" %%A in (`call "!LIBSCRIPT_ROOT_DIR!\engine\common\uuid_gen.cmd" 6ba7b810-9dad-11d1-80b4-00c04fd430c8 "libscript.%COMPONENT%.%VARIANT%.%VERSION%"`) do set "PRODUCT_CODE=%%A"

set "DISPLAY_TITLE=LibScript %TITLE%"
set "PKG_DESC=LibScript %TITLE% Standalone Installer"
if /i "%VARIANT%"=="online" (
    set "DISPLAY_TITLE=LibScript %TITLE% (Online)"
    set "PKG_DESC=LibScript %TITLE% Online Standalone Installer"
)
if /i "%VARIANT%"=="offline" (
    set "DISPLAY_TITLE=LibScript %TITLE% (Offline)"
    set "PKG_DESC=LibScript %TITLE% Offline Air-Gapped Standalone Installer"
)

set "DOWNLOAD_URL="
set "BUNDLE_JSON=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\offline_bundle.json"
if exist "%BUNDLE_JSON%" (
    if /i "%COMPONENT%"=="python" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".runtimes.python.url // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "DOWNLOAD_URL=%%A"
    if /i "%COMPONENT%"=="nodejs" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".runtimes.nodejs.url // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "DOWNLOAD_URL=%%A"
    if /i "%COMPONENT%"=="mysql" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".databases.mysql.url // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "DOWNLOAD_URL=%%A"
    if /i "%COMPONENT%"=="redis" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".databases.redis.url // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "DOWNLOAD_URL=%%A"
    if /i "%COMPONENT%"=="mongodb" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".databases.mongodb.url // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "DOWNLOAD_URL=%%A"
    if /i "%COMPONENT%"=="meilisearch" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".databases.meilisearch.url // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "DOWNLOAD_URL=%%A"
    if /i "%COMPONENT%"=="caddy" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".webservers.caddy.url // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "DOWNLOAD_URL=%%A"
)

set "DIR_NAME=%COMPONENT%"
if /i "%COMPONENT%"=="mysql" set "DIR_NAME=MySQL"
if /i "%COMPONENT%"=="redis" set "DIR_NAME=Redis"
if /i "%COMPONENT%"=="mongodb" set "DIR_NAME=MongoDB"
if /i "%COMPONENT%"=="python" set "DIR_NAME=Python311"
if /i "%COMPONENT%"=="nodejs" set "DIR_NAME=Node20"
if /i "%COMPONENT%"=="meilisearch" set "DIR_NAME=Meilisearch"
if /i "%COMPONENT%"=="caddy" set "DIR_NAME=Caddy"
if /i "%COMPONENT%"=="gunicorn" set "DIR_NAME=Gunicorn"
if /i "%COMPONENT%"=="exim" set "DIR_NAME=Exim"
if /i "%COMPONENT%"=="nodeenv" set "DIR_NAME=Nodeenv"

set "WIX_VERSION=%VERSION%"
for /f "tokens=1,2,3,4 delims=." %%a in ("%VERSION%") do (
    if not "%%d"=="" (
        set "WIX_VERSION=%%a.%%b.%%c.%%d"
    ) else if not "%%c"=="" (
        set "WIX_VERSION=%%a.%%b.%%c.0"
    ) else if not "%%b"=="" (
        set "WIX_VERSION=%%a.%%b.0.0"
    ) else (
        set "WIX_VERSION=%%a.0.0.0"
    )
)

if defined PRODUCT_CODE if not "!PRODUCT_CODE:~0,1!"=="{" if not "!PRODUCT_CODE!"=="*" set "PRODUCT_CODE={!PRODUCT_CODE!}"
if defined UPGRADE_CODE if not "!UPGRADE_CODE:~0,1!"=="{" set "UPGRADE_CODE={!UPGRADE_CODE!}"

(
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi"^>
    echo   ^<Product Id="%PRODUCT_CODE%"
    echo            Name="%DISPLAY_TITLE%"
    echo            Language="1033"
    echo            Version="%WIX_VERSION%"
    echo            Manufacturer="LibScript"
    echo            UpgradeCode="%UPGRADE_CODE%"^>
    echo.
    echo     ^<Package Id="*" Platform="%TARGET_ARCH%"
    echo              InstallerVersion="500"
    echo              SummaryCodepage="1252"
    echo              Compressed="yes"
    echo              InstallScope="perMachine"
    echo              Description="%PKG_DESC%" /^>
    echo.
    echo     ^<MajorUpgrade DowngradeErrorMessage="A newer version of [ProductName] is already installed." Schedule="afterInstallInitialize" /^>
    echo     ^<Media Id="1" Cabinet="payload.cab" EmbedCab="yes" /^>
    echo.
    if not "%DEFAULT_PORT%"=="" echo     ^<Property Id="PORT" Value="%DEFAULT_PORT%" /^>
    if not "%SERVICE_NAME%"=="" echo     ^<Property Id="SERVICE_NAME" Value="%SERVICE_NAME%" /^>
    echo.
    echo     ^<Property Id="USER_PROXY_CHOICE" Value="nginx" /^>
    echo     ^<Property Id="USER_VHOST_DOMAIN" Value="localhost" /^>
    echo.
    echo     ^<UI Id="WixUI_ProxyDialog"^>
    echo       ^<Dialog Id="ProxySelectionDlg" Width="370" Height="270" Title="Select Reverse Proxy"^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="^!(loc.WixUINext)"^>
    echo           ^<Publish Event="NewDialog" Value="VerifyReadyDlg"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="^!(loc.WixUIBack)"^>
    echo           ^<Publish Event="NewDialog" Value="WelcomeDlg"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="^!(loc.WixUICancel)"^>
    echo           ^<Publish Event="SpawnDialog" Value="CancelDlg"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="200" Height="15" Transparent="yes" NoPrefix="yes" Text="{\WixUI_Font_Title}Reverse Proxy Configuration" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="23" Width="280" Height="15" Transparent="yes" NoPrefix="yes" Text="Select the reverse proxy engine for multiplexing." /^>
    echo         ^<Control Id="ProxyRadioGroup" Type="RadioButtonGroup" X="20" Y="60" Width="330" Height="80" Property="USER_PROXY_CHOICE" /^>
    echo         ^<Control Id="DomainLabel" Type="Text" X="20" Y="160" Width="100" Height="15" Text="Virtual Host Domain:" /^>
    echo         ^<Control Id="DomainEdit" Type="Edit" X="130" Y="157" Width="200" Height="18" Property="USER_VHOST_DOMAIN" /^>
    echo       ^</Dialog^>
    echo       ^<RadioButtonGroup Property="USER_PROXY_CHOICE"^>
    echo         ^<RadioButton Value="nginx" X="0" Y="0" Width="300" Height="17" Text="Nginx (Default)" /^>
    echo         ^<RadioButton Value="apache2" X="0" Y="20" Width="300" Height="17" Text="Apache httpd" /^>
    echo         ^<RadioButton Value="none" X="0" Y="40" Width="300" Height="17" Text="Existing / External (Skip Provisioning)" /^>
    echo       ^</RadioButtonGroup^>
    echo     ^</UI^>
    echo.
    echo     ^<Directory Id="TARGETDIR" Name="SourceDir"^>
    echo       ^<Directory Id="ProgramFiles64Folder"^>
    echo         ^<Directory Id="LibScriptRootFolder" Name="LibScript"^>
    echo           ^<Directory Id="INSTALLFOLDER" Name="%DIR_NAME%" /^>
    echo         ^</Directory^>
    echo       ^</Directory^>
    echo       ^<Directory Id="CommonAppDataFolder"^>
    echo         ^<Directory Id="LibScriptDataRoot" Name="LibScript"^>
    echo           ^<Directory Id="COMPONENT_DATA_DIR" Name="%DIR_NAME%"^>
    echo             ^<Directory Id="DATA_DIR" Name="data" /^>
    echo           ^</Directory^>
    echo         ^</Directory^>
    echo       ^</Directory^>
    echo     ^</Directory^>
    echo.
    echo     ^<Feature Id="MainFeature" Title="%TITLE%" Level="1"^>
    echo       ^<ComponentRef Id="ComponentIdentityRecord" /^>
    if not "%SERVICE_NAME%"=="" echo       ^<ComponentRef Id="ServiceRegistrationComponent" /^>
    echo       ^<ComponentGroupRef Id="PayloadComponents" /^>
    echo     ^</Feature^>
    echo.
    echo     ^<DirectoryRef Id="INSTALLFOLDER"^>
    if defined SHARED_ATTR (
        echo       ^<Component Id="ComponentIdentityRecord" Guid="%COMPONENT_GUID%" %SHARED_ATTR%^>
    ) else (
        echo       ^<Component Id="ComponentIdentityRecord" Guid="%COMPONENT_GUID%"^>
    )
    echo         ^<RegistryKey Root="HKLM" Key="Software\LibScript\%COMPONENT%"^>
    echo           ^<RegistryValue Name="Installed" Type="integer" Value="1" KeyPath="yes" /^>
    echo           ^<RegistryValue Name="Variant" Type="string" Value="%VARIANT%" /^>
    echo           ^<RegistryValue Name="Version" Type="string" Value="%VERSION%" /^>
    echo           ^<RegistryValue Name="InstallDir" Type="string" Value="[INSTALLFOLDER]" /^>
    echo           ^<RegistryValue Name="Port" Type="string" Value="[PORT]" /^>
    echo         ^</RegistryKey^>
    echo       ^</Component^>
    echo     ^</DirectoryRef^>
) > "%OUT_FILE%"

if /i "%VARIANT%"=="online" if not "%DOWNLOAD_URL%"=="" (
    (
        echo     ^<CustomAction Id="CA_Download_%COMPONENT%"
        echo                   Directory="INSTALLFOLDER"
        REM libscript-allow-raw-fetch
        echo                   ExeCommand="cmd.exe /c &quot;if not exist &quot;[INSTALLFOLDER]bin\*.exe&quot; (curl.exe -fsSL &quot;%DOWNLOAD_URL%&quot; -o &quot;%%TEMP%%\%COMPONENT%_dl.zip&quot; &amp;&amp; tar.exe -xf &quot;%%TEMP%%\%COMPONENT%_dl.zip&quot; -C &quot;[INSTALLFOLDER]&quot; &amp;&amp; del /f /q &quot;%%TEMP%%\%COMPONENT%_dl.zip&quot;)&quot;"
        echo                   Execute="deferred"
        echo                   Return="ignore"
        echo                   Impersonate="no" /^>
        echo     ^<InstallExecuteSequence^>
        echo       ^<Custom Action="CA_Download_%COMPONENT%" Before="InstallServices"^>NOT Installed^</Custom^>
        echo     ^</InstallExecuteSequence^>
    ) >> "%OUT_FILE%"
)

if not "%SERVICE_NAME%"=="" (
    for /f "usebackq delims=" %%A in (`call "!LIBSCRIPT_ROOT_DIR!\engine\common\uuid_gen.cmd" 6ba7b810-9dad-11d1-80b4-00c04fd430c8 "service.%COMPONENT%"`) do set "SERVICE_GUID=%%A"
    (
        echo     ^<DirectoryRef Id="INSTALLFOLDER"^>
        if defined SHARED_ATTR (
            echo       ^<Component Id="ServiceRegistrationComponent" Guid="!SERVICE_GUID!" %SHARED_ATTR%^>
        ) else (
            echo       ^<Component Id="ServiceRegistrationComponent" Guid="!SERVICE_GUID!"^>
        )
        echo         ^<RegistryValue Root="HKLM" Key="Software\LibScript\%COMPONENT%\Service" Name="ServiceName" Type="string" Value="[SERVICE_NAME]" KeyPath="yes" /^>
        echo         ^<ServiceInstall Id="Install_%COMPONENT%_Service"
        echo                         Name="%SERVICE_NAME%"
        echo                         DisplayName="LibScript %TITLE%"
        echo                         Type="ownProcess"
        echo                         Start="demand"
        echo                         ErrorControl="ignore"
        echo                         Description="Managed service daemon for LibScript %TITLE%." /^>
        echo         ^<ServiceControl Id="Control_%COMPONENT%_Service"
        echo                         Name="%SERVICE_NAME%"
        echo                         Stop="both"
        echo                         Remove="uninstall"
        echo                         Wait="no" /^>
        echo       ^</Component^>
        echo     ^</DirectoryRef^>
        echo     ^<InstallExecuteSequence^>
        echo       ^<StopServices Sequence="1900"^>REGISTER_WINDOWS_SERVICE="1"^</StopServices^>
        echo       ^<DeleteServices Sequence="2000"^>REGISTER_WINDOWS_SERVICE="1"^</DeleteServices^>
        echo       ^<InstallServices Sequence="5800"^>REGISTER_WINDOWS_SERVICE="1"^</InstallServices^>
        echo       ^<StartServices Sequence="5900"^>REGISTER_WINDOWS_SERVICE="1"^</StartServices^>
        echo     ^</InstallExecuteSequence^>
    ) >> "%OUT_FILE%"
)

(
    echo   ^</Product^>
    
    echo   ^<Fragment^>
    echo     ^<CustomAction Id="CA_ProvisionVhost"
    echo                   Directory="INSTALLFOLDER"
    echo                   ExeCommand="cmd.exe /c &quot;[INSTALLFOLDER]bin\provision_vhost_abstract.cmd&quot; --app-id &quot;%COMPONENT%&quot; --server-name &quot;[USER_VHOST_DOMAIN]&quot; --proxy-engine &quot;[USER_PROXY_CHOICE]&quot; --conf-file &quot;[CommonAppDataFolder]LibScript\ReverseProxy\conf.d\%COMPONENT%.conf&quot;"
    echo                   Execute="deferred"
    echo                   Return="check"
    echo                   Impersonate="no" /^>
    echo     ^<CustomAction Id="CA_RollbackVhost"
    echo                   Directory="INSTALLFOLDER"
    echo                   ExeCommand="cmd.exe /c &quot;if exist &quot;[CommonAppDataFolder]LibScript\ReverseProxy\conf.d\%COMPONENT%.conf&quot; del /f /q &quot;[CommonAppDataFolder]LibScript\ReverseProxy\conf.d\%COMPONENT%.conf&quot;&quot;"
    echo                   Execute="rollback"
    echo                   Return="ignore"
    echo                   Impersonate="no" /^>
    echo     ^<CustomAction Id="CA_UninstallVhost"
    echo                   Directory="INSTALLFOLDER"
    echo                   ExeCommand="cmd.exe /c &quot;if exist &quot;[CommonAppDataFolder]LibScript\ReverseProxy\conf.d\%COMPONENT%.conf&quot; del /f /q &quot;[CommonAppDataFolder]LibScript\ReverseProxy\conf.d\%COMPONENT%.conf&quot;&quot;"
    echo                   Execute="deferred"
    echo                   Return="ignore"
    echo                   Impersonate="no" /^>
    echo     ^<InstallExecuteSequence^>
    echo       ^<Custom Action="CA_RollbackVhost" Before="CA_ProvisionVhost"^>NOT Installed AND USER_PROXY_CHOICE ^&lt;^&gt; "none"^</Custom^>
    echo       ^<Custom Action="CA_ProvisionVhost" Before="InstallFinalize"^>NOT Installed AND USER_PROXY_CHOICE ^&lt;^&gt; "none"^</Custom^>
    echo       ^<Custom Action="CA_UninstallVhost" Before="RemoveFiles"^>REMOVE="ALL"^</Custom^>
    echo     ^</InstallExecuteSequence^>
    echo   ^</Fragment^>

    echo ^</Wix^>
) >> "%OUT_FILE%"

echo [INFO] Generated standalone WiX manifest: %OUT_FILE%
exit /b 0

REM ## resolve_jq_bin
REM Locates or bootstraps jq.exe via LibScript component isolation.
:resolve_jq_bin
set "JQ_BIN="
for %%J in (jq.exe jq) do if "!JQ_BIN!"=="" for /f "delims=" %%P in ('where %%J 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if not "!JQ_BIN!"=="" exit /b 0
set "_LS_H=%LIBSCRIPT_HOME%"
if "!_LS_H!"=="" set "_LS_H=%USERPROFILE%\.libscript"
if exist "!_LS_H!\jq\default\bin\jq.exe" (
    set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
    exit /b 0
)
if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" depends jq >nul 2>&1
    if exist "!_LS_H!\jq\default\bin\jq.exe" set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
)
exit /b 0
