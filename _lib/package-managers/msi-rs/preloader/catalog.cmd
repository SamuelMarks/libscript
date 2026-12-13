@echo off
REM # catalog.cmd
REM
REM ## Overview
REM Dynamic LibScript Component Catalog Engine on Windows scanning _lib/*/*/manifest.json for JSON and table output.
REM
REM ## Usage
REM _lib\package-managers\msi-rs\preloader\catalog.cmd [--json] [--search <term>] [--category <name>] [--clean-base]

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

set "MODE=table"
set "SEARCH_TERM="
set "FILTER_CAT="
call :parse_args %*
if errorlevel 2 exit /b 0
if errorlevel 1 exit /b 1
call :run_catalog
exit /b !errorlevel!

REM ## parse_args
REM Parses command-line options for catalog output mode and filters.
:parse_args
if "%~1"=="" exit /b 0
if /i "%~1"=="--help" (call :show_help & exit /b 2)
if /i "%~1"=="-h" (call :show_help & exit /b 2)
if /i "%~1"=="/?" (call :show_help & exit /b 2)
if /i "%~1"=="-?" (call :show_help & exit /b 2)
if /i "%~1"=="--clean-base" (
    echo []
    exit /b 2
)
set "_CAT_SHIFT=1"
if /i "%~1"=="--json" (
    set "MODE=json"
    set "_CAT_SHIFT=1"
) else if /i "%~1"=="--search" (
    set "SEARCH_TERM=%~2"
    set "_CAT_SHIFT=2"
) else if /i "%~1"=="--category" (
    set "FILTER_CAT=%~2"
    set "_CAT_SHIFT=2"
)
if "!_CAT_SHIFT!"=="2" (
    shift
    shift
) else (
    shift
)
goto :parse_args

REM ## show_help
REM Displays usage instructions and supported query options.
:show_help
echo Usage: %~nx0 [OPTIONS]
echo Scans and displays the dynamic LibScript component catalog.
echo.
echo Options:
echo   --json                 Output full component catalog in JSON format.
echo   --search ^<term^>        Filter components matching search keyword.
echo   --category ^<name^>      Filter components within specified category.
echo   --clean-base           Specify zero components ^(install clean base OS only^).
echo   --help, -h, /?, -?     Show this help message.
exit /b 0

REM ## run_catalog
REM Scans all _lib/*/*/manifest.json files and renders JSON or formatted table rows.
:run_catalog
set "REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
if /i "!MODE!"=="json" (
    echo [
    set "FIRST_ITEM=1"
) else (
    echo COMPONENT            CATEGORY           DESCRIPTION
    echo -------------------- ------------------ ----------------------------------------
)

for /d %%C in ("!REPO_ROOT!\_lib\*") do (
    set "_CAT_NAME=%%~nxC"
    if /i not "!_CAT_NAME!"=="_common" (
        if "!FILTER_CAT!"=="" (
            call :scan_category "%%~fC" "!_CAT_NAME!"
        ) else if /i "!FILTER_CAT!"=="!_CAT_NAME!" (
            call :scan_category "%%~fC" "!_CAT_NAME!"
        )
    )
)

if /i "!MODE!"=="json" (
    echo ]
)
exit /b 0

REM ## scan_category
REM Iterates component subdirectories within a single _lib category directory.
:scan_category
set "_SC_DIR=%~1"
set "_SC_CAT=%~2"
for /d %%M in ("!_SC_DIR!\*") do (
    if exist "%%~fM\manifest.json" (
        call :emit_manifest "%%~fM\manifest.json" "%%~nxM" "!_SC_CAT!"
    )
)
exit /b 0

REM ## emit_manifest
REM Extracts name, title, and description from a component manifest.json and prints matching records.
:emit_manifest
set "_EM_FILE=%~1"
set "_EM_NAME=%~2"
set "_EM_CAT=%~3"
set "_EM_DESC=!_EM_NAME!"
for /f "tokens=1,* delims=:" %%A in ('findstr /I "description" "!_EM_FILE!" 2^>nul') do (
    for %%K in (%%A) do (
        if /i "%%~K"=="description" (
            for /f "tokens=1 delims=," %%Q in ("%%~B") do set "_EM_DESC=%%~Q"
        )
    )
)
if not "!SEARCH_TERM!"=="" (
    call :match_search "!_EM_NAME! !_EM_CAT! !_EM_DESC!" "!SEARCH_TERM!"
    if errorlevel 1 exit /b 0
)
if /i "!MODE!"=="json" (
    if "!FIRST_ITEM!"=="0" (
        echo   ,{"name": "!_EM_NAME!", "category": "!_EM_CAT!", "title": "!_EM_NAME!", "description": "!_EM_DESC!"}
    ) else (
        echo   {"name": "!_EM_NAME!", "category": "!_EM_CAT!", "title": "!_EM_NAME!", "description": "!_EM_DESC!"}
        set "FIRST_ITEM=0"
    )
) else (
    echo !_EM_NAME!   !_EM_CAT!   !_EM_DESC!
)
exit /b 0

REM ## match_search
REM Returns 0 if %~2 matches case-insensitively inside %~1.
:match_search
echo %~1| findstr /I /C:"%~2" >nul 2>&1
exit /b !ERRORLEVEL!
