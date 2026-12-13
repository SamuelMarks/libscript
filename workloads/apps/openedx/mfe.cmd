@echo off
REM # mfe.cmd
REM ## Overview
REM Micro-Frontend (MFE) build, configuration, and delivery pipeline for Open edX on Windows. Manages learning, authn, account, and course-authoring MFEs.
REM ## Usage
REM call mfe.cmd build <mfe_name> [--version <version>] call mfe.cmd deploy <mfe_name> [--dest <path>] call mfe.cmd list call mfe.cmd help ## Exit Codes 0 - Success 1 - Error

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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="


if "!OPENEDX_INSTALL_DIR!"=="" (
    if exist "%ProgramData%\OpenEdX\install_dir.txt" (
        set /p OPENEDX_INSTALL_DIR=<"%ProgramData%\OpenEdX\install_dir.txt"
    ) else if defined LIBSCRIPT_HOME (
        set "OPENEDX_INSTALL_DIR=%LIBSCRIPT_HOME%\openedx"
    ) else (
        set "OPENEDX_INSTALL_DIR=%USERPROFILE%\.libscript\openedx"
    )
)
if defined OPENEDX_INSTALL_DIR (
    if "!OPENEDX_INSTALL_DIR:~-1!"==" " set "OPENEDX_INSTALL_DIR=!OPENEDX_INSTALL_DIR:~0,-1!"
    if defined OPENEDX_INSTALL_DIR if "!OPENEDX_INSTALL_DIR:~-1!"=="\" set "OPENEDX_INSTALL_DIR=!OPENEDX_INSTALL_DIR:~0,-1!"
)

set "MFE_ROOT_DIR=!OPENEDX_INSTALL_DIR!\mfes"
set "MFE_DIST_DIR=!OPENEDX_INSTALL_DIR!\mfe_dist"
if not exist "!MFE_ROOT_DIR!" mkdir "!MFE_ROOT_DIR!"
if not exist "!MFE_DIST_DIR!" mkdir "!MFE_DIST_DIR!"

set "MFE_HELPER=!SCRIPT_DIR!\mfe_helper.cmd"

set "CMD=%~1"
if "!CMD!"=="" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "!CMD!"=="-h" (call :show_help & exit /b !errorlevel!)

if /I "!CMD!"=="build" (call :do_build %* & exit /b !errorlevel!)
if /I "!CMD!"=="deploy" (call :do_deploy %* & exit /b !errorlevel!)
if /I "!CMD!"=="list" (call :do_list & exit /b !errorlevel!)

echo [ERROR] Unknown mfe command: !CMD! >&2
call :show_help
exit /b !errorlevel!

REM ## do_build
REM Builds an Open edX Micro-Frontend asset bundle.
:do_build
shift
set "MFE_NAME=%~1"
if "%MFE_NAME%"=="" (
    echo [ERROR] MFE name required. >&2
    exit /b 1
)
shift
set "VERSION=master"
if "%~1"=="--version" (
    set "VERSION=%~2"
    shift
    shift
)

echo [INFO] Building MFE '%MFE_NAME%'...
call "%MFE_HELPER%" build "%MFE_ROOT_DIR%" "%MFE_NAME%" "%VERSION%"
exit /b %errorlevel%

REM ## do_deploy
REM Deploys an Open edX Micro-Frontend bundle to the web distribution directory.
:do_deploy
shift
set "MFE_NAME=%~1"
if "%MFE_NAME%"=="" (
    echo [ERROR] MFE name required. >&2
    exit /b 1
)
shift
set "DEST_PATH="
if "%~1"=="--dest" (
    set "DEST_PATH=%~2"
    shift
    shift
)

echo [INFO] Deploying MFE '%MFE_NAME%'...
call "%MFE_HELPER%" deploy "%MFE_ROOT_DIR%" "%MFE_DIST_DIR%" "%MFE_NAME%" "%DEST_PATH%"
exit /b %errorlevel%

REM ## do_list
REM Lists configured Micro-Frontends and their build/deployment status.
:do_list
echo ============================================================
call "%MFE_HELPER%" list "%MFE_ROOT_DIR%"
echo ============================================================
exit /b 0

REM ## show_help
REM Displays MFE CLI command usage.
:show_help
echo Open edX Micro-Frontend (MFE) Pipeline CLI (Windows)
echo.
echo Usage:
echo   call mfe.cmd build ^<mfe_name^> [--version ^<version^>]
echo   call mfe.cmd deploy ^<mfe_name^> [--dest ^<path^>]
echo   call mfe.cmd list
echo   call mfe.cmd help
exit /b 0
