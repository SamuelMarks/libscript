@echo off
REM # azure.cmd
REM
REM ## Overview
REM Synthesizes an Azure Marketplace Managed Application bundle (`mainTemplate.json`,
REM `createUiDefinition.json`, `viewDefinition.json`, `partner-center-offer.json`) on Windows.
REM
REM ## Usage
REM azure.cmd <offer.json> --out-dir=<dir> [--stage-only] [--dry-run]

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

set "OFFER_FILE="
set "OUT_DIR="
call :parse_args %*
goto :args_done

REM ## parse_args
REM Parses CLI flags for azure.cmd.
:parse_args
if "%~1"=="" exit /b 0
set "_a=%~1"
if /i "!_a:~0,10!"=="--out-dir=" (
    set "OUT_DIR=!_a:~10!"
) else (
    if /i not "!_a!"=="--stage-only" if /i not "!_a!"=="--dry-run" (
        if "!OFFER_FILE!"=="" set "OFFER_FILE=!_a!"
    )
)
shift
goto :parse_args

REM ## args_done
REM Generates ARM Managed Application files and Partner Center offer descriptor.
:args_done
if not exist "!OFFER_FILE!" ( echo [ERROR] Valid offer.json required >&2 & exit /b 1 )
for /f "usebackq delims=" %%I in (`jq -r ".offer_id" "!OFFER_FILE!"`) do set "OFFER_ID=%%I"
if "!OUT_DIR!"=="" set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\build\infrastructure\marketplace\!OFFER_ID!\azure"
if not exist "!OUT_DIR!\pkg" mkdir "!OUT_DIR!\pkg"

jq --arg sk "$schema" --arg sv "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#" --arg cv "1.0.0.0" "{($sk):$sv,contentVersion:$cv,resources:[]}" "!OFFER_FILE!" > "!OUT_DIR!\pkg\mainTemplate.json"
jq --arg h "Microsoft.Azure.CreateUIDef" --arg v "0.1.2-preview" "{handler:$h,version:$v}" "!OFFER_FILE!" > "!OUT_DIR!\pkg\createUiDefinition.json"
echo {"contentVersion":"0.0.0.1","views":[]}> "!OUT_DIR!\pkg\viewDefinition.json"
jq --arg rt "AzureApplication" "{resourceType:$rt,id:.offer_id,version:.version}" "!OFFER_FILE!" > "!OUT_DIR!\partner-center-offer.json"
echo [OK] Azure Marketplace Managed Application bundle synthesized at !OUT_DIR!
exit /b 0
