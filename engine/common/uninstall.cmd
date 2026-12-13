@echo off
REM # uninstall.cmd
REM ## Overview
REM Serves as the primary Windows generic uninstall script for components. It processes arguments like `--purge-data`, stops and deletes associated Windows services, and aggressively removes component installation and data directories.
REM ## Usage
REM Call this script to trigger the full uninstallation and cleanup process on Windows.

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!PACKAGE_NAME!"=="" set "PACKAGE_NAME="

echo Running generic uninstaller for %PACKAGE_NAME%

set "PURGE_DATA=0"
goto :parse_args
REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
set "_UN_NEXT=:after_parse"
if not "%~1"=="" (
    if /i "%~1"=="--purge-data" set "PURGE_DATA=1"
    shift
    set "_UN_NEXT=:parse_args"
)
goto !_UN_NEXT!
REM ## after_parse
REM Validates parsed command-line options and dispatches execution.
:after_parse

if "!PURGE_DATA!"=="1" (
    echo [WARN] Purging data directories for %PACKAGE_NAME%...
    if exist "!LIBSCRIPT_ROOT_DIR!\data\%PACKAGE_NAME%" (
        rmdir /s /q "!LIBSCRIPT_ROOT_DIR!\data\%PACKAGE_NAME%"
    )
    REM Try to read DATA_DIR from schema defaults or env if possible
    set "pkg_upper=!PACKAGE_NAME!"
    for %%A in (
        "a=A" "b=B" "c=C" "d=D" "e=E" "f=F" "g=G" "h=H" "i=I"
        "j=J" "k=K" "l=L" "m=M" "n=N" "o=O" "p=P" "q=Q" "r=R"
        "s=S" "t=T" "u=U" "v=V" "w=W" "x=X" "y=Y" "z=Z" "-=_"
    ) do set "pkg_upper=!pkg_upper:%%~A!"
    
    REM Nuke service
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service_install.cmd" uninstall "libscript_!PACKAGE_NAME!" >nul 2>&1
) else (
    echo [INFO] Keeping data directory intact.
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" stop "libscript_!PACKAGE_NAME!" >nul 2>&1
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" disable "libscript_!PACKAGE_NAME!" >nul 2>&1
)

if exist "!LIBSCRIPT_ROOT_DIR!\installed\%PACKAGE_NAME%" (
    rmdir /s /q "!LIBSCRIPT_ROOT_DIR!\installed\%PACKAGE_NAME%"
)
echo Uninstalled %PACKAGE_NAME%.
exit /b 0
