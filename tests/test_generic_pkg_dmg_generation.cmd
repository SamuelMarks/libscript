@echo off
REM # test_generic_pkg_dmg_generation.cmd
REM ## Overview
REM Verification test suite on Windows for declarative macOS `Distribution.xml`, `ChoiceChangesXML`,
REM and `.dmg` layout synthesis across Open edX, WordPress, Drupal, Nextcloud, Gitea, and `suite_orchestrator`.
REM ## Usage
REM tests\test_generic_pkg_dmg_generation.cmd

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
set "TMP_DIR=!LIBSCRIPT_ROOT_DIR!\tests_tmp\pkg_dmg_gen_test_%RANDOM%"
if not exist "!TMP_DIR!" mkdir "!TMP_DIR!"

echo ==^> Running Declarative macOS .pkg ^& .dmg Manifest Synthesis Tests on Windows...

call :verify_stack "openedx" "!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx" "Open edX"
if errorlevel 1 exit /b 1
call :verify_stack "wordpress" "!LIBSCRIPT_ROOT_DIR!\workloads\apps\wordpress" "WordPress"
if errorlevel 1 exit /b 1
call :verify_stack "drupal" "!LIBSCRIPT_ROOT_DIR!\workloads\apps\drupal" "Drupal"
if errorlevel 1 exit /b 1
call :verify_stack "nextcloud" "!LIBSCRIPT_ROOT_DIR!\workloads\apps\nextcloud" "Nextcloud"
if errorlevel 1 exit /b 1
call :verify_stack "gitea" "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\specs\gitea.packaging.json" "Gitea"
if errorlevel 1 exit /b 1

(
    echo {
    echo   "name": "enterprise-suite",
    echo   "title": "Enterprise Suite Orchestrator",
    echo   "version": "2.0.0",
    echo   "topology": "suite_orchestrator",
    echo   "directories": {
    echo     "app_default": "[ProgramFiles64Folder]\\EnterpriseSuite",
    echo     "data_default": "[CommonAppDataFolder]\\EnterpriseSuite\\data"
    echo   },
    echo   "chained_packages": [
    echo     {"id": "mysql", "component": "mysql", "install_condition": "NOT PROP_DB_TYPE"}
    echo   ]
    echo }
) > "!TMP_DIR!\mock_orchestrator.json"

call :verify_stack "orchestrator" "!TMP_DIR!\mock_orchestrator.json" "Enterprise Suite Orchestrator"
if errorlevel 1 exit /b 1

rmdir /s /q "!TMP_DIR!" >nul 2>&1
echo [SUCCESS] All Declarative macOS .pkg ^& .dmg Synthesis Tests Passed on Windows^^!
exit /b 0

REM ## verify_stack
REM Generates Distribution.xml, ChoiceChangesXML, and DMG layout files for a target stack and validates tokens.
:verify_stack
set "_SLUG=%~1"
set "_TARGET=%~2"
set "_TITLE=%~3"
set "_SDIR=!TMP_DIR!\!_SLUG!"
if not exist "!_SDIR!" mkdir "!_SDIR!"
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\template_pkg.cmd" "!_TARGET!" --out-xml "!_SDIR!\Distribution.xml" --choices-xml "!_SDIR!\choices.xml" --stage-dir "!_SDIR!" >nul
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\synthesis\macos\template_dmg.cmd" "!_TARGET!" --stage-dir "!_SDIR!\dmg_meta" --dmg-layout pkg-suite >nul
if errorlevel 1 exit /b 1
findstr /I /C:"!_TITLE!" "!_SDIR!\Distribution.xml" >nul || ( echo [FAIL] !_SLUG! missing !_TITLE! & exit /b 1 )
findstr /I /C:"choices-outline" "!_SDIR!\Distribution.xml" >nul || ( echo [FAIL] !_SLUG! missing choices-outline & exit /b 1 )
findstr /I /C:"ProgramFiles64Folder" "!_SDIR!\Distribution.xml" >nul && ( echo [FAIL] !_SLUG! unnormalized ProgramFiles64Folder & exit /b 1 )
if not exist "!_SDIR!\choices.xml" ( echo [FAIL] !_SLUG! missing choices.xml & exit /b 1 )
exit /b 0
