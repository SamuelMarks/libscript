@echo off
:: # build_msi.cmd
:: ## Overview
:: Generic library engine for generating WiX Windows Installer (.msi) packages on Windows. Synthesizes WiX manifests from packaging.json and vars.schema.json, supporting Simple and Advanced setup modes, DBaaS offloading, custom directories, runtime auto-detection, and repository fork selection.
:: ## Usage
:: call synthesis\msi\build_msi.cmd [TARGET_DIR] [OPTIONS]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        echo [STOP] processing "!THIS_FILE!" >&2
        exit /b 0
    )
)
set "STACK=%STACK%:!THIS_FILE!:"
set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"
set "BUILD_MSI_SCRIPT_DIR=%SCRIPT_DIR%"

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
set "BUILD_MSI_ROOT_DIR=!LIBSCRIPT_ROOT_DIR!"

set "TARGET_DIR="
set "OUT_FILE="
set "OUT_DIR="
set "APP_NAME=Open edX Platform"
set "APP_VERSION=22.1.0.0"
set "APP_PUBLISHER=LibScript Open Source Project"
set "PRODUCT_CODE=*"
set "UPGRADE_CODE=B8C8E64E-9B5A-4B7C-A5D8-0F18B9918239"
set "install_scope=perMachine"
set "APP_URL=https://openedx.org"
set "INSTALL_DIR=[ProgramFilesFolder]OpenEdX"
set "DATA_DIR=C:\ProgramData\OpenEdX\data"
set "LOGS_DIR=C:\ProgramData\OpenEdX\logs"
set "REPO_URL=https://github.com/openedx/openedx-platform.git"
set "REPO_BRANCH=release/verawood.1"
set "REPO_AUTH_TOKEN="
set "ICON_PATH="
set "BANNER_TOP_PATH="
set "BANNER_SIDE_PATH="
set "LICENSE_PATH="
set "SETUP_MODE=Simple"
set "VARIANT=online"
if "%LIBSCRIPT_OFFLINE%"=="1" set "VARIANT=offline"
set "CACHE_DIR=%LIBSCRIPT_CACHE_DIR%"
if "%CACHE_DIR%"=="" set "CACHE_DIR=!LIBSCRIPT_ROOT_DIR!\cache"
if not defined LIBSCRIPT_USE_WIX set "LIBSCRIPT_USE_WIX=0"
set "USE_WIX=%LIBSCRIPT_USE_WIX%"
if not defined LIBSCRIPT_TARGET_ARCH set "LIBSCRIPT_TARGET_ARCH=x64"
set "TARGET_ARCH=%LIBSCRIPT_TARGET_ARCH%"
goto :parse_args

