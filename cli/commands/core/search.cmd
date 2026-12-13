@echo off
REM # search.cmd
REM
REM ## Overview
REM Provides search functionality to query available packages or configurations.
REM
REM ## Usage
REM Execute this script with search terms to find relevant resources.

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

set "query=%~1"
if /i "!query!"=="search" set "query=%~2"
if "!query!"=="" (
    echo Error: please provide a search query.
    exit /b 1
)

set "_HAS_JQ=0"
where jq >nul 2>&1
if not errorlevel 1 set "_HAS_JQ=1"
if "!_HAS_JQ!"=="0" (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
        where jq >nul 2>&1
        if not errorlevel 1 set "_HAS_JQ=1"
    )
)

echo Searching for '!query!'...
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1
set "_SEARCH_JQF=!_LS_TMP!\ls_search_!RANDOM!_!RANDOM!.jq"
set "_SEARCH_TXT=!_LS_TMP!\ls_search_!RANDOM!_!RANDOM!.txt"
>"!_SEARCH_JQF!" echo def aliases: [ .properties[]? ^| select^(.version_aliases^) ^| .version_aliases[] ] ^| unique ^| join^(", "^); if .description then ^(if ^(aliases ^| length ^> 0^) then .description + " [version aliases: " + aliases + "]" else .description end^) else empty end
for /f "delims=" %%f in ('dir /s /b /a:-d "!LIBSCRIPT_ROOT_DIR!\cli.cmd" 2^>nul') do (
    set "dir_path=%%~dpf"
    set "dir_path=!dir_path:~0,-1!"
    if /i not "!dir_path!"=="!LIBSCRIPT_ROOT_DIR!" (
        set "rel_dir=!dir_path!"
        for %%R in ("!LIBSCRIPT_ROOT_DIR!\") do set "rel_dir=!dir_path:%%~R=!"
        set "_chk=\!rel_dir!\"
        set "_skip=0"
        if not "!_chk:\tmp\=!"=="!_chk!" set "_skip=1"
        if not "!_chk:\.=!"=="!_chk!" set "_skip=1"
        if "!_skip!"=="0" (
            set "schema_file="
            if exist "!dir_path!\vars.schema.json" set "schema_file=!dir_path!\vars.schema.json"
            if "!schema_file!"=="" if exist "!dir_path!\topology.json" set "schema_file=!dir_path!\topology.json"
            if "!schema_file!"=="" if exist "!dir_path!\payload.json" set "schema_file=!dir_path!\payload.json"
            if not "!schema_file!"=="" (
                set "rel_disp=!rel_dir:\=/!"
                set "desc="
                if "!_HAS_JQ!"=="1" (
                    for /f "usebackq delims=" %%D in (`jq -r -f "!_SEARCH_JQF!" "!schema_file!" 2^>nul`) do set "desc=%%D"
                )
                set "match_found=0"
                >"!_SEARCH_TXT!" echo.!rel_disp!
                if not "!desc!"=="" >>"!_SEARCH_TXT!" echo.!desc!
                findstr /i /c:"!query!" "!_SEARCH_TXT!" >nul 2>&1
                if not errorlevel 1 set "match_found=1"
                if "!match_found!"=="1" (
                    if not "!desc!"=="" (
                        echo   !rel_disp! - !desc!
                    ) else (
                        echo.  !rel_disp!
                    )
                )
            )
        )
    )
)
del /f /q "!_SEARCH_JQF!" "!_SEARCH_TXT!" >nul 2>&1
exit /b 0

