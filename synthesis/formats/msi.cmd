@echo off
:: # msi.cmd
::
:: ## Overview
:: Implements packaging logic for the 'msi' format on Windows, including companion WinGet Configuration DSC manifests when `--variant=distro` is selected.
::
:: ## Usage
:: Called by the packaging system to produce WiX (.wxs) installer scripts and compile MSIs.

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "pkg_type=msi"
call "!SCRIPT_DIR!\_common_installer_args.cmd" %*

set "DEPS_COUNT=0"
set "DEPS_LIST="
if defined pos_args (
    call :collect_pos_deps !pos_args!
) else if exist "libscript.json" (
    call :resolve_json_deps "libscript.json"
)

set "wxs_file=%OUT_FILE%.wxs"
for %%W in ("%wxs_file%") do set "_WXS_DIR=%%~dpW"
if "!_WXS_DIR:~-1!"=="\" set "_WXS_DIR=!_WXS_DIR:~0,-1!"
if not "!_WXS_DIR!"=="" if not exist "!_WXS_DIR!" mkdir "!_WXS_DIR!" 2>nul

> "%wxs_file%" (
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi"^>
    echo   ^<Product Id="%PRODUCT_CODE%" Name="%APP_NAME%" Language="1033" Version="%APP_VERSION%" Manufacturer="%APP_PUBLISHER%" UpgradeCode="%UPGRADE_CODE%"^>
    echo     ^<Package InstallerVersion="200" Compressed="yes" InstallScope="%install_scope%" Description="%WELCOME_TEXT%" /^>
    echo     ^<Media Id="1" Cabinet="media1.cab" EmbedCab="yes" /^>
    if not "%ICON_PATH%"=="" (
        echo     ^<Icon Id="AppIcon.ico" SourceFile="%ICON_PATH%"/^>
        echo     ^<Property Id="ARPPRODUCTICON" Value="AppIcon.ico" /^>
    )
    if not "%APP_URL%"=="" echo     ^<Property Id="ARPURLINFOABOUT" Value="%APP_URL%" /^>
    echo     ^<Directory Id="TARGETDIR" Name="SourceDir"^>
    echo       ^<Directory Id="ProgramFilesFolder"^>
    echo         ^<Directory Id="INSTALLFOLDER" Name="%APP_NAME%" /^>
    echo       ^</Directory^>
    echo     ^</Directory^>
    if "!DEPS_COUNT!"=="0" (
        echo     ^<Feature Id="ProductFeature" Title="%APP_NAME%" Level="1"^>
        echo       ^<ComponentGroupRef Id="ProductComponents" /^>
        echo     ^</Feature^>
    ) else (
        for /L %%I in (1,1,!DEPS_COUNT!) do (
            set "_P=!DEP_PKG_%%I!"
            echo     ^<Feature Id="Feature_!_P!" Title="Install !_P!" Level="1"^>
            echo       ^<ComponentGroupRef Id="ProductComponents" /^>
            echo     ^</Feature^>
        )
        for /L %%I in (1,1,!DEPS_COUNT!) do (
            set "_P=!DEP_PKG_%%I!"
            set "_V=!DEP_VER_%%I!"
            if "%OFFLINE%"=="1" (
                echo     ^<CustomAction Id="Install!_P!" Directory="INSTALLFOLDER" ExeCommand="cmd.exe /c &quot;[INSTALLFOLDER]libscript.cmd&quot; install-service !_P! !_V!" Execute="deferred" Return="check" Impersonate="no" /^>
                echo     ^<CustomAction Id="Uninstall!_P!" Directory="INSTALLFOLDER" ExeCommand="cmd.exe /c &quot;[INSTALLFOLDER]libscript.cmd&quot; uninstall !_P!" Execute="deferred" Return="check" Impersonate="no" /^>
            ) else (
                echo     ^<CustomAction Id="Install!_P!" Directory="INSTALLFOLDER" ExeCommand="cmd.exe /c libscript.cmd install-service !_P! !_V!" Execute="deferred" Return="check" Impersonate="no" /^>
                echo     ^<CustomAction Id="Uninstall!_P!" Directory="INSTALLFOLDER" ExeCommand="cmd.exe /c libscript.cmd uninstall !_P!" Execute="deferred" Return="check" Impersonate="no" /^>
            )
        )
        echo     ^<InstallExecuteSequence^>
        for /L %%I in (1,1,!DEPS_COUNT!) do (
            set "_P=!DEP_PKG_%%I!"
            echo       ^<Custom Action="Install!_P!" Before="InstallFinalize"^>NOT Installed^</Custom^>
            echo       ^<Custom Action="Uninstall!_P!" Before="RemoveFiles"^>REMOVE="ALL"^</Custom^>
        )
        echo     ^</InstallExecuteSequence^>
    )
    echo   ^</Product^>
    echo   ^<Fragment^>
    echo     ^<ComponentGroup Id="ProductComponents" Directory="INSTALLFOLDER"^>
    echo     ^</ComponentGroup^>
    echo   ^</Fragment^>
    echo ^</Wix^>
)