:: ## parse_args
:: Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" if "%1"=="" goto after_args
set "_A=%~1"
if /I "!_A!"=="--use-wix" (
    set "USE_WIX=1"
    shift
    goto parse_args
)
if /I "!_A!"=="--arch" (
    set "TARGET_ARCH=%~2"
    shift
    shift
    goto parse_args
)
if /I "!_A:~0,7!"=="--arch=" (
    set "TARGET_ARCH=!_A:~7!"
    shift
    goto parse_args
)
if /I "!_A!"=="--help" goto show_help
if /I "!_A!"=="-h" goto show_help
if /I "!_A!"=="/?" goto show_help
if /I "!_A!"=="-?" goto show_help
if /I "!_A!"=="--variant" (
    if /I "%~2"=="online" (
        set "VARIANT=online"
    ) else if /I "%~2"=="offline" (
        set "VARIANT=offline"
    ) else (
        set "LIBSCRIPT_CLI_VARIANT=%~2"
        set "LIBSCRIPT_VARIANT=%~2"
    )
    shift & shift
    goto parse_args
)
if /I "!_A:~0,10!"=="--variant=" (
    set "_MV=!_A:~10!"
    if /I "!_MV!"=="online" (
        set "VARIANT=online"
    ) else if /I "!_MV!"=="offline" (
        set "VARIANT=offline"
    ) else (
        set "LIBSCRIPT_CLI_VARIANT=!_MV!"
        set "LIBSCRIPT_VARIANT=!_MV!"
    )
    shift
    goto parse_args
)
if /I "!_A!"=="--prefer-distro" ( set "LIBSCRIPT_CLI_VARIANT=distro" & set "LIBSCRIPT_VARIANT=distro" & shift & goto parse_args )
if /I "!_A!"=="--choose-official" ( set "LIBSCRIPT_CLI_VARIANT=distro" & set "LIBSCRIPT_VARIANT=distro" & shift & goto parse_args )
if /I "!_A!"=="--prefer-libscript" ( set "LIBSCRIPT_CLI_VARIANT=libscript" & set "LIBSCRIPT_VARIANT=libscript" & shift & goto parse_args )
if /I "!_A!"=="--distro-components" ( set "LIBSCRIPT_DISTRO_COMPONENTS=%~2" & shift & shift & goto parse_args )
if /I "!_A:~0,20!"=="--distro-components=" ( set "LIBSCRIPT_DISTRO_COMPONENTS=!_A:~20!" & shift & goto parse_args )
if /I "!_A!"=="--libscript-components" ( set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=%~2" & shift & shift & goto parse_args )
if /I "!_A:~0,23!"=="--libscript-components=" ( set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!_A:~23!" & shift & goto parse_args )
if /I "!_A!"=="--pkg-mgr" ( set "LIBSCRIPT_PKG_MGR=%~2" & shift & shift & goto parse_args )
if /I "!_A:~0,10!"=="--pkg-mgr=" ( set "LIBSCRIPT_PKG_MGR=!_A:~10!" & shift & goto parse_args )
if /I "!_A!"=="--strict-variant" ( set "LIBSCRIPT_STRICT_VARIANT=1" & shift & goto parse_args )
if /I "!_A!"=="--no-variant-fallback" ( set "LIBSCRIPT_STRICT_VARIANT=1" & shift & goto parse_args )
if /I "!_A!"=="--version-policy" ( set "LIBSCRIPT_CLI_VERSION_POLICY=%~2" & set "LIBSCRIPT_VERSION_POLICY=%~2" & shift & shift & goto parse_args )
if /I "!_A:~0,17!"=="--version-policy=" ( set "LIBSCRIPT_CLI_VERSION_POLICY=!_A:~17!" & set "LIBSCRIPT_VERSION_POLICY=!_A:~17!" & shift & goto parse_args )
if /I "!_A!"=="--target-distro" ( set "LIBSCRIPT_TARGET_DISTRO=%~2" & shift & shift & goto parse_args )
if /I "!_A:~0,16!"=="--target-distro=" ( set "LIBSCRIPT_TARGET_DISTRO=!_A:~16!" & shift & goto parse_args )
if /I "!_A!"=="--offline" (
    set "VARIANT=offline"
    shift
    goto parse_args
)
if /I "!_A!"=="--online" (
    set "VARIANT=online"
    shift
    goto parse_args
)
if /I "!_A!"=="--cache-dir" (
    set "CACHE_DIR=%~2"
    shift & shift
    goto parse_args
)
if /I "!_A:~0,12!"=="--cache-dir=" (
    set "CACHE_DIR=!_A:~12!"
    shift
    goto parse_args
)
if /I "!_A!"=="--out" (
    set "OUT_FILE=%~2"
    shift
    shift
    goto parse_args
)
if /I "!_A:~0,6!"=="--out=" (
    set "OUT_FILE=!_A:~6!"
    shift
    goto parse_args
)
if /I "!_A!"=="--out-dir" (
    set "OUT_DIR=%~2"
    shift
    shift
    goto parse_args
)
if /I "!_A:~0,10!"=="--out-dir=" (
    set "OUT_DIR=!_A:~10!"
    shift
    goto parse_args
)
if /I "%~1"=="--version" (
    set "APP_VERSION=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--upgrade-code" (
    set "UPGRADE_CODE=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--icon" (
    set "ICON_PATH=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--banner-top" (
    set "BANNER_TOP_PATH=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--banner-side" (
    set "BANNER_SIDE_PATH=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--license" (
    set "LICENSE_PATH=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--install-dir" (
    set "INSTALL_DIR=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--data-dir" (
    set "DATA_DIR=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--log-dir" (
    set "LOGS_DIR=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--repo" (
    set "REPO_URL=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--branch" (
    set "REPO_BRANCH=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--auth-token" (
    set "REPO_AUTH_TOKEN=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--mode" (
    set "SETUP_MODE=%~2"
    shift
    shift
    goto parse_args
)
if "!_A:~0,1!"=="-" (
    echo [WARN] Unknown option: !_A! 1>&2
    shift
    goto parse_args
)
if "%TARGET_DIR%"=="" (
    set "TARGET_DIR=%~1"
    shift
    goto parse_args
)
shift
goto parse_args

:: ## show_help
:: Displays command-line usage instructions and available options.
:: ## Overview
:: Displays command-line usage and options.
:show_help
echo Usage: %~nx0 [TARGET_DIR] [OPTIONS]
echo Generates a generic WiX Windows Installer (.msi) package.
echo.
echo Options:
echo   --out ^<name^>          Output base file name
echo   --version ^<ver^>       Package version
echo   --upgrade-code ^<guid^> Upgrade code GUID
echo   --icon ^<path^>         Path to .ico icon file
echo   --banner-top ^<path^>   Path to 493x58 top banner BMP
echo   --banner-side ^<path^>  Path to 164x312 side splash BMP
echo   --license ^<path^>      Path to EULA (RTF or TXT)
echo   --install-dir ^<dir^>   Default application installation folder
echo   --data-dir ^<dir^>      Default mutable datastore folder
echo   --log-dir ^<dir^>       Default logs folder
echo   --repo ^<url^>          Source Git repository URL
echo   --branch ^<branch^>     Target Git release branch or tag
echo   --auth-token ^<token^>  Private repository authentication token
echo   --mode ^<mode^>         Default setup mode (Simple or Advanced)
echo   --use-wix             Use traditional WiX Toolset instead of msi-rs
echo   --help, -h            Show this help text
exit /b 0

:: ## after_args
:: Continues execution after command-line argument parsing completes.
:: ## Overview
:: Resolves paths and fallback assets after argument processing.
:after_args

if "%TARGET_DIR%"=="" set "TARGET_DIR=workloads\apps\openedx"
call :resolve_jq_bin
set "STACK_NAME="
if not "!JQ_BIN!"=="" if exist "%TARGET_DIR%\packaging.json" (
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".name // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "STACK_NAME=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r "(.title // empty) | gsub(\"&\"; \"and\")" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "APP_NAME=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".version // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "APP_VERSION=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r "(.publisher // empty) | gsub(\"&\"; \"and\")" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "APP_PUBLISHER=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".upgrade_code // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "UPGRADE_CODE=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".directories.app_default // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "INSTALL_DIR=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".directories.data_default // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "DATA_DIR=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".directories.logs_default // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "LOGS_DIR=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".branding.icon // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do if not defined ICON_PATH set "ICON_PATH=!LIBSCRIPT_ROOT_DIR!\%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".branding.banner_top // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do if not defined BANNER_TOP_PATH set "BANNER_TOP_PATH=!LIBSCRIPT_ROOT_DIR!\%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".branding.banner_side // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do if not defined BANNER_SIDE_PATH set "BANNER_SIDE_PATH=!LIBSCRIPT_ROOT_DIR!\%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".branding.license_rtf // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do if not defined LICENSE_PATH set "LICENSE_PATH=!LIBSCRIPT_ROOT_DIR!\%%A"
) else if not "!JQ_BIN!"=="" if exist "%TARGET_DIR%\manifest.json" (
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".name // empty" "%TARGET_DIR%\manifest.json"" 2^>nul`) do set "STACK_NAME=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r "(.title // .name // empty) | gsub(\"&\"; \"and\")" "%TARGET_DIR%\manifest.json"" 2^>nul`) do set "APP_NAME=%%A"
)
if "%STACK_NAME%"=="" set "STACK_NAME=openedx"
set "CC0_ASSETS=!LIBSCRIPT_ROOT_DIR!\..\cc0-assets\libscript\%STACK_NAME%\assets"
if not exist "%CC0_ASSETS%" if exist "!LIBSCRIPT_ROOT_DIR!\cc0-assets\libscript\%STACK_NAME%\assets" set "CC0_ASSETS=!LIBSCRIPT_ROOT_DIR!\cc0-assets\libscript\%STACK_NAME%\assets"
if defined ICON_PATH set "ICON_PATH=!ICON_PATH:/=\!"
if defined BANNER_TOP_PATH set "BANNER_TOP_PATH=!BANNER_TOP_PATH:/=\!"
if defined BANNER_SIDE_PATH set "BANNER_SIDE_PATH=!BANNER_SIDE_PATH:/=\!"
if defined LICENSE_PATH set "LICENSE_PATH=!LICENSE_PATH:/=\!"
if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%.ico" set "ICON_PATH=!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%.ico"
if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_banner_top.bmp" set "BANNER_TOP_PATH=!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_banner_top.bmp"
if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_banner_side.bmp" set "BANNER_SIDE_PATH=!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_banner_side.bmp"
if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_eula.rtf" set "LICENSE_PATH=!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_eula.rtf"
if defined ICON_PATH if not exist "!ICON_PATH!" set "ICON_PATH="
if defined BANNER_TOP_PATH if not exist "!BANNER_TOP_PATH!" set "BANNER_TOP_PATH="
if defined BANNER_SIDE_PATH if not exist "!BANNER_SIDE_PATH!" set "BANNER_SIDE_PATH="
if defined LICENSE_PATH if not exist "!LICENSE_PATH!" set "LICENSE_PATH="
if not defined ICON_PATH (
    if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%.ico" (
        set "ICON_PATH=!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%.ico"
    ) else if exist "%CC0_ASSETS%\%STACK_NAME%.ico" (
        set "ICON_PATH=%CC0_ASSETS%\%STACK_NAME%.ico"
    )
)
if not defined BANNER_TOP_PATH (
    if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_banner_top.bmp" (
        set "BANNER_TOP_PATH=!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_banner_top.bmp"
    ) else if exist "%CC0_ASSETS%\%STACK_NAME%_banner_top.bmp" (
        set "BANNER_TOP_PATH=%CC0_ASSETS%\%STACK_NAME%_banner_top.bmp"
    )
)
if not defined BANNER_SIDE_PATH (
    if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_banner_side.bmp" (
        set "BANNER_SIDE_PATH=!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_banner_side.bmp"
    ) else if exist "%CC0_ASSETS%\%STACK_NAME%_banner_side.bmp" (
        set "BANNER_SIDE_PATH=%CC0_ASSETS%\%STACK_NAME%_banner_side.bmp"
    )
)
if not defined LICENSE_PATH (
    if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_eula.rtf" (
        set "LICENSE_PATH=!LIBSCRIPT_ROOT_DIR!\synthesis\msi\assets\%STACK_NAME%_eula.rtf"
    ) else if exist "%CC0_ASSETS%\%STACK_NAME%_eula.rtf" (
        set "LICENSE_PATH=%CC0_ASSETS%\%STACK_NAME%_eula.rtf"
    )
)

:: Generate dynamically on the fly if needed
set "TMP_BRANDING_DIR=%TEMP%\%STACK_NAME%_branding_%RANDOM%"
if "!ICON_PATH!"=="" (
    if not exist "%TMP_BRANDING_DIR%" mkdir "%TMP_BRANDING_DIR%" 2>nul
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\synthesize_branding.cmd" "%TARGET_DIR%" --output-dir "%TMP_BRANDING_DIR%" >nul 2>nul
    if exist "%TMP_BRANDING_DIR%\app.ico" set "ICON_PATH=%TMP_BRANDING_DIR%\app.ico"
    if exist "%TMP_BRANDING_DIR%\%STACK_NAME%.ico" if "!ICON_PATH!"=="" set "ICON_PATH=%TMP_BRANDING_DIR%\%STACK_NAME%.ico"
    if exist "%TMP_BRANDING_DIR%\banner_top.bmp" if "!BANNER_TOP_PATH!"=="" set "BANNER_TOP_PATH=%TMP_BRANDING_DIR%\banner_top.bmp"
    if exist "%TMP_BRANDING_DIR%\%STACK_NAME%_banner_top.bmp" if "!BANNER_TOP_PATH!"=="" set "BANNER_TOP_PATH=%TMP_BRANDING_DIR%\%STACK_NAME%_banner_top.bmp"
    if exist "%TMP_BRANDING_DIR%\banner_side.bmp" if "!BANNER_SIDE_PATH!"=="" set "BANNER_SIDE_PATH=%TMP_BRANDING_DIR%\banner_side.bmp"
    if exist "%TMP_BRANDING_DIR%\%STACK_NAME%_banner_side.bmp" if "!BANNER_SIDE_PATH!"=="" set "BANNER_SIDE_PATH=%TMP_BRANDING_DIR%\%STACK_NAME%_banner_side.bmp"
    if exist "%TMP_BRANDING_DIR%\license.rtf" if "!LICENSE_PATH!"=="" set "LICENSE_PATH=%TMP_BRANDING_DIR%\license.rtf"
    if exist "%TMP_BRANDING_DIR%\%STACK_NAME%_eula.rtf" if "!LICENSE_PATH!"=="" set "LICENSE_PATH=%TMP_BRANDING_DIR%\%STACK_NAME%_eula.rtf"
)
if not exist "!ICON_PATH!" (
    if exist "%TMP_BRANDING_DIR%\app.ico" (
        set "ICON_PATH=%TMP_BRANDING_DIR%\app.ico"
    ) else if exist "%TMP_BRANDING_DIR%\%STACK_NAME%.ico" (
        set "ICON_PATH=%TMP_BRANDING_DIR%\%STACK_NAME%.ico"
    ) else (
        set "ICON_PATH="
    )
)
if not exist "!BANNER_TOP_PATH!" (
    if not exist "%TMP_BRANDING_DIR%" mkdir "%TMP_BRANDING_DIR%" 2>nul
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\synthesize_branding.cmd" "%TARGET_DIR%" --output-dir "%TMP_BRANDING_DIR%" >nul 2>nul
    if exist "%TMP_BRANDING_DIR%\banner_top.bmp" set "BANNER_TOP_PATH=%TMP_BRANDING_DIR%\banner_top.bmp"
)
if not exist "!BANNER_SIDE_PATH!" (
    if not exist "%TMP_BRANDING_DIR%" mkdir "%TMP_BRANDING_DIR%" 2>nul
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\synthesize_branding.cmd" "%TARGET_DIR%" --output-dir "%TMP_BRANDING_DIR%" >nul 2>nul
    if exist "%TMP_BRANDING_DIR%\banner_side.bmp" set "BANNER_SIDE_PATH=%TMP_BRANDING_DIR%\banner_side.bmp"
)
if not exist "!LICENSE_PATH!" set "LICENSE_PATH="

echo.%APP_VERSION% | findstr /I "verawood" >nul 2>&1
if not errorlevel 1 set "APP_VERSION=22.1.0.0"

set "CLEAN_BRANCH=%REPO_BRANCH%"
for %%A in ("%REPO_BRANCH:/=\%") do set "CLEAN_BRANCH=%%~nxA"
if "%CLEAN_BRANCH:~-7%"==".master" set "CLEAN_BRANCH=%CLEAN_BRANCH:~0,-7%"
if "%CLEAN_BRANCH%"=="" set "CLEAN_BRANCH=%APP_VERSION%"

if /I "%VARIANT%"=="offline" (
    set "PROP_OPENEDX_OFFLINE=1"
    if "%APP_NAME%"=="Open edX Platform" set "APP_NAME=Open edX Platform (Offline Air-Gapped)"
    if "%OUT_FILE%"=="" if not "%OUT_DIR%"=="" set "OUT_FILE=%OUT_DIR%\%STACK_NAME%-%CLEAN_BRANCH%-%TARGET_ARCH%-%VARIANT%"
    if "%OUT_FILE%"=="" set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\msi\%STACK_NAME%-%CLEAN_BRANCH%-%TARGET_ARCH%-%VARIANT%"
    for %%O in ("!OUT_FILE!") do (
        set "_BM_OUT_P=%%~dpO"
        if "!_BM_OUT_P:~-1!"=="\" set "_BM_OUT_P=!_BM_OUT_P:~0,-1!"
        if not "!_BM_OUT_P!"=="" if not exist "!_BM_OUT_P!" mkdir "!_BM_OUT_P!" 2>nul
    )
    set "WELCOME_DESC="
    if not "!JQ_BIN!"=="" if exist "%TARGET_DIR%\packaging.json" (
        for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".wizard_copy.welcome_description_offline // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "WELCOME_DESC=%%A"
    )
    if "!WELCOME_DESC!"=="" set "WELCOME_DESC=The Setup Wizard will deploy %APP_NAME% and pre-bundled air-gapped runtimes on your computer."
    set "COMP_TAG= [Pre-bundled / Offline]"
) else (
    set "PROP_OPENEDX_OFFLINE=0"
    if "%APP_NAME%"=="Open edX Platform" set "APP_NAME=Open edX Platform (Online)"
    if "%OUT_FILE%"=="" if not "%OUT_DIR%"=="" set "OUT_FILE=%OUT_DIR%\%STACK_NAME%-%CLEAN_BRANCH%-%TARGET_ARCH%-%VARIANT%"
    if "%OUT_FILE%"=="" set "OUT_FILE=!LIBSCRIPT_ROOT_DIR!\build\packages\msi\%STACK_NAME%-%CLEAN_BRANCH%-%TARGET_ARCH%-%VARIANT%"
    for %%O in ("!OUT_FILE!") do (
        set "_BM_OUT_P=%%~dpO"
        if "!_BM_OUT_P:~-1!"=="\" set "_BM_OUT_P=!_BM_OUT_P:~0,-1!"
        if not "!_BM_OUT_P!"=="" if not exist "!_BM_OUT_P!" mkdir "!_BM_OUT_P!" 2>nul
    )
    set "WELCOME_DESC="
    if not "!JQ_BIN!"=="" if exist "%TARGET_DIR%\packaging.json" (
        for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".wizard_copy.welcome_description_online // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "WELCOME_DESC=%%A"
    )
    if "!WELCOME_DESC!"=="" set "WELCOME_DESC=The Setup Wizard will download and install %APP_NAME% and required runtimes on your computer."
    set "COMP_TAG="
)

set "_BMSI_EMIT_DSC=0"
set "_BMSI_VAR="
if defined LIBSCRIPT_VARIANT set "_BMSI_VAR=!LIBSCRIPT_VARIANT!"
if defined LIBSCRIPT_CLI_VARIANT set "_BMSI_VAR=!LIBSCRIPT_CLI_VARIANT!"
if defined _BMSI_VAR (
    if /I "!_BMSI_VAR:~0,6!"=="distro" set "_BMSI_EMIT_DSC=1"
)
if defined LIBSCRIPT_DISTRO_COMPONENTS set "_BMSI_EMIT_DSC=1"
if "!_BMSI_EMIT_DSC!"=="1" (
    if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" (
        if exist "%TARGET_DIR%\packaging.json" (
            call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" --out "!OUT_FILE!" --app-name "!APP_NAME!" --app-version "!APP_VERSION!" --manifest "%TARGET_DIR%\packaging.json"
        ) else (
            call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\emit_winget_dsc.cmd" --out "!OUT_FILE!" --app-name "!APP_NAME!" --app-version "!APP_VERSION!"
        )
    )
)

set "EXIT_DESC=%APP_NAME% services have been successfully installed and started."
set "SHORTCUT_1_TEXT=Create %APP_NAME% desktop shortcut"
set "SHORTCUT_2_TEXT=Create %APP_NAME% management console shortcut"
set "LAUNCH_1_TEXT=Launch %APP_NAME% in Web Browser"
set "LAUNCH_2_TEXT=Launch %APP_NAME% Administration Dashboard"

if not "!JQ_BIN!"=="" if exist "%TARGET_DIR%\packaging.json" (
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".wizard_copy.exit_description // empty" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "EXIT_DESC=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r "if (.shortcuts | length) >= 1 then \"Create \" + .shortcuts[0].title + \" shortcut\" else empty end" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "SHORTCUT_1_TEXT=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r "if (.shortcuts | length) >= 2 then \"Create \" + .shortcuts[1].title + \" shortcut\" else empty end" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "SHORTCUT_2_TEXT=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r "if (.browser_launch.targets | length) >= 1 then .browser_launch.targets[0].title else empty end" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "LAUNCH_1_TEXT=%%A"
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r "if (.browser_launch.targets | length) >= 2 then .browser_launch.targets[1].title else empty end" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "LAUNCH_2_TEXT=%%A"
)

set "WXS_FILE=%OUT_FILE%.wxs"

:: Harvest bundled dependency licenses
set "TMP_WORK_DIR=!LIBSCRIPT_ROOT_DIR!\tmp\msi_build_%RANDOM%"
if not exist "%TMP_WORK_DIR%" mkdir "%TMP_WORK_DIR%" >nul 2>&1
set "HARVESTED_LICENSES_DIR=%TMP_WORK_DIR%\licenses"
set "MULTI_LICENSE_PROPS_FILE=%TMP_WORK_DIR%\multi_license_props.xml"
set "MULTI_LICENSE_DLGS_FILE=%TMP_WORK_DIR%\multi_license_dlgs.xml"
set "MULTI_LICENSE_UISEQ_FILE=%TMP_WORK_DIR%\multi_license_uiseq.xml"
set "MULTI_LICENSE_EXEC_SEQ_FILE=%TMP_WORK_DIR%\multi_license_exec_seq.xml"
set "LAST_LICENSE_DLG=Dlg_License"

set "LICENSE_MODE=consolidated_eula"
if not "!JQ_BIN!"=="" if exist "%TARGET_DIR%\packaging.json" (
    for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".branding.license_mode // \"consolidated_eula\"" "%TARGET_DIR%\packaging.json"" 2^>nul`) do set "LICENSE_MODE=%%A"
)

if /I "%LICENSE_MODE%"=="chained_dialogs" (
    if exist "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\harvest_licenses.cmd" (
        if not "%TARGET_DIR%"=="" (
            if exist "%TARGET_DIR%" (
                call "!LIBSCRIPT_ROOT_DIR!\synthesis\msi\harvest_licenses.cmd" "%TARGET_DIR%" --out-dir "%HARVESTED_LICENSES_DIR%" --force >nul 2>&1
            )
        )
    )
    if exist "%HARVESTED_LICENSES_DIR%\licenses_manifest.json" (
        call :generate_multi_license_xml "%HARVESTED_LICENSES_DIR%\licenses_manifest.json" "%HARVESTED_LICENSES_DIR%" "%TMP_WORK_DIR%"
        if exist "%TMP_WORK_DIR%\last_license_dlg.txt" set /p LAST_LICENSE_DLG=<"%TMP_WORK_DIR%\last_license_dlg.txt"
    )
)
if not exist "%MULTI_LICENSE_EXEC_SEQ_FILE%" (
    > "%MULTI_LICENSE_EXEC_SEQ_FILE%" echo       ^<Custom Action="CA_AbortNoLicense" Before="InstallInitialize"^>^<^^![CDATA[NOT Installed AND NOT ^(AGREE_ALL_LICENSES="1"^) AND NOT ^(LICENSE_ACCEPTED="1"^)]]^>^</Custom^>
)

if defined ICON_PATH set "ICON_PATH=!ICON_PATH:/=\!"
if defined BANNER_TOP_PATH set "BANNER_TOP_PATH=!BANNER_TOP_PATH:/=\!"
if defined BANNER_SIDE_PATH set "BANNER_SIDE_PATH=!BANNER_SIDE_PATH:/=\!"
if defined LICENSE_PATH set "LICENSE_PATH=!LICENSE_PATH:/=\!"
set "REL_CC0_ASSETS=..\cc0-assets\libscript\%STACK_NAME%\assets"

:: ## Overview
:: Emits the complete WiX XML manifest.
setlocal DisableDelayedExpansion
(
    echo ^<?xml version="1.0" encoding="UTF-8"?^>
    echo ^<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi"^>
    echo   ^<Product Id="%PRODUCT_CODE%" Name="%APP_NAME%" Language="1033" Version="%APP_VERSION%" Manufacturer="%APP_PUBLISHER%" UpgradeCode="%UPGRADE_CODE%"^>
    echo     ^<Package InstallerVersion="200" Compressed="yes" SummaryCodepage="1252" Platform="%TARGET_ARCH%" InstallScope="%install_scope%" Description="%APP_NAME% Windows Installer" /^>
    if /I "%VARIANT%"=="offline" (
        echo     ^<Media Id="1" Cabinet="engine.cab" EmbedCab="yes" CompressionLevel="mszip" /^>
        echo     ^<Media Id="2" Cabinet="runtimes.cab" EmbedCab="yes" CompressionLevel="medium" /^>
        echo     ^<Media Id="3" Cabinet="databases.cab" EmbedCab="yes" CompressionLevel="medium" /^>
        echo     ^<Media Id="4" Cabinet="codebase.cab" EmbedCab="yes" CompressionLevel="medium" /^>
    ) else (
        echo     ^<Media Id="1" Cabinet="engine.cab" EmbedCab="yes" CompressionLevel="mszip" /^>
    )
    echo     ^<MajorUpgrade DowngradeErrorMessage="A newer version of [ProductName] is already installed. Setup will now exit." Schedule="afterInstallInitialize" AllowSameVersionUpgrades="no" IgnoreRemoveFailure="no" /^>
    if not "%ICON_PATH%"=="" (
        echo     ^<Icon Id="AppIcon.ico" SourceFile="%ICON_PATH%" /^>
        echo     ^<Binary Id="AppIcon.ico" SourceFile="%ICON_PATH%" /^>
        echo     ^<Property Id="ARPPRODUCTICON" Value="AppIcon.ico" /^>
    )
    if exist "%LIBSCRIPT_ROOT_DIR%\synthesis\msi\assets\openedx_lms.ico" (
        echo     ^<Icon Id="LmsIcon.ico" SourceFile="%LIBSCRIPT_ROOT_DIR%\synthesis\msi\assets\openedx_lms.ico" /^>
        echo     ^<Binary Id="LmsIcon.ico" SourceFile="%LIBSCRIPT_ROOT_DIR%\synthesis\msi\assets\openedx_lms.ico" /^>
    ) else if exist "%CC0_ASSETS%\openedx_lms.ico" (
        echo     ^<Icon Id="LmsIcon.ico" SourceFile="%CC0_ASSETS%\openedx_lms.ico" /^>
        echo     ^<Binary Id="LmsIcon.ico" SourceFile="%CC0_ASSETS%\openedx_lms.ico" /^>
    ) else if not "%ICON_PATH%"=="" (
        echo     ^<Icon Id="LmsIcon.ico" SourceFile="%ICON_PATH%" /^>
        echo     ^<Binary Id="LmsIcon.ico" SourceFile="%ICON_PATH%" /^>
    )
    if exist "%LIBSCRIPT_ROOT_DIR%\synthesis\msi\assets\openedx_studio.ico" (
        echo     ^<Icon Id="StudioIcon.ico" SourceFile="%LIBSCRIPT_ROOT_DIR%\synthesis\msi\assets\openedx_studio.ico" /^>
        echo     ^<Binary Id="StudioIcon.ico" SourceFile="%LIBSCRIPT_ROOT_DIR%\synthesis\msi\assets\openedx_studio.ico" /^>
    ) else if exist "%CC0_ASSETS%\openedx_studio.ico" (
        echo     ^<Icon Id="StudioIcon.ico" SourceFile="%CC0_ASSETS%\openedx_studio.ico" /^>
        echo     ^<Binary Id="StudioIcon.ico" SourceFile="%CC0_ASSETS%\openedx_studio.ico" /^>
    ) else if not "%ICON_PATH%"=="" (
        echo     ^<Icon Id="StudioIcon.ico" SourceFile="%ICON_PATH%" /^>
        echo     ^<Binary Id="StudioIcon.ico" SourceFile="%ICON_PATH%" /^>
    )
    echo     ^<Property Id="ARPURLINFOABOUT" Value="%APP_URL%" /^>
    echo     ^<Property Id="PROP_OPENEDX_OFFLINE" Value="%PROP_OPENEDX_OFFLINE%" Secure="yes" /^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo     ^<Binary Id="WixUIBannerBmp" SourceFile="%BANNER_TOP_PATH%" /^>
        echo     ^<WixVariable Id="WixUIBannerBmp" Value="%BANNER_TOP_PATH%" /^>
    )
    if not "%BANNER_SIDE_PATH%"=="" (
        echo     ^<Binary Id="WixUIDialogBmp" SourceFile="%BANNER_SIDE_PATH%" /^>
        echo     ^<WixVariable Id="WixUIDialogBmp" Value="%BANNER_SIDE_PATH%" /^>
    )
    if not "%LICENSE_PATH%"=="" echo     ^<WixVariable Id="WixUILicenseRtf" Value="%LICENSE_PATH%" /^>

    echo     ^<Property Id="SETUP_MODE" Value="%SETUP_MODE%" Secure="yes" /^>
    echo     ^<Property Id="AGREE_ALL_LICENSES" Value="0" Secure="yes" /^>
    echo     ^<Property Id="LICENSE_ACCEPTED" Value="0" Secure="yes" /^>
    if exist "%MULTI_LICENSE_PROPS_FILE%" type "%MULTI_LICENSE_PROPS_FILE%"
    echo     ^<Property Id="LAUNCH_BROWSER" Value="1" Secure="yes" /^>
    echo     ^<Property Id="LAUNCH_STUDIO" Value="1" Secure="yes" /^>

    echo     ^<Property Id="WIXUI_INSTALLDIR" Value="INSTALLFOLDER" /^>

    echo     ^<Property Id="USE_EXISTING_PYTHON" Value="1" Secure="yes" /^>
    echo     ^<Property Id="USE_EXISTING_NODE" Value="1" Secure="yes" /^>
    echo     ^<Property Id="USE_EXISTING_MYSQL" Value="0" Secure="yes" /^>

    echo     ^<Property Id="PROP_OPENEDX_EDX_PLATFORM_REPOSITORY" Value="%REPO_URL%" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_VERSION" Value="%REPO_BRANCH%" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_REPO_TYPE" Value="Upstream" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_BRANCH_TYPE" Value="NamedRelease" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_REPO_AUTH_TOKEN" Hidden="yes" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_GIT_DEPTH" Value="1" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_BRANCH_PRESET" Value="Verawood" Secure="yes" /^>
) > "%WXS_FILE%"
(
    echo     ^<Property Id="PROP_LMS_HOST" Value="localhost" Secure="yes" /^>
    echo     ^<Property Id="PROP_LMS_PORT" Value="8000" Secure="yes" /^>
    echo     ^<Property Id="PROP_CMS_HOST" Value="localhost" Secure="yes" /^>
    echo     ^<Property Id="PROP_CMS_PORT" Value="8001" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_ADMIN_EMAIL" Value="admin@openedx.local" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_ADMIN_USERNAME" Value="admin" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_ADMIN_PASSWORD" Value="admin" Hidden="yes" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_SECRET_KEY" Value="insecure-secret-key-replace-in-production" Hidden="yes" Secure="yes" /^>

    echo     ^<Property Id="PROP_MYSQL_PORT" Value="3306" Secure="yes" /^>
    echo     ^<Property Id="PROP_MYSQL_REMOTE_URL" Secure="yes" /^>
    echo     ^<Property Id="PROP_MYSQL_ROOT_PASSWORD" Hidden="yes" Secure="yes" /^>

    echo     ^<Property Id="PROP_REDIS_PORT" Value="6379" Secure="yes" /^>
    echo     ^<Property Id="PROP_REDIS_HOST" Value="127.0.0.1" Secure="yes" /^>
    echo     ^<Property Id="PROP_REDIS_URL" Secure="yes" /^>
    echo     ^<Property Id="PROP_REDIS_PASSWORD" Hidden="yes" Secure="yes" /^>

    echo     ^<Property Id="PROP_MONGODB_PORT" Value="27017" Secure="yes" /^>
    echo     ^<Property Id="PROP_MONGODB_URI" Secure="yes" /^>

    echo     ^<Property Id="PROP_MEILISEARCH_PORT" Value="7700" Secure="yes" /^>
    echo     ^<Property Id="PROP_MEILISEARCH_CUSTOM_URL" Secure="yes" /^>
    echo     ^<Property Id="PROP_MEILISEARCH_MASTER_KEY" Hidden="yes" Secure="yes" /^>

    echo     ^<Property Id="INSTALL_MYSQL" Value="1" Secure="yes" /^>
    echo     ^<Property Id="INSTALL_REDIS" Value="1" Secure="yes" /^>
    echo     ^<Property Id="INSTALL_MONGODB" Value="1" Secure="yes" /^>
    echo     ^<Property Id="INSTALL_MEILISEARCH" Value="1" Secure="yes" /^>
    echo     ^<Property Id="INSTALL_LMS" Value="1" Secure="yes" /^>
    echo     ^<Property Id="INSTALL_CMS" Value="1" Secure="yes" /^>
    echo     ^<Property Id="INSTALL_WORKERS" Value="1" Secure="yes" /^>
    echo     ^<Property Id="IMPORT_DEMO_CONTENT" Value="1" Secure="yes" /^>
    echo     ^<Property Id="INSTALL_MFES" Value="1" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_THEME" Value="none" Secure="yes" /^>
    echo     ^<Property Id="PROP_OPENEDX_THEME_REPO_URL" Secure="yes" /^>
    echo     ^<Property Id="CREATE_SHORTCUT_LMS" Value="1" Secure="yes" /^>
    echo     ^<Property Id="CREATE_SHORTCUT_CMS" Value="1" Secure="yes" /^>

    echo     ^<Directory Id="TARGETDIR" Name="SourceDir"^>
    echo       ^<Directory Id="ProgramFilesFolder"^>
    echo         ^<Directory Id="INSTALLFOLDER" Name="OpenEdX"^>
    echo           ^<Directory Id="LIBSCRIPT_FOLDER" Name="libscript" /^>
    echo         ^</Directory^>
    echo       ^</Directory^>
    echo       ^<Directory Id="ProgramMenuFolder"^>
    echo         ^<Directory Id="OpenEdXProgramMenuFolder" Name="Open edX" /^>
    echo       ^</Directory^>
    echo       ^<Directory Id="DesktopFolder" Name="Desktop" /^>
    echo       ^<Directory Id="CommonAppDataFolder"^>
    echo         ^<Directory Id="COMPANYDATAFOLDER" Name="OpenEdX"^>
    echo           ^<Directory Id="DATAFOLDER" Name="data" /^>
    echo           ^<Directory Id="LOGSFOLDER" Name="logs" /^>
    echo           ^<Directory Id="BACKUPFOLDER" Name="backups" /^>
    echo         ^</Directory^>
    echo       ^</Directory^>
    echo     ^</Directory^>
) >> "%WXS_FILE%"
(
    echo     ^<CustomAction Id="CA_CheckNetworkConnection" Directory="INSTALLFOLDER" ExeCommand="cmd.exe /c &quot;curl.exe -fsSI --max-time 5 https://github.com &gt;nul 2&gt;&amp;1 &amp;&amp; curl.exe -fsSI --max-time 5 https://pypi.org &gt;nul 2&gt;&amp;1&quot;" Execute="immediate" Return="ignore" /^>
    echo     ^<CustomAction Id="CA_CheckPorts" Directory="INSTALLFOLDER" ExeCommand="cmd.exe /c &quot;for %%P in (8000 8001 3306 6379 27017 7700) do netstat -ano 2&gt;nul | findstr /R /C:&quot;:%%P .*LISTENING&quot; &gt;nul &amp;&amp; echo [WARN] Port %%P is currently occupied&quot;" Execute="immediate" Return="ignore" /^>
    echo     ^<CustomAction Id="CA_DetectExistingRuntimes" Directory="TARGETDIR" ExeCommand="cmd.exe /c &quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\status_runtimes.cmd runtimes/python ^&amp; [INSTALLFOLDER]\libscript\workloads\apps\openedx\status_runtimes.cmd runtimes/nodejs&quot;" Execute="deferred" Return="ignore" Impersonate="no" /^>
    echo     ^<CustomAction Id="CA_DetectDatabases" Directory="TARGETDIR" ExeCommand="cmd.exe /c &quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\status_databases.cmd databases/mysql&quot;" Execute="deferred" Return="ignore" Impersonate="no" /^>
    echo     ^<CustomAction Id="CA_AbortNoLicense" Error="Installation aborted: You must accept all bundled software licenses to proceed. Pass AGREE_ALL_LICENSES=1 for unattended installations." /^>
    echo     ^<CustomAction Id="CA_LaunchBrowser" Directory="TARGETDIR" ExeCommand="cmd.exe /c &quot;[LIBSCRIPT_FOLDER]synthesis\msi\launch_browser.cmd&quot; http://[PROP_LMS_HOST]:[PROP_LMS_PORT] &quot;Open edX LMS&quot;" Return="asyncNoWait" /^>
    echo     ^<CustomAction Id="CA_LaunchStudio" Directory="TARGETDIR" ExeCommand="cmd.exe /c &quot;[LIBSCRIPT_FOLDER]synthesis\msi\launch_browser.cmd&quot; http://[PROP_CMS_HOST]:[PROP_CMS_PORT]/authoring/home &quot;Open edX Studio&quot;" Return="asyncNoWait" /^>
) >> "%WXS_FILE%"
(
    echo     ^<CustomAction Id="InstallOpenEdXService" Directory="TARGETDIR" ExeCommand="cmd.exe /c set &quot;INSTALLFOLDER=[INSTALLFOLDER] &quot;&amp; set &quot;LIBSCRIPT_FOLDER=[LIBSCRIPT_FOLDER] &quot;&amp; set &quot;OPENEDX_INSTALL_DIR=[INSTALLFOLDER] &quot;&amp; set &quot;OPENEDX_DATA_DIR=[DATAFOLDER] &quot;&amp; set &quot;OPENEDX_LOG_DIR=[LOGSFOLDER] &quot;&amp; set &quot;BACKUP_DIR=[BACKUPFOLDER] &quot;&amp; (if exist &quot;[INSTALLFOLDER]\libscript\libscript.cmd&quot; (&quot;[INSTALLFOLDER]\libscript\libscript.cmd&quot; install workloads/apps/openedx --offline=[PROP_OPENEDX_OFFLINE] --install-dir=&quot;[INSTALLFOLDER]&quot; --data-dir=&quot;[DATAFOLDER]&quot; --log-dir=&quot;[LOGSFOLDER]&quot; --backup-dir=&quot;[BACKUPFOLDER]&quot; --use-existing-python=[USE_EXISTING_PYTHON] --use-existing-node=[USE_EXISTING_NODE] --install-mysql=[INSTALL_MYSQL] --install-redis=[INSTALL_REDIS] --install-mongodb=[INSTALL_MONGODB] --install-meilisearch=[INSTALL_MEILISEARCH] --install-lms=[INSTALL_LMS] --install-cms=[INSTALL_CMS] --install-workers=[INSTALL_WORKERS] --import-demo=[IMPORT_DEMO_CONTENT] --enable-mfes=[INSTALL_MFES] --lms-port=[PROP_LMS_PORT] --cms-port=[PROP_CMS_PORT] --mysql-port=[PROP_MYSQL_PORT] --mysql-url=&quot;[PROP_MYSQL_REMOTE_URL]&quot; --redis-port=[PROP_REDIS_PORT] --redis-url=&quot;[PROP_REDIS_URL]&quot; --mongodb-port=[PROP_MONGODB_PORT] --mongodb-uri=&quot;[PROP_MONGODB_URI]&quot; --meilisearch-port=[PROP_MEILISEARCH_PORT] --meilisearch-url=&quot;[PROP_MEILISEARCH_CUSTOM_URL]&quot; --repo=&quot;[PROP_OPENEDX_EDX_PLATFORM_REPOSITORY]&quot; --version=&quot;[PROP_OPENEDX_VERSION]&quot; --admin-user=&quot;[PROP_OPENEDX_ADMIN_USERNAME]&quot; --admin-password=&quot;[PROP_OPENEDX_ADMIN_PASSWORD]&quot; --admin-email=&quot;[PROP_OPENEDX_ADMIN_EMAIL]&quot; --theme=&quot;[PROP_OPENEDX_THEME]&quot;) else if exist &quot;[LIBSCRIPT_FOLDER]libscript.cmd&quot; (&quot;[LIBSCRIPT_FOLDER]libscript.cmd&quot; install workloads/apps/openedx --offline=[PROP_OPENEDX_OFFLINE] --install-dir=&quot;[INSTALLFOLDER]&quot; --data-dir=&quot;[DATAFOLDER]&quot; --log-dir=&quot;[LOGSFOLDER]&quot; --backup-dir=&quot;[BACKUPFOLDER]&quot; --use-existing-python=[USE_EXISTING_PYTHON] --use-existing-node=[USE_EXISTING_NODE] --install-mysql=[INSTALL_MYSQL] --install-redis=[INSTALL_REDIS] --install-mongodb=[INSTALL_MONGODB] --install-meilisearch=[INSTALL_MEILISEARCH] --install-lms=[INSTALL_LMS] --install-cms=[INSTALL_CMS] --install-workers=[INSTALL_WORKERS] --import-demo=[IMPORT_DEMO_CONTENT] --enable-mfes=[INSTALL_MFES] --lms-port=[PROP_LMS_PORT] --cms-port=[PROP_CMS_PORT] --mysql-port=[PROP_MYSQL_PORT] --mysql-url=&quot;[PROP_MYSQL_REMOTE_URL]&quot; --redis-port=[PROP_REDIS_PORT] --redis-url=&quot;[PROP_REDIS_URL]&quot; --mongodb-port=[PROP_MONGODB_PORT] --mongodb-uri=&quot;[PROP_MONGODB_URI]&quot; --meilisearch-port=[PROP_MEILISEARCH_PORT] --meilisearch-url=&quot;[PROP_MEILISEARCH_CUSTOM_URL]&quot; --repo=&quot;[PROP_OPENEDX_EDX_PLATFORM_REPOSITORY]&quot; --version=&quot;[PROP_OPENEDX_VERSION]&quot; --admin-user=&quot;[PROP_OPENEDX_ADMIN_USERNAME]&quot; --admin-password=&quot;[PROP_OPENEDX_ADMIN_PASSWORD]&quot; --admin-email=&quot;[PROP_OPENEDX_ADMIN_EMAIL]&quot; --theme=&quot;[PROP_OPENEDX_THEME]&quot;) else (&quot;C:\libscript\libscript.cmd&quot; install workloads/apps/openedx --offline=[PROP_OPENEDX_OFFLINE] --install-dir=&quot;[INSTALLFOLDER]&quot; --data-dir=&quot;[DATAFOLDER]&quot; --log-dir=&quot;[LOGSFOLDER]&quot; --backup-dir=&quot;[BACKUPFOLDER]&quot; --use-existing-python=[USE_EXISTING_PYTHON] --use-existing-node=[USE_EXISTING_NODE] --install-mysql=[INSTALL_MYSQL] --install-redis=[INSTALL_REDIS] --install-mongodb=[INSTALL_MONGODB] --install-meilisearch=[INSTALL_MEILISEARCH] --install-lms=[INSTALL_LMS] --install-cms=[INSTALL_CMS] --install-workers=[INSTALL_WORKERS] --import-demo=[IMPORT_DEMO_CONTENT] --enable-mfes=[INSTALL_MFES] --lms-port=[PROP_LMS_PORT] --cms-port=[PROP_CMS_PORT] --mysql-port=[PROP_MYSQL_PORT] --mysql-url=&quot;[PROP_MYSQL_REMOTE_URL]&quot; --redis-port=[PROP_REDIS_PORT] --redis-url=&quot;[PROP_REDIS_URL]&quot; --mongodb-port=[PROP_MONGODB_PORT] --mongodb-uri=&quot;[PROP_MONGODB_URI]&quot; --meilisearch-port=[PROP_MEILISEARCH_PORT] --meilisearch-url=&quot;[PROP_MEILISEARCH_CUSTOM_URL]&quot; --repo=&quot;[PROP_OPENEDX_EDX_PLATFORM_REPOSITORY]&quot; --version=&quot;[PROP_OPENEDX_VERSION]&quot; --admin-user=&quot;[PROP_OPENEDX_ADMIN_USERNAME]&quot; --admin-password=&quot;[PROP_OPENEDX_ADMIN_PASSWORD]&quot; --admin-email=&quot;[PROP_OPENEDX_ADMIN_EMAIL]&quot; --theme=&quot;[PROP_OPENEDX_THEME]&quot;)) &gt;&gt; &quot;[LOGSFOLDER]\install_openedx.log&quot; 2^&gt;^&amp;1" Execute="deferred" Return="ignore" Impersonate="no" /^>
) >> "%WXS_FILE%"
(
    echo     ^<CustomAction Id="InstallWorkersService" Directory="TARGETDIR" ExeCommand="cmd.exe /c set &quot;OPENEDX_INSTALL_DIR=[INSTALLFOLDER] &quot;&amp; (if exist &quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\workers.cmd&quot; (&quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\workers.cmd&quot; start) else if exist &quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\workers.cmd&quot; (&quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\workers.cmd&quot; start) else (&quot;C:\libscript\workloads\apps\openedx\workers.cmd&quot; start)) &gt;&gt; &quot;[LOGSFOLDER]\install_workers.log&quot; 2^&gt;^&amp;1" Execute="deferred" Return="ignore" Impersonate="no" /^>
    echo     ^<CustomAction Id="StopWorkersService" Directory="TARGETDIR" ExeCommand="cmd.exe /c set &quot;OPENEDX_INSTALL_DIR=[INSTALLFOLDER] &quot;&amp; (if exist &quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\workers.cmd&quot; (&quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\workers.cmd&quot; stop) else if exist &quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\workers.cmd&quot; (&quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\workers.cmd&quot; stop) else (&quot;C:\libscript\workloads\apps\openedx\workers.cmd&quot; stop))" Execute="deferred" Return="ignore" Impersonate="no" /^>
    echo     ^<CustomAction Id="ImportDemoContentAction" Directory="TARGETDIR" ExeCommand="cmd.exe /c set &quot;OPENEDX_INSTALL_DIR=[INSTALLFOLDER] &quot;&amp; set &quot;OPENEDX_DATA_DIR=[DATAFOLDER] &quot;&amp; (if exist &quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\import_demo.cmd&quot; (&quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\import_demo.cmd&quot; course &amp;&amp; &quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\import_demo.cmd&quot; libraries) else if exist &quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\import_demo.cmd&quot; (&quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\import_demo.cmd&quot; course &amp;&amp; &quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\import_demo.cmd&quot; libraries) else (&quot;C:\libscript\workloads\apps\openedx\import_demo.cmd&quot; course &amp;&amp; &quot;C:\libscript\workloads\apps\openedx\import_demo.cmd&quot; libraries)) &gt;&gt; &quot;[LOGSFOLDER]\install_demo.log&quot; 2^&gt;^&amp;1" Execute="deferred" Return="ignore" Impersonate="no" /^>
    echo     ^<CustomAction Id="BuildMFEsAction" Directory="TARGETDIR" ExeCommand="cmd.exe /c set &quot;OPENEDX_INSTALL_DIR=[INSTALLFOLDER] &quot;&amp; (if exist &quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\mfe.cmd&quot; (&quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\mfe.cmd&quot; build all &amp;&amp; &quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\mfe.cmd&quot; deploy all) else if exist &quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\mfe.cmd&quot; (&quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\mfe.cmd&quot; build all &amp;&amp; &quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\mfe.cmd&quot; deploy all) else (&quot;C:\libscript\workloads\apps\openedx\mfe.cmd&quot; build all &amp;&amp; &quot;C:\libscript\workloads\apps\openedx\mfe.cmd&quot; deploy all)) &gt;&gt; &quot;[LOGSFOLDER]\install_mfe.log&quot; 2^&gt;^&amp;1" Execute="deferred" Return="ignore" Impersonate="no" /^>
    echo     ^<CustomAction Id="PostInstallHealthcheck" Directory="TARGETDIR" ExeCommand="cmd.exe /c set &quot;OPENEDX_INSTALL_DIR=[INSTALLFOLDER] &quot;&amp; (if exist &quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\healthcheck.cmd&quot; (&quot;[INSTALLFOLDER]\libscript\workloads\apps\openedx\healthcheck.cmd&quot;) else if exist &quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\healthcheck.cmd&quot; (&quot;[LIBSCRIPT_FOLDER]workloads\apps\openedx\healthcheck.cmd&quot;) else (&quot;C:\libscript\workloads\apps\openedx\healthcheck.cmd&quot;)) &gt;&gt; &quot;[LOGSFOLDER]\install_health.log&quot; 2^&gt;^&amp;1" Execute="deferred" Return="ignore" Impersonate="no" /^>
    echo     ^<CustomAction Id="InstallMySQLService" Directory="TARGETDIR" ExeCommand="cmd.exe /c &quot;[INSTALLFOLDER]\libscript\libscript.cmd&quot; install databases/mysql --port=[PROP_MYSQL_PORT] &gt;&gt; &quot;[LOGSFOLDER]\install_mysql.log&quot; 2^&gt;^&amp;1" Execute="deferred" Return="ignore" Impersonate="no" /^>
    echo     ^<CustomAction Id="InstallRedisService" Directory="TARGETDIR" ExeCommand="cmd.exe /c &quot;[INSTALLFOLDER]\libscript\libscript.cmd&quot; install caches/redis --port=[PROP_REDIS_PORT] &gt;&gt; &quot;[LOGSFOLDER]\install_redis.log&quot; 2^&gt;^&amp;1" Execute="deferred" Return="ignore" Impersonate="no" /^>
    echo     ^<CustomAction Id="UninstallOpenEdXService" Directory="TARGETDIR" ExeCommand="cmd.exe /c &quot;[INSTALLFOLDER]\libscript\libscript.cmd&quot; uninstall workloads/apps/openedx [PURGE_openedx]" Execute="deferred" Return="ignore" Impersonate="no" /^>
) >> "%WXS_FILE%"
(
    echo     ^<UI Id="CustomUI"^>
    echo       ^<Property Id="DefaultUIFont" Value="WixUI_Font_Normal" /^>

    echo       ^<Dialog Id="Dlg_Welcome" Width="370" Height="270" Title="Welcome to [ProductName] Setup"^>
    if not "%BANNER_SIDE_PATH%"=="" echo         ^<Control Id="Bitmap" Type="Bitmap" X="0" Y="0" Width="123" Height="234" Text="WixUIDialogBmp" /^>
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="135" Y="20" Width="220" Height="50" Transparent="yes" NoPrefix="yes" Text="{\WixUI_Font_Bigger}Welcome to the [ProductName] Setup Wizard" /^>
    echo         ^<Control Id="Description" Type="Text" X="135" Y="70" Width="220" Height="70" Transparent="yes" NoPrefix="yes" Text="%WELCOME_DESC%" /^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Disabled="yes" Text="Back" /^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Next"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_License"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>

    echo       ^<Dialog Id="Dlg_License" Width="370" Height="270" Title="[ProductName] Setup"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\WixUI_Font_Title}End-User License Agreement" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="260" Height="20" Transparent="yes" NoPrefix="yes" Text="Please review the bundled software licenses and terms." /^>
    if not "%LICENSE_PATH%"=="" (
        echo         ^<Control Id="AgreementText" Type="ScrollableText" X="20" Y="48" Width="330" Height="178" Sunken="yes" TabSkip="no"^>
        echo           ^<Text SourceFile="%LICENSE_PATH%" /^>
        echo         ^</Control^>
    )
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_Welcome"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="I Agree"^>
    echo           ^<Publish Property="LICENSE_ACCEPTED" Value="1"^>1^</Publish^>
    echo           ^<Publish Property="AGREE_ALL_LICENSES" Value="1"^>1^</Publish^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_SetupType"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
    if exist "%MULTI_LICENSE_DLGS_FILE%" type "%MULTI_LICENSE_DLGS_FILE%"
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_SetupType" Width="370" Height="270" Title="Choose Installation Mode"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\\WixUI_Font_Title}Choose Setup Type" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="260" Height="20" Transparent="yes" NoPrefix="yes" Text="Select your preferred deployment method." /^>
    echo         ^<Control Id="RadioGroup" Type="RadioButtonGroup" X="20" Y="60" Width="330" Height="120" Property="SETUP_MODE"^>
    echo           ^<RadioButtonGroup Property="SETUP_MODE"^>
    echo             ^<RadioButton Value="Simple" X="0" Y="0" Width="320" Height="30" Text="Simple Mode (Express Install) - Installs all components with recommended defaults" /^>
    echo             ^<RadioButton Value="Advanced" X="0" Y="45" Width="320" Height="30" Text="Advanced Mode (Custom Configuration) - Customize component selection, DBaaS URLs, and ports" /^>
    echo           ^</RadioButtonGroup^>
    echo         ^</Control^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_License"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Next"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_Features"^>^<![CDATA[SETUP_MODE="Advanced"]]^>^</Publish^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_VerifyReady"^>^<![CDATA[SETUP_MODE="Simple"]]^>^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_Features" Width="370" Height="270" Title="Custom Component Selection"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\\WixUI_Font_Title}Component Selection &amp; Architecture" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="260" Height="20" Transparent="yes" NoPrefix="yes" Text="Review required runtimes and configure optional services." /^>
    echo         ^<Control Id="Lbl_NonOptHeader" Type="Text" X="20" Y="48" Width="330" Height="14" NoPrefix="yes" Text="Non-Optional Components (always installed):" /^>
    echo         ^<Control Id="Lbl_NonOptList" Type="Text" X="28" Y="63" Width="320" Height="50" NoPrefix="yes" Text="- Python (Python 3.11+ runtime &amp; virtual environment)&#13;&#10;- Node.js (Node.js &amp; npm asset pipeline)&#13;&#10;- Meilisearch (Course search and catalog discovery engine)&#13;&#10;- MySQL (Relational database) &amp; Redis (Cache &amp; Celery broker)&#13;&#10;- MongoDB (Course document datastore)" /^>
    echo         ^<Control Id="Lbl_OptHeader" Type="Text" X="20" Y="114" Width="330" Height="14" NoPrefix="yes" Text="Optional / Configurable Services:" /^>
    echo         ^<Control Id="Chk_LMS" Type="CheckBox" X="28" Y="128" Width="320" Height="14" Property="INSTALL_LMS" CheckBoxValue="1" Text="Open edX LMS Core Service (Port 8000)" /^>
    echo         ^<Control Id="Chk_CMS" Type="CheckBox" X="28" Y="142" Width="320" Height="14" Property="INSTALL_CMS" CheckBoxValue="1" Text="Open edX Studio / CMS Course Authoring (Port 8001)" /^>
    echo         ^<Control Id="Chk_MySQL" Type="CheckBox" X="28" Y="156" Width="320" Height="14" Property="INSTALL_MYSQL" CheckBoxValue="1" Text="Install Local MySQL Service (uncheck if using DBaaS)" /^>
    echo         ^<Control Id="Chk_Redis" Type="CheckBox" X="28" Y="170" Width="320" Height="14" Property="INSTALL_REDIS" CheckBoxValue="1" Text="Install Local Redis Service (uncheck if using Cloud Redis)" /^>
    echo         ^<Control Id="Chk_Workers" Type="CheckBox" X="28" Y="184" Width="320" Height="14" Property="INSTALL_WORKERS" CheckBoxValue="1" Text="Launch Celery Background Workers &amp;&amp; Scheduler" /^>
    echo         ^<Control Id="Chk_Demo" Type="CheckBox" X="28" Y="198" Width="320" Height="14" Property="IMPORT_DEMO_CONTENT" CheckBoxValue="1" Text="Import edX Demo Course &amp;&amp; Content Libraries" /^>
    echo         ^<Control Id="Chk_MFEs" Type="CheckBox" X="28" Y="212" Width="320" Height="14" Property="INSTALL_MFES" CheckBoxValue="1" Text="Build and Deploy Micro-Frontends (Learning, Authn, Account)" /^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_SetupType"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Next"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_InstallLocation"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_InstallLocation" Width="370" Height="270" Title="Destination Folders"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\\WixUI_Font_Title}Destination Folders" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="260" Height="20" Transparent="yes" NoPrefix="yes" Text="Select target locations for binaries, databases, logs, and backups." /^>
    echo         ^<Control Id="Lbl_AppFolder" Type="Text" X="20" Y="48" Width="330" Height="13" NoPrefix="yes" Text="Application Installation Folder:" /^>
    echo         ^<Control Id="Txt_AppFolder" Type="Edit" X="20" Y="61" Width="260" Height="17" Property="INSTALLFOLDER" /^>
    echo         ^<Control Id="Btn_BrowseApp" Type="PushButton" X="285" Y="61" Width="65" Height="17" Text="Browse..."^>
    echo           ^<Publish Property="_BrowseProperty" Value="INSTALLFOLDER"^>1^</Publish^>
    echo           ^<Publish Event="SpawnDialog" Value="BrowseDlg"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Lbl_DataFolder" Type="Text" X="20" Y="80" Width="330" Height="13" NoPrefix="yes" Text="Databases and Media Storage Folder:" /^>
    echo         ^<Control Id="Txt_DataFolder" Type="Edit" X="20" Y="93" Width="260" Height="17" Property="DATAFOLDER" /^>
    echo         ^<Control Id="Btn_BrowseData" Type="PushButton" X="285" Y="93" Width="65" Height="17" Text="Browse..."^>
    echo           ^<Publish Property="_BrowseProperty" Value="DATAFOLDER"^>1^</Publish^>
    echo           ^<Publish Event="SpawnDialog" Value="BrowseDlg"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Lbl_LogsFolder" Type="Text" X="20" Y="112" Width="330" Height="13" NoPrefix="yes" Text="Log Files Folder:" /^>
    echo         ^<Control Id="Txt_LogsFolder" Type="Edit" X="20" Y="125" Width="260" Height="17" Property="LOGSFOLDER" /^>
    echo         ^<Control Id="Btn_BrowseLogs" Type="PushButton" X="285" Y="125" Width="65" Height="17" Text="Browse..."^>
    echo           ^<Publish Property="_BrowseProperty" Value="LOGSFOLDER"^>1^</Publish^>
    echo           ^<Publish Event="SpawnDialog" Value="BrowseDlg"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Lbl_BackupFolder" Type="Text" X="20" Y="144" Width="330" Height="13" NoPrefix="yes" Text="Automated Snapshots &amp; Backups Folder:" /^>
    echo         ^<Control Id="Txt_BackupFolder" Type="Edit" X="20" Y="157" Width="260" Height="17" Property="BACKUPFOLDER" /^>
    echo         ^<Control Id="Btn_BrowseBackup" Type="PushButton" X="285" Y="157" Width="65" Height="17" Text="Browse..."^>
    echo           ^<Publish Property="_BrowseProperty" Value="BACKUPFOLDER"^>1^</Publish^>
    echo           ^<Publish Event="SpawnDialog" Value="BrowseDlg"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_Features"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Next"^>
    echo           ^<Publish Property="LIBSCRIPT_FOLDER" Value="[INSTALLFOLDER]\libscript\"^>1^</Publish^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_RuntimeSelection"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_RuntimeSelection" Width="370" Height="270" Title="Runtime Environment Selection"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\\WixUI_Font_Title}Runtime Environments" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="260" Height="20" Transparent="yes" NoPrefix="yes" Text="Configure Python and Node.js execution runtime providers." /^>
    echo         ^<Control Id="Grp_Python" Type="GroupBox" X="20" Y="50" Width="330" Height="70" Text="Python 3.11+ Execution Runtime" /^>
    echo         ^<Control Id="Rad_PythonExisting" Type="RadioButtonGroup" X="28" Y="65" Width="310" Height="45" Property="USE_EXISTING_PYTHON"^>
    echo           ^<RadioButtonGroup Property="USE_EXISTING_PYTHON"^>
    echo             ^<RadioButton Value="1" X="0" Y="0" Width="310" Height="20" Text="Reuse existing system Python (Detected)" /^>
    echo             ^<RadioButton Value="0" X="0" Y="22" Width="310" Height="20" Text="Install isolated private Python runtime via LibScript" /^>
    echo           ^</RadioButtonGroup^>
    echo         ^</Control^>
    echo         ^<Control Id="Grp_Node" Type="GroupBox" X="20" Y="125" Width="330" Height="70" Text="Node.js 18/20+ Asset Pipeline Runtime" /^>
    echo         ^<Control Id="Rad_NodeExisting" Type="RadioButtonGroup" X="28" Y="140" Width="310" Height="45" Property="USE_EXISTING_NODE"^>
    echo           ^<RadioButtonGroup Property="USE_EXISTING_NODE"^>
    echo             ^<RadioButton Value="1" X="0" Y="0" Width="310" Height="20" Text="Reuse existing system Node.js (Detected)" /^>
    echo             ^<RadioButton Value="0" X="0" Y="22" Width="310" Height="20" Text="Install isolated private Node.js runtime via LibScript" /^>
    echo           ^</RadioButtonGroup^>
    echo         ^</Control^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_InstallLocation"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Next"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_OpenEdX_SourceRepo"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_OpenEdX_SourceRepo" Width="370" Height="270" Title="Source Repository &amp; Release Selection"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\\WixUI_Font_Title}Source Repository &amp; Release" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="260" Height="20" Transparent="yes" NoPrefix="yes" Text="Review the repository source and branch configured for this installer." /^>
    echo         ^<Control Id="Lbl_Repo" Type="Text" X="20" Y="48" Width="330" Height="14" NoPrefix="yes" Text="Configured edx-platform Repository Source (Read-Only):" /^>
    echo         ^<Control Id="Txt_Repo" Type="Edit" X="20" Y="63" Width="330" Height="18" Property="PROP_OPENEDX_EDX_PLATFORM_REPOSITORY" Disabled="yes" /^>
    echo         ^<Control Id="Hint_Repo" Type="Text" X="20" Y="83" Width="330" Height="22" Transparent="yes" NoPrefix="yes" Text="Source repository, local path, or fork configured during installer build." /^>
    echo         ^<Control Id="Lbl_Branch" Type="Text" X="20" Y="110" Width="330" Height="14" NoPrefix="yes" Text="Configured Target Release, Branch, or Tag (Read-Only):" /^>
    echo         ^<Control Id="Txt_Branch" Type="Edit" X="20" Y="125" Width="330" Height="18" Property="PROP_OPENEDX_VERSION" Disabled="yes" /^>
    echo         ^<Control Id="Hint_Branch" Type="Text" X="20" Y="145" Width="330" Height="22" Transparent="yes" NoPrefix="yes" Text="Target branch, release tag, or commit SHA configured during installer build." /^>
    echo         ^<Control Id="Lbl_Token" Type="Text" X="20" Y="175" Width="330" Height="14" NoPrefix="yes" Text="Private Repository Access Token (optional if private fork):" /^>
    echo         ^<Control Id="Txt_Token" Type="Edit" X="20" Y="190" Width="330" Height="18" Property="PROP_OPENEDX_REPO_AUTH_TOKEN" Password="yes" /^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_RuntimeSelection"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Next"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_OpenEdX_Config"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_OpenEdX_Config" Width="370" Height="270" Title="Network and Credentials Configuration"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\WixUI_Font_Title}Network &amp; Credentials" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="260" Height="20" Transparent="yes" NoPrefix="yes" Text="Set service ports and administrator credentials." /^>
    echo         ^<Control Id="Lbl_LmsPort" Type="Text" X="20" Y="50" Width="150" Height="15" Text="LMS Web Port:" /^>
    echo         ^<Control Id="Txt_LmsPort" Type="Edit" X="20" Y="65" Width="140" Height="18" Property="PROP_LMS_PORT" /^>
    echo         ^<Control Id="Lbl_CmsPort" Type="Text" X="180" Y="50" Width="150" Height="15" Text="Studio Web Port:" /^>
    echo         ^<Control Id="Txt_CmsPort" Type="Edit" X="180" Y="65" Width="140" Height="18" Property="PROP_CMS_PORT" /^>

    echo         ^<Control Id="Lbl_AdminUser" Type="Text" X="20" Y="90" Width="150" Height="15" Text="Superuser Username:" /^>
    echo         ^<Control Id="Txt_AdminUser" Type="Edit" X="20" Y="105" Width="140" Height="18" Property="PROP_OPENEDX_ADMIN_USERNAME" /^>
    echo         ^<Control Id="Lbl_AdminPass" Type="Text" X="180" Y="90" Width="150" Height="15" Text="Superuser Password:" /^>
    echo         ^<Control Id="Txt_AdminPass" Type="Edit" X="180" Y="105" Width="140" Height="18" Property="PROP_OPENEDX_ADMIN_PASSWORD" Password="yes" /^>

    echo         ^<Control Id="Lbl_AdminEmail" Type="Text" X="20" Y="130" Width="300" Height="15" Text="Superuser Email Address:" /^>
    echo         ^<Control Id="Txt_AdminEmail" Type="Edit" X="20" Y="145" Width="300" Height="18" Property="PROP_OPENEDX_ADMIN_EMAIL" /^>
    echo         ^<Control Id="Lbl_Theme" Type="Text" X="20" Y="170" Width="150" Height="15" Text="Theme Name (or 'none'):" /^>
    echo         ^<Control Id="Txt_Theme" Type="Edit" X="20" Y="185" Width="140" Height="18" Property="PROP_OPENEDX_THEME" /^>
    echo         ^<Control Id="Lbl_ThemeUrl" Type="Text" X="180" Y="170" Width="150" Height="15" Text="Custom Theme Git URL:" /^>
    echo         ^<Control Id="Txt_ThemeUrl" Type="Edit" X="180" Y="185" Width="170" Height="18" Property="PROP_OPENEDX_THEME_REPO_URL" /^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_OpenEdX_SourceRepo"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Next"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_OpenEdX_DB"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_OpenEdX_DB" Width="370" Height="270" Title="Relational Database / DBaaS Configuration"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\WixUI_Font_Title}Database &amp; DBaaS Configuration" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="260" Height="20" Transparent="yes" NoPrefix="yes" Text="Configure MySQL or an External DBaaS Provider." /^>
    echo         ^<Control Id="Lbl_LocalPort" Type="Text" X="20" Y="50" Width="300" Height="15" Text="Local MySQL Port (if self-hosted):" /^>
    echo         ^<Control Id="Txt_LocalPort" Type="Edit" X="20" Y="65" Width="120" Height="18" Property="PROP_MYSQL_PORT" /^>

    echo         ^<Control Id="Lbl_RemoteUrl" Type="Text" X="20" Y="90" Width="330" Height="15" Text="External DBaaS URL (e.g. AWS RDS / PlanetScale / Azure):" /^>
    echo         ^<Control Id="Txt_RemoteUrl" Type="Edit" X="20" Y="105" Width="330" Height="18" Property="PROP_MYSQL_REMOTE_URL" /^>
    echo         ^<Control Id="Hint_Remote" Type="Text" X="20" Y="125" Width="330" Height="25" Transparent="yes" Text="Format: mysql://user:password@host:port/database. Providing a remote DBaaS URL automatically bypasses local MySQL setup." /^>

    echo         ^<Control Id="Lbl_RootPass" Type="Text" X="20" Y="155" Width="300" Height="15" Text="Local MySQL Root Password (ignored if DBaaS is used):" /^>
    echo         ^<Control Id="Txt_RootPass" Type="Edit" X="20" Y="170" Width="200" Height="18" Property="PROP_MYSQL_ROOT_PASSWORD" Password="yes" /^>

    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_OpenEdX_Config"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Next"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_OpenEdX_CacheSearch"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_OpenEdX_CacheSearch" Width="370" Height="270" Title="Cache, Document Store &amp; Search Configuration"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\WixUI_Font_Title}Cache, Document Store &amp; Search" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="260" Height="20" Transparent="yes" NoPrefix="yes" Text="Configure Redis, MongoDB Atlas, and Meilisearch." /^>

    echo         ^<Control Id="Lbl_RedisPort" Type="Text" X="20" Y="50" Width="150" Height="15" Text="Redis Port (e.g. 6379, 6380):" /^>
    echo         ^<Control Id="Txt_RedisPort" Type="Edit" X="20" Y="65" Width="120" Height="18" Property="PROP_REDIS_PORT" /^>
    echo         ^<Control Id="Lbl_RedisUrl" Type="Text" X="160" Y="50" Width="190" Height="15" Text="Remote Redis DBaaS / URI:" /^>
    echo         ^<Control Id="Txt_RedisUrl" Type="Edit" X="160" Y="65" Width="190" Height="18" Property="PROP_REDIS_URL" /^>

    echo         ^<Control Id="Lbl_MongoUri" Type="Text" X="20" Y="95" Width="330" Height="15" Text="MongoDB Atlas URI / Connection String:" /^>
    echo         ^<Control Id="Txt_MongoUri" Type="Edit" X="20" Y="110" Width="330" Height="18" Property="PROP_MONGODB_URI" /^>

    echo         ^<Control Id="Lbl_MeiliUrl" Type="Text" X="20" Y="135" Width="330" Height="15" Text="Remote Meilisearch Cloud URL:" /^>
    echo         ^<Control Id="Txt_MeiliUrl" Type="Edit" X="20" Y="150" Width="330" Height="18" Property="PROP_MEILISEARCH_CUSTOM_URL" /^>

    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_OpenEdX_DB"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Next" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Next"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_VerifyReady"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_VerifyReady" Width="370" Height="270" Title="Ready to Install [ProductName]"^>
    if not "%BANNER_TOP_PATH%"=="" (
        echo         ^<Control Id="BannerBitmap" Type="Bitmap" X="0" Y="0" Width="370" Height="44" Text="WixUIBannerBmp" /^>
        echo         ^<Control Id="BannerLine" Type="Line" X="0" Y="44" Width="370" Height="0" /^>
    )
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="15" Y="6" Width="260" Height="15" Transparent="yes" NoPrefix="yes" Text="{\WixUI_Font_Title}Ready to Install [ProductName]" /^>
    echo         ^<Control Id="Description" Type="Text" X="25" Y="22" Width="280" Height="20" Transparent="yes" NoPrefix="yes" Text="Review the components being installed on your computer." /^>
    echo         ^<Control Id="Summary" Type="Text" X="20" Y="48" Width="330" Height="14" NoPrefix="yes" Text="Non-optional components to be installed:" /^>
    echo         ^<Control Id="CompPython" Type="Text" X="28" Y="64" Width="320" Height="13" NoPrefix="yes" Text="- python (Python 3.11+ runtime &amp; virtual environment)%COMP_TAG%" /^>
    echo         ^<Control Id="CompNode" Type="Text" X="28" Y="78" Width="320" Height="13" NoPrefix="yes" Text="- nodejs (Node.js &amp; npm asset compilation pipeline)%COMP_TAG%" /^>
    echo         ^<Control Id="CompMeili" Type="Text" X="28" Y="92" Width="320" Height="13" NoPrefix="yes" Text="- meilisearch (Course search and catalog discovery engine)%COMP_TAG%" /^>
    echo         ^<Control Id="CompMySQL" Type="Text" X="28" Y="106" Width="320" Height="13" NoPrefix="yes" Text="- mysql (Relational database for users and course metadata)%COMP_TAG%" /^>
    echo         ^<Control Id="CompRedis" Type="Text" X="28" Y="120" Width="320" Height="13" NoPrefix="yes" Text="- redis (In-memory caching and Celery asynchronous task broker)%COMP_TAG%" /^>
    echo         ^<Control Id="CompMongo" Type="Text" X="28" Y="134" Width="320" Height="13" NoPrefix="yes" Text="- mongodb (Document datastore for courseware modules)%COMP_TAG%" /^>
    echo         ^<Control Id="CompLMS" Type="Text" X="28" Y="148" Width="320" Height="13" NoPrefix="yes" Text="- openedx (Open edX LMS on port [PROP_LMS_PORT], Studio on port [PROP_CMS_PORT])%COMP_TAG%" /^>
    echo         ^<Control Id="CompWorkers" Type="Text" X="28" Y="162" Width="320" Height="13" NoPrefix="yes" Text="- workers (Celery asynchronous task workers &amp; beat scheduler)%COMP_TAG%" /^>
    echo         ^<Control Id="CompDemo" Type="Text" X="28" Y="176" Width="320" Height="13" NoPrefix="yes" Text="- content (Demo courseware and content libraries catalog)%COMP_TAG%" /^>
    echo         ^<Control Id="CompMFEs" Type="Text" X="28" Y="190" Width="320" Height="13" NoPrefix="yes" Text="- mfes (Micro-Frontends: Learning, Authn, Account)%COMP_TAG%" /^>
    echo         ^<Control Id="Instructions" Type="Text" X="20" Y="208" Width="330" Height="24" Text="Click Install to begin installation. If you want to review or change any settings, click Back." /^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Text="Back"^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_SetupType"^>^<![CDATA[SETUP_MODE="Simple"]]^>^</Publish^>
    echo           ^<Publish Event="NewDialog" Value="Dlg_OpenEdX_CacheSearch"^>^<![CDATA[SETUP_MODE="Advanced"]]^>^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Install" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Install"^>
    echo           ^<Publish Event="EndDialog" Value="Return"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Cancel="yes" Text="Cancel"^>
    echo           ^<Publish Event="EndDialog" Value="Exit"^>1^</Publish^>
    echo         ^</Control^>
    echo       ^</Dialog^>
) >> "%WXS_FILE%"
(
    echo       ^<Dialog Id="Dlg_Exit" Width="370" Height="270" Title="[ProductName] Setup Complete"^>
    if not "%BANNER_SIDE_PATH%"=="" echo         ^<Control Id="Bitmap" Type="Bitmap" X="0" Y="0" Width="123" Height="234" Text="WixUIDialogBmp" /^>
    echo         ^<Control Id="BottomLine" Type="Line" X="0" Y="234" Width="370" Height="0" /^>
    echo         ^<Control Id="Title" Type="Text" X="135" Y="20" Width="220" Height="50" Transparent="yes" NoPrefix="yes" Text="{\\WixUI_Font_Bigger}Completed [ProductName] Setup" /^>
    echo         ^<Control Id="Desc" Type="Text" X="135" Y="70" Width="220" Height="35" Transparent="yes" NoPrefix="yes" Text="%EXIT_DESC%" /^>
    echo         ^<Control Id="CreateLmsShortcutCheckBox" Type="CheckBox" X="135" Y="115" Width="230" Height="15" Property="CREATE_SHORTCUT_LMS" CheckBoxValue="1" Text="%SHORTCUT_1_TEXT%" /^>
    echo         ^<Control Id="CreateCmsShortcutCheckBox" Type="CheckBox" X="135" Y="135" Width="230" Height="15" Property="CREATE_SHORTCUT_CMS" CheckBoxValue="1" Text="%SHORTCUT_2_TEXT%" /^>
    echo         ^<Control Id="LaunchBrowserCheckBox" Type="CheckBox" X="135" Y="155" Width="230" Height="15" Property="LAUNCH_BROWSER" CheckBoxValue="1" Text="%LAUNCH_1_TEXT%" /^>
    echo         ^<Control Id="LaunchStudioCheckBox" Type="CheckBox" X="135" Y="175" Width="230" Height="15" Property="LAUNCH_STUDIO" CheckBoxValue="1" Text="%LAUNCH_2_TEXT%" /^>
    echo         ^<Control Id="Back" Type="PushButton" X="180" Y="243" Width="56" Height="17" Disabled="yes" Text="Back" /^>
    echo         ^<Control Id="Finish" Type="PushButton" X="236" Y="243" Width="56" Height="17" Default="yes" Text="Finish"^>
    echo           ^<Publish Event="DoAction" Value="CA_LaunchBrowser"^>^<![CDATA[LAUNCH_BROWSER="1" AND NOT Installed]]^>^</Publish^>
    echo           ^<Publish Event="DoAction" Value="CA_LaunchStudio"^>^<![CDATA[LAUNCH_STUDIO="1" AND NOT Installed]]^>^</Publish^>
    echo           ^<Publish Event="EndDialog" Value="Return"^>1^</Publish^>
    echo         ^</Control^>
    echo         ^<Control Id="Cancel" Type="PushButton" X="304" Y="243" Width="56" Height="17" Disabled="yes" Text="Cancel" /^>
    echo       ^</Dialog^>

    echo       ^<InstallUISequence^>
    echo         ^<CostInitialize Sequence="800" /^>
    echo         ^<FileCost Sequence="900" /^>
    echo         ^<CostFinalize Sequence="1000" /^>
    echo         ^<Show Dialog="Dlg_Welcome" After="CostFinalize"^>NOT Installed^</Show^>
    if exist "%MULTI_LICENSE_UISEQ_FILE%" type "%MULTI_LICENSE_UISEQ_FILE%"
    echo         ^<Show Dialog="Dlg_Exit" OnExit="success"^>NOT Installed^</Show^>
    echo       ^</InstallUISequence^>
    echo     ^</UI^>

    echo     ^<InstallExecuteSequence^>
    echo       ^<CostInitialize Sequence="800" /^>
    echo       ^<FileCost Sequence="900" /^>
    echo       ^<CostFinalize Sequence="1000" /^>
    if exist "%MULTI_LICENSE_EXEC_SEQ_FILE%" type "%MULTI_LICENSE_EXEC_SEQ_FILE%"
    echo       ^<Custom Action="InstallMySQLService" Before="InstallOpenEdXService"^>^<![CDATA[NOT Installed AND INSTALL_MYSQL="1" AND NOT PROP_MYSQL_REMOTE_URL]]^>^</Custom^>
    echo       ^<Custom Action="InstallRedisService" Before="InstallOpenEdXService"^>^<![CDATA[NOT Installed AND INSTALL_REDIS="1" AND NOT PROP_REDIS_URL]]^>^</Custom^>
    echo       ^<Custom Action="InstallOpenEdXService" Before="InstallFinalize"^>^<![CDATA[NOT Installed AND INSTALL_LMS="1"]]^>^</Custom^>
    echo       ^<Custom Action="InstallWorkersService" After="InstallOpenEdXService"^>^<![CDATA[NOT Installed AND INSTALL_WORKERS="1"]]^>^</Custom^>
    echo       ^<Custom Action="ImportDemoContentAction" After="InstallOpenEdXService"^>^<![CDATA[NOT Installed AND IMPORT_DEMO_CONTENT="1"]]^>^</Custom^>
    echo       ^<Custom Action="BuildMFEsAction" After="InstallOpenEdXService"^>^<![CDATA[NOT Installed AND INSTALL_MFES="1"]]^>^</Custom^>
    echo       ^<Custom Action="PostInstallHealthcheck" After="InstallOpenEdXService"^>^<![CDATA[NOT Installed]]^>^</Custom^>
    echo       ^<Custom Action="StopWorkersService" Before="UninstallOpenEdXService"^>^<![CDATA[REMOVE="ALL"]]^>^</Custom^>
    echo       ^<Custom Action="UninstallOpenEdXService" Before="RemoveFiles"^>REMOVE="ALL"^</Custom^>
    echo     ^</InstallExecuteSequence^>
) >> "%WXS_FILE%"
(
    echo     ^<Feature Id="ProductFeature" Title="%APP_NAME%" Level="1"^>
    echo       ^<ComponentGroupRef Id="LibscriptHarvestedComponents" /^>
    if /I "%VARIANT%"=="offline" echo       ^<ComponentGroupRef Id="LibscriptOfflineCacheComponents" /^>
    echo       ^<ComponentRef Id="CoursewareDataStore" /^>
    echo       ^<ComponentRef Id="CoursewareLogStore" /^>
    echo       ^<ComponentRef Id="CoursewareBackupStore" /^>
    echo       ^<ComponentRef Id="ApplicationShortcuts" /^>
    echo       ^<ComponentRef Id="EnvironmentSettings" /^>
    echo     ^</Feature^>
    echo   ^</Product^>

    echo   ^<Fragment^>
    echo     ^<DirectoryRef Id="INSTALLFOLDER"^>
    echo       ^<Component Id="EnvironmentSettings" Guid="7291A843-159A-46D8-92EF-891029384756"^>
    echo         ^<Environment Id="EnvLibscriptRoot" Name="LIBSCRIPT_ROOT_DIR" Value="[INSTALLFOLDER]libscript" Permanent="no" Action="set" System="yes" /^>
    echo         ^<Environment Id="EnvPathLibscript" Name="PATH" Value="[INSTALLFOLDER]libscript" Permanent="no" Action="set" Part="last" System="yes" /^>
    echo         ^<Environment Id="EnvPathStack" Name="PATH" Value="[INSTALLFOLDER]libscript\workloads\apps\openedx" Permanent="no" Action="set" Part="last" System="yes" /^>
    echo         ^<RegistryValue Root="HKCU" Key="Software\LibScript\OpenEdX" Name="env_configured" Type="integer" Value="1" KeyPath="yes" /^>
    echo       ^</Component^>
    echo     ^</DirectoryRef^>
    echo     ^<DirectoryRef Id="DATAFOLDER"^>
    echo       ^<Component Id="CoursewareDataStore" Guid="7F28A541-11C3-4E80-990A-46D91A883C12" Permanent="yes" NeverOverwrite="yes"^>
    echo         ^<CreateFolder Directory="DATAFOLDER" /^>
    echo       ^</Component^>
    echo     ^</DirectoryRef^>
    echo     ^<DirectoryRef Id="LOGSFOLDER"^>
    echo       ^<Component Id="CoursewareLogStore" Guid="3E4A1521-884A-49A3-A65B-64771C5091E2" Permanent="yes" NeverOverwrite="yes"^>
    echo         ^<CreateFolder Directory="LOGSFOLDER" /^>
    echo       ^</Component^>
    echo     ^</DirectoryRef^>
    echo     ^<DirectoryRef Id="BACKUPFOLDER"^>
    echo       ^<Component Id="CoursewareBackupStore" Guid="98127364-5A4B-4C3D-8E2F-1029384756BA" Permanent="yes" NeverOverwrite="yes"^>
    echo         ^<CreateFolder Directory="BACKUPFOLDER" /^>
    echo       ^</Component^>
    echo     ^</DirectoryRef^>
    echo     ^<DirectoryRef Id="OpenEdXProgramMenuFolder"^>
    echo       ^<Component Id="ApplicationShortcuts" Guid="718293A4-B5C6-4D7E-8F90-123456789ABC"^>
    if not "%ICON_PATH%"=="" (
        echo         ^<Shortcut Id="ShortcutCli" Name="Open edX Management Console" Description="Open edX Management CLI" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\cli.cmd" WorkingDirectory="INSTALLFOLDER" Icon="AppIcon.ico" /^>
        echo         ^<Shortcut Id="ShortcutHealth" Name="Open edX Healthcheck" Description="Open edX Diagnostics Probe" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\healthcheck.cmd" WorkingDirectory="INSTALLFOLDER" /^>
        echo         ^<Shortcut Id="ShortcutDbShell" Name="Open edX Database Console" Description="Open edX MySQL Database Shell" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\dbshell.cmd" Arguments="mysql" WorkingDirectory="INSTALLFOLDER" /^>
        echo         ^<Shortcut Id="ShortcutBackup" Name="Open edX Backup and Restore" Description="Open edX Backup Tool" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\backup.cmd" WorkingDirectory="INSTALLFOLDER" Icon="AppIcon.ico" /^>
        echo         ^<Shortcut Id="DesktopShortcutCli" Directory="DesktopFolder" Name="Open edX Management Console" Description="Open edX Management CLI" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\cli.cmd" WorkingDirectory="INSTALLFOLDER" Icon="AppIcon.ico" /^>
        echo         ^<Shortcut Id="DesktopShortcutLms" Directory="DesktopFolder" Name="Open edX LMS" Description="Open edX Learning Management System" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\cli.cmd" Arguments="lms" WorkingDirectory="INSTALLFOLDER" Icon="LmsIcon.ico" /^>
        echo         ^<Shortcut Id="DesktopShortcutStudio" Directory="DesktopFolder" Name="Open edX Studio" Description="Open edX Studio Course Authoring" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\cli.cmd" Arguments="studio" WorkingDirectory="INSTALLFOLDER" Icon="StudioIcon.ico" /^>
    ) else (
        echo         ^<Shortcut Id="ShortcutCli" Name="Open edX Management Console" Description="Open edX Management CLI" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\cli.cmd" WorkingDirectory="INSTALLFOLDER" /^>
        echo         ^<Shortcut Id="ShortcutHealth" Name="Open edX Healthcheck" Description="Open edX Diagnostics Probe" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\healthcheck.cmd" WorkingDirectory="INSTALLFOLDER" /^>
        echo         ^<Shortcut Id="ShortcutDbShell" Name="Open edX Database Console" Description="Open edX MySQL Database Shell" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\dbshell.cmd" Arguments="mysql" WorkingDirectory="INSTALLFOLDER" /^>
        echo         ^<Shortcut Id="ShortcutBackup" Name="Open edX Backup and Restore" Description="Open edX Backup Tool" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\backup.cmd" WorkingDirectory="INSTALLFOLDER" /^>
        echo         ^<Shortcut Id="DesktopShortcutCli" Directory="DesktopFolder" Name="Open edX Management Console" Description="Open edX Management CLI" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\cli.cmd" WorkingDirectory="INSTALLFOLDER" /^>
        echo         ^<Shortcut Id="DesktopShortcutLms" Directory="DesktopFolder" Name="Open edX LMS" Description="Open edX Learning Management System" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\cli.cmd" Arguments="lms" WorkingDirectory="INSTALLFOLDER" /^>
        echo         ^<Shortcut Id="DesktopShortcutStudio" Directory="DesktopFolder" Name="Open edX Studio" Description="Open edX Studio Course Authoring" Target="[INSTALLFOLDER]libscript\workloads\apps\openedx\cli.cmd" Arguments="studio" WorkingDirectory="INSTALLFOLDER" /^>
    )
    echo         ^<RemoveFolder Id="CleanUpShortCutDir" Directory="OpenEdXProgramMenuFolder" On="uninstall" /^>
    echo         ^<RegistryValue Root="HKCU" Key="Software\LibScript\OpenEdX" Name="installed" Type="integer" Value="1" KeyPath="yes" /^>
    echo       ^</Component^>
    echo     ^</DirectoryRef^>
    echo   ^</Fragment^>
    echo ^</Wix^>
) >> "%WXS_FILE%"
endlocal
setlocal EnableDelayedExpansion

echo [PASS] Successfully generated WiX manifest: %WXS_FILE%

:: ## Overview
:: Executes the primary workflow steps for this section.
set "SCRIPT_DIR=%BUILD_MSI_SCRIPT_DIR%"
set "LIBSCRIPT_ROOT_DIR=%BUILD_MSI_ROOT_DIR%"
set "PAYLOAD_WXS=%OUT_FILE%_payload.wxs"
if /I "%VARIANT%"=="offline" (
    if exist "%TARGET_DIR%\offline_bundle.json" (
        set "CACHE_FILE_COUNT=0"
        if exist "%CACHE_DIR%" (
            for /r "%CACHE_DIR%" %%C in (*) do (
                if /i not "%%~nxC"=="manifest.json" if /i not "%%~nxC"=="checksums.sha256" set /a CACHE_FILE_COUNT+=1
            )
        )
        if "!CACHE_FILE_COUNT!"=="0" (
            echo [INFO] Auto-hydrating offline cache for %STACK_NAME% from %TARGET_DIR%\offline_bundle.json...
            call "!SCRIPT_DIR!\hydrate_offline_cache.cmd" --manifest "%TARGET_DIR%\offline_bundle.json" --cache-dir "%CACHE_DIR%"
            if errorlevel 1 (
                echo [ERROR] Offline cache hydration failed for %STACK_NAME% >&2
                exit /b 1
            )
        )
    )
    call "!SCRIPT_DIR!\harvest_payload.cmd" --root-dir "%BUILD_MSI_ROOT_DIR%" --wix-fragment "%PAYLOAD_WXS%" --directory-id "LIBSCRIPT_FOLDER" --component-group "LibscriptHarvestedComponents" --include-cache "%CACHE_DIR%"
) else (
    call "!SCRIPT_DIR!\harvest_payload.cmd" --root-dir "%BUILD_MSI_ROOT_DIR%" --wix-fragment "%PAYLOAD_WXS%" --directory-id "LIBSCRIPT_FOLDER" --component-group "LibscriptHarvestedComponents"
)
if errorlevel 1 (
    echo [ERROR] harvest_payload.cmd failed >&2
    exit /b 1
)
set "SCRIPT_DIR=%BUILD_MSI_SCRIPT_DIR%"
set "LIBSCRIPT_ROOT_DIR=%BUILD_MSI_ROOT_DIR%"

:: ## Overview
:: Compiles the WiX manifest into an MSI binary using cross-platform msi-rs.
if "%USE_WIX%"=="1" (
    echo [INFO] Using traditional WiX Toolset...
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\wix\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\toolchains\wix\env.cmd" >nul 2>&1
    ) else if exist "C:\Program Files (x86)\WiX Toolset v3.14\bin\candle.exe" (
        set "PATH=!PATH!;C:\Program Files (x86)\WiX Toolset v3.14\bin"
    ) else if exist "C:\Program Files (x86)\WiX Toolset v3.11\bin\candle.exe" (
        set "PATH=!PATH!;C:\Program Files (x86)\WiX Toolset v3.11\bin"
    ) else if exist "!LIBSCRIPT_ROOT_DIR!\tools\wix\candle.exe" (
        set "PATH=!PATH!;!LIBSCRIPT_ROOT_DIR!\tools\wix"
    )
) else (
    if exist "%USERPROFILE%\.libscript\msi-rs\default\bin\candle.exe" (
        set "PATH=!PATH!;%USERPROFILE%\.libscript\msi-rs\default\bin"
    ) else if exist "%USERPROFILE%\.libscript\msi-rs\latest\bin\candle.exe" (
        set "PATH=!PATH!;%USERPROFILE%\.libscript\msi-rs\latest\bin"
    ) else if exist "%USERPROFILE%\.libscript\msi-rs\v0.0.1\bin\candle.exe" (
        set "PATH=!PATH!;%USERPROFILE%\.libscript\msi-rs\v0.0.1\bin"
    )

    where candle.exe >nul 2>&1
    if errorlevel 1 (
        if exist "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" (
            call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" >nul 2>&1
        )
    )

    where candle.exe >nul 2>&1
    if errorlevel 1 (
        if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
            call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install msi-rs v0.0.1 >nul 2>&1
            if exist "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" (
                call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" >nul 2>&1
            )
        )
    )
)


where candle.exe >nul 2>&1
if errorlevel 1 (
    echo [ERROR] candle compiler not found. >&2
    goto compile_err
)

if "%USE_WIX%"=="1" (
    echo [INFO] Compiling MSI with traditional WiX Toolset...
) else (
    echo [INFO] Compiling MSI with pure-Rust msi-rs...
)
candle.exe -nologo -arch %TARGET_ARCH% -out "%OUT_FILE%.wixobj" "%WXS_FILE%"
if errorlevel 1 (
    echo [ERROR] candle compiler failed on %WXS_FILE% >&2
    goto compile_err
)
candle.exe -nologo -arch %TARGET_ARCH% -out "%OUT_FILE%_payload.wixobj" "%PAYLOAD_WXS%"
if errorlevel 1 (
    echo [ERROR] candle compiler failed on %PAYLOAD_WXS% >&2
    goto compile_err
)
set "USE_CACHE_BIND=0"
if /I "%VARIANT%"=="offline" (
    if exist "%CACHE_DIR%" set "USE_CACHE_BIND=1"
)
if "!USE_CACHE_BIND!"=="1" (
    light.exe -nologo -sval -ext WixUIExtension -b "%BUILD_MSI_ROOT_DIR%" -b "%BUILD_MSI_ROOT_DIR%\synthesis\msi\assets" -b "%CC0_ASSETS%" -b "%CACHE_DIR%" -out "%OUT_FILE%.msi" "%OUT_FILE%.wixobj" "%OUT_FILE%_payload.wixobj"
) else (
    light.exe -nologo -sval -ext WixUIExtension -b "%BUILD_MSI_ROOT_DIR%" -b "%BUILD_MSI_ROOT_DIR%\synthesis\msi\assets" -b "%CC0_ASSETS%" -out "%OUT_FILE%.msi" "%OUT_FILE%.wixobj" "%OUT_FILE%_payload.wixobj"
)
if errorlevel 1 (
    echo [ERROR] light linker failed >&2
    goto compile_err
)