echo Generated %wxs_file%
set "_MSI_EMIT_DSC=0"
set "_MSI_VAR="
if defined LIBSCRIPT_VARIANT set "_MSI_VAR=!LIBSCRIPT_VARIANT!"
if defined LIBSCRIPT_CLI_VARIANT set "_MSI_VAR=!LIBSCRIPT_CLI_VARIANT!"
if defined _MSI_VAR (
    if /I "!_MSI_VAR:~0,6!"=="distro" set "_MSI_EMIT_DSC=1"
)
if defined LIBSCRIPT_DISTRO_COMPONENTS set "_MSI_EMIT_DSC=1"
if "!_MSI_EMIT_DSC!"=="1" (
    if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" --app-name "!APP_NAME!" --app-version "!APP_VERSION!" --out-prefix "!OUT_FILE!" !DEPS_LIST!
    )
)

if exist "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" >nul 2>&1
)
where candle >nul 2>&1
if errorlevel 1 where candle.exe >nul 2>&1
if errorlevel 1 where wix.exe >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install msi-rs v0.0.1 >nul 2>&1
        if exist "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" (
            call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" >nul 2>&1
        )
    )
)
where candle >nul 2>&1
if errorlevel 1 where candle.exe >nul 2>&1
if not errorlevel 1 (
    candle -nologo -arch x64 -ext WixUIExtension -out "%OUT_FILE%.wixobj" "%wxs_file%"
    if exist "%OUT_FILE%.wixobj" light -nologo -sval -ext WixUIExtension -out "%OUT_FILE%.msi" "%OUT_FILE%.wixobj"
    exit /b !errorlevel!
)
where wix.exe >nul 2>&1
if not errorlevel 1 (
    wix.exe build -ext WixToolset.UI.wixext -o "%OUT_FILE%.msi" "%wxs_file%"
    exit /b !errorlevel!
)
exit /b 0

:: ## collect_pos_deps
:: Normalizes positional component and optional version tokens into DEPS_COUNT and DEPS_LIST.
:collect_pos_deps
if "%~1"=="" exit /b 0
set /a DEPS_COUNT+=1
set "DEP_PKG_!DEPS_COUNT!=%~1"
if "%~2"=="" (
    set "DEP_VER_!DEPS_COUNT!=latest"
    if defined DEPS_LIST ( set "DEPS_LIST=!DEPS_LIST! %~1 latest" ) else ( set "DEPS_LIST=%~1 latest" )
    shift
    goto :collect_pos_deps
)
set "DEP_VER_!DEPS_COUNT!=%~2"
if defined DEPS_LIST ( set "DEPS_LIST=!DEPS_LIST! %~1 %~2" ) else ( set "DEPS_LIST=%~1 %~2" )
shift
shift
goto :collect_pos_deps

:: ## resolve_json_deps
:: Resolves component/version pairs from libscript.json via resolve_stack.cmd.
:resolve_json_deps
set "_RJD_CFG=%~1"
set "_RJD_TMP=%TEMP%\ls_msi_plan_!RANDOM!_!RANDOM!.json"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "!_RJD_CFG!" "!_RJD_TMP!" >nul 2>&1
if not exist "!_RJD_TMP!" exit /b 0
where jq >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
)
where jq >nul 2>&1
if not errorlevel 1 (
    for /f "usebackq tokens=1,2 delims=:" %%A in (`jq -r ".selected[]? | \"\(.name):\(.version // \"latest\")\"" "!_RJD_TMP!" 2^>nul`) do (
        set /a DEPS_COUNT+=1
        set "DEP_PKG_!DEPS_COUNT!=%%A"
        set "DEP_VER_!DEPS_COUNT!=%%B"
        if defined DEPS_LIST ( set "DEPS_LIST=!DEPS_LIST! %%A %%B" ) else ( set "DEPS_LIST=%%A %%B" )
    )
)
del /f /q "!_RJD_TMP!" >nul 2>&1
exit /b 0