if not exist "%OUT_FILE%.msi" (
    echo [ERROR] Target MSI was not generated: %OUT_FILE%.msi >&2
    goto compile_err
)
set "MSI_SIZE=0"
for %%S in ("%OUT_FILE%.msi") do set "MSI_SIZE=%%~zS"
if /I "%VARIANT%"=="offline" (
    REM wincheck disable=CMD2003
    if !MSI_SIZE! LSS 5242880 (
        echo [ERROR] Offline MSI validation failed. The generated MSI is abnormally small ^(!MSI_SIZE! bytes ^< 5242880 bytes^). >&2
        goto compile_err
    )
) else (
    REM wincheck disable=CMD2003
    if !MSI_SIZE! LSS 100000 (
        echo [ERROR] Online MSI validation failed. The generated MSI is abnormally small ^(!MSI_SIZE! bytes ^< 100000 bytes^). >&2
        goto compile_err
    )
)

if "%USE_WIX%"=="1" goto skip_msiinfo

msiinfo "%OUT_FILE%.msi" >nul 2>&1
if errorlevel 1 (
    msiinfo suminfo "%OUT_FILE%.msi" >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] msiinfo structural validation failed. The generated MSI is likely corrupt or the OLE CFB header is malformed. >&2
        goto compile_err
    )
)
:: wincheck disable=CMD3005

:: ## skip_msiinfo
:: Continues post-build validation when msiinfo is not required or already completed.
:skip_msiinfo
echo [PASS] Successfully built %OUT_FILE%.msi
goto :compile_done
:: ## compile_done
:: Validates the compiled MSI binary size and copies it to the output destination.
:compile_done
set "ERR=0"
goto cleanup

:: ## compile_err
:: Handles MSI compilation failure, sets the error status, and triggers cleanup.
:compile_err
set "ERR=1"
goto cleanup

:: ## cleanup
:: Cleans up temporary files, mounts, and background processes before exiting.
:cleanup
if exist "%TMP_WORK_DIR%" rmdir /s /q "%TMP_WORK_DIR%" >nul 2>&1
del /f /q "%OUT_FILE%.wixobj" >nul 2>&1
del /f /q "%OUT_FILE%_payload.wixobj" >nul 2>&1
del /f /q "%WXS_FILE%" >nul 2>&1
del /f /q "%PAYLOAD_WXS%" >nul 2>&1
del /f /q "%OUT_FILE%_payload.manifest" >nul 2>&1
exit /b !ERR!

:: ## resolve_jq_bin
:: Locates or bootstraps jq.exe via LibScript component isolation.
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

:: ## generate_multi_license_xml
:: Synthesizes chained per-component WiX license dialogs, properties, and sequence entries via jq from licenses_manifest.json.
:generate_multi_license_xml
set "_GML_MAN=%~1"
set "_GML_LIC_DIR=%~2"
set "_GML_WORK=%~3"
if "!JQ_BIN!"=="" call :resolve_jq_bin
if "!JQ_BIN!"=="" exit /b 0

set "_GML_RTFS=,"
for %%R in ("!_GML_LIC_DIR!\*_license.rtf") do (
    set "_GML_RN=%%~nR"
    set "_GML_RN=!_GML_RN:~0,-8!"
    set "_GML_RTFS=!_GML_RTFS!!_GML_RN!,"
)

set "_GML_JQ=!_GML_WORK!\multi_lic.jq"
>  "!_GML_JQ!" echo def dq: [34] ^| implode;
>> "!_GML_JQ!" echo def bg: [33] ^| implode;
>> "!_GML_JQ!" echo def q2d: gsub^("'"; dq^);
>> "!_GML_JQ!" echo def xesc: gsub^("&"; "&amp;"^) ^| gsub^("<"; "&lt;"^) ^| gsub^(">"; "&gt;"^) ^| gsub^(dq; "&quot;"^) ^| gsub^("'"; "&apos;"^);
>> "!_GML_JQ!" echo def items: [.licenses[]? ^| .name as $n ^| select^(^(^($n == "openedx" or $n == "app"^) ^| not^) and ^($rtfs ^| contains^("," + $n + ","^)^)^)];
>> "!_GML_JQ!" echo if $mode == "props" then
>> "!_GML_JQ!" echo   items[] ^| ^("      <Property Id='LICENSE_ACCEPTED_" + ^(.name ^| ascii_upcase^) + "' Value='0' Secure='yes' />" ^| q2d^)
>> "!_GML_JQ!" echo elif $mode == "dlgs" then
>> "!_GML_JQ!" echo   items[] ^|
>> "!_GML_JQ!" echo   ^(.title ^| xesc^) as $et ^|
>> "!_GML_JQ!" echo   ^(.spdx ^| xesc^) as $es ^|
>> "!_GML_JQ!" echo   ^("LICENSE_ACCEPTED_" + ^(.name ^| ascii_upcase^)^) as $pid ^|
>> "!_GML_JQ!" echo   ^($dir + "\\" + .name + "_license.rtf"^) as $rtf ^|
>> "!_GML_JQ!" echo   ^(
>> "!_GML_JQ!" echo     "      <" + bg + "-- License Agreement Dialog: " + $et + " -->\n" +
>> "!_GML_JQ!" echo     "      <Dialog Id='Dlg_License_" + .name + "' Width='370' Height='270' Title='[ProductName] Setup - " + $et + " License'>\n" +
>> "!_GML_JQ!" echo     "        <Control Id='BannerBitmap' Type='Bitmap' X='0' Y='0' Width='370' Height='44' Text='WixUIBannerBmp' />\n" +
>> "!_GML_JQ!" echo     "        <Control Id='BannerLine' Type='Line' X='0' Y='44' Width='370' Height='0' />\n" +
>> "!_GML_JQ!" echo     "        <Control Id='BottomLine' Type='Line' X='0' Y='234' Width='370' Height='0' />\n" +
>> "!_GML_JQ!" echo     "        <Control Id='Title' Type='Text' X='15' Y='6' Width='260' Height='15' Transparent='yes' NoPrefix='yes' Text='" + $et + " License Agreement' />\n" +
>> "!_GML_JQ!" echo     "        <Control Id='Description' Type='Text' X='25' Y='22' Width='260' Height='20' Transparent='yes' NoPrefix='yes' Text='Please review and accept the terms for " + $et + " [" + $es + "].' />\n" +
>> "!_GML_JQ!" echo     "        <Control Id='AgreementText' Type='ScrollableText' X='20' Y='48' Width='330' Height='155' Sunken='yes' TabSkip='no'>\n" +
>> "!_GML_JQ!" echo     "          <Text SourceFile='" + $rtf + "' />\n" +
>> "!_GML_JQ!" echo     "        </Control>\n" +
>> "!_GML_JQ!" echo     "        <Control Id='Chk_Accept_" + .name + "' Type='CheckBox' X='20' Y='210' Width='330' Height='18' Property='" + $pid + "' CheckBoxValue='1' Text='I accept the terms in the " + $et + " [" + $es + "] License Agreement' />\n" +
>> "!_GML_JQ!" echo     "        <Control Id='Back' Type='PushButton' X='180' Y='243' Width='56' Height='17' Text='Back'>\n" +
>> "!_GML_JQ!" echo     "          <Publish Event='EndDialog' Value='Return'>1</Publish>\n" +
>> "!_GML_JQ!" echo     "        </Control>\n" +
>> "!_GML_JQ!" echo     "        <Control Id='Next' Type='PushButton' X='236' Y='243' Width='56' Height='17' Default='yes' Text='I Agree'>\n" +
>> "!_GML_JQ!" echo     "          <Publish Event='EndDialog' Value='Return'><" + bg + "[CDATA[" + $pid + "='1']]></Publish>\n" +
>> "!_GML_JQ!" echo     "          <Condition Action='disable'><" + bg + "[CDATA[" + $pid + "<>'1']]></Condition>\n" +
>> "!_GML_JQ!" echo     "          <Condition Action='enable'><" + bg + "[CDATA[" + $pid + "='1']]></Condition>\n" +
>> "!_GML_JQ!" echo     "        </Control>\n" +
>> "!_GML_JQ!" echo     "        <Control Id='Cancel' Type='PushButton' X='304' Y='243' Width='56' Height='17' Cancel='yes' Text='Cancel'>\n" +
>> "!_GML_JQ!" echo     "          <Publish Event='EndDialog' Value='Exit'>1</Publish>\n" +
>> "!_GML_JQ!" echo     "        </Control>\n" +
>> "!_GML_JQ!" echo     "      </Dialog>"
>> "!_GML_JQ!" echo   ^) ^| q2d
>> "!_GML_JQ!" echo elif $mode == "uiseq" then
>> "!_GML_JQ!" echo   items as $arr ^| range^(0; ^($arr ^| length^)^) as $i ^|
>> "!_GML_JQ!" echo   ^(if $i == 0 then "Dlg_License" else ^("Dlg_License_" + $arr[$i - 1].name^) end^) as $prev ^|
>> "!_GML_JQ!" echo   ^("        <Show Dialog='Dlg_License_" + $arr[$i].name + "' After='" + $prev + "'>NOT Installed</Show>" ^| q2d^)
>> "!_GML_JQ!" echo elif $mode == "exec" then
>> "!_GML_JQ!" echo   ^([34] ^| implode^) as $q ^| ^([40] ^| implode^) as $lp ^| ^([41] ^| implode^) as $rp ^|
>> "!_GML_JQ!" echo   ^([items[] ^| " AND NOT " + $lp + "LICENSE_ACCEPTED_" + ^(.name ^| ascii_upcase^) + "=" + $q + "1" + $q + $rp] ^| join^(""^)^) as $cond ^|
>> "!_GML_JQ!" echo   ^("      <Custom Action='CA_AbortNoLicense' Before='InstallInitialize'><" + bg + "[CDATA[NOT Installed AND NOT " + $lp + "AGREE_ALL_LICENSES='1'" + $rp + " AND NOT " + $lp + "LICENSE_ACCEPTED='1'" ^| q2d^) + $cond + $rp + "]]></Custom>"
>> "!_GML_JQ!" echo elif $mode == "last" then
>> "!_GML_JQ!" echo   items as $arr ^| if ^($arr ^| length^) ^> 0 then ^("Dlg_License_" + $arr[-1].name^) else "Dlg_License" end
>> "!_GML_JQ!" echo else empty end

"!JQ_BIN!" -r --arg mode "props" --arg dir "!_GML_LIC_DIR!" --arg rtfs "!_GML_RTFS!" -f "!_GML_JQ!" "!_GML_MAN!" > "!MULTI_LICENSE_PROPS_FILE!"
"!JQ_BIN!" -r --arg mode "dlgs" --arg dir "!_GML_LIC_DIR!" --arg rtfs "!_GML_RTFS!" -f "!_GML_JQ!" "!_GML_MAN!" > "!MULTI_LICENSE_DLGS_FILE!"
"!JQ_BIN!" -r --arg mode "uiseq" --arg dir "!_GML_LIC_DIR!" --arg rtfs "!_GML_RTFS!" -f "!_GML_JQ!" "!_GML_MAN!" > "!MULTI_LICENSE_UISEQ_FILE!"
"!JQ_BIN!" -r --arg mode "exec" --arg dir "!_GML_LIC_DIR!" --arg rtfs "!_GML_RTFS!" -f "!_GML_JQ!" "!_GML_MAN!" > "!MULTI_LICENSE_EXEC_SEQ_FILE!"
"!JQ_BIN!" -r --arg mode "last" --arg dir "!_GML_LIC_DIR!" --arg rtfs "!_GML_RTFS!" -f "!_GML_JQ!" "!_GML_MAN!" > "!_GML_WORK!\last_license_dlg.txt"
exit /b 0

