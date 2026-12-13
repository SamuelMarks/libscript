@echo off
REM # merge_location_into_server.cmd
REM ## Overview
REM Idempotently merges an Nginx location block snippet into a matching server block on Windows without PowerShell.
REM ## Usage
REM merge_location_into_server.cmd <EXISTING_CONFIG> <NEW_LOCATION_BLOCK> <TARGET_SERVER_NAME> [TARGET_LISTEN_REGEX]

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
if "%~1"=="" (call :usage_err & exit /b !errorlevel!)
if "%~2"=="" (call :usage_err & exit /b !errorlevel!)
if "%~3"=="" (call :usage_err & exit /b !errorlevel!)
goto :run_merge

REM ## show_help
REM Prints usage syntax for merge_location_into_server.cmd.
:show_help
echo Usage: %~nx0 ^<EXISTING_CONFIG^> ^<NEW_LOCATION_BLOCK^> ^<TARGET_SERVER_NAME^> [TARGET_LISTEN_REGEX]
exit /b 0

REM ## usage_err
REM Prints usage error and exits with status 1.
:usage_err
echo Usage: %~nx0 ^<EXISTING_CONFIG^> ^<NEW_LOCATION_BLOCK^> ^<TARGET_SERVER_NAME^> [TARGET_LISTEN_REGEX] 1>&2
exit /b 1

REM ## run_merge
REM Executes token-aware Nginx location block merging via gawk/awk or dash/sh before PowerShell fallback.
:run_merge
set "EXISTING_CONFIG=%~1"
set "NEW_LOCATION_BLOCK=%~2"
set "TARGET_SERVER_NAME=%~3"
set "TARGET_LISTEN_REGEX=443.*ssl"
if not "%~4"=="" set "TARGET_LISTEN_REGEX=%~4"

if not exist "!EXISTING_CONFIG!" (
    echo Error: Existing config file "!EXISTING_CONFIG!" not found. 1>&2
    exit /b 1
)

if defined LIBSCRIPT_HOME (
    if exist "!LIBSCRIPT_HOME!\bin" set "PATH=!LIBSCRIPT_HOME!\bin;!PATH!"
) else if exist "%USERPROFILE%\.libscript\bin" (
    set "PATH=%USERPROFILE%\.libscript\bin;!PATH!"
)
set "_NGX_AWK="
where gawk >nul 2>&1
if not errorlevel 1 set "_NGX_AWK=gawk"
if "!_NGX_AWK!"=="" (
    where awk >nul 2>&1
    if not errorlevel 1 set "_NGX_AWK=awk"
)

if not "!_NGX_AWK!"=="" (
    set "_TMP_NEW="
    set "_LOC_FILE=!NEW_LOCATION_BLOCK!"
    if not exist "!_LOC_FILE!" (
        set "_TMP_NEW=!_LS_TMP!\ngx_loc_!RANDOM!.conf"
        > "!_TMP_NEW!" echo.!NEW_LOCATION_BLOCK!
        set "_LOC_FILE=!_TMP_NEW!"
    )
    set "_AWK_EXT=!_LS_TMP!\ngx_merge_!RANDOM!.awk"
    set "_TMP_OUT=!_LS_TMP!\ngx_out_!RANDOM!.conf"
    "!_NGX_AWK!" "/^cat << 'AWKEOF'/{flag=1;next} /^AWKEOF$/{flag=0} flag{print}" "!SCRIPT_DIR!\merge_location_into_server.sh" > "!_AWK_EXT!"
    "!_NGX_AWK!" -f "!_AWK_EXT!" "!_LOC_FILE!" "!EXISTING_CONFIG!" > "!_TMP_OUT!"
    set "_MERGE_RC=!ERRORLEVEL!"
    del /f /q "!_AWK_EXT!" 2>nul
    if not "!_TMP_NEW!"=="" del /f /q "!_TMP_NEW!" 2>nul
    if "!_MERGE_RC!"=="0" (
        copy /y "!_TMP_OUT!" "!EXISTING_CONFIG!" >nul
        del /f /q "!_TMP_OUT!" 2>nul
        exit /b 0
    )
    del /f /q "!_TMP_OUT!" 2>nul
    exit /b !_MERGE_RC!
)

powershell -NoProfile -ExecutionPolicy Bypass -Command "& { . '!SCRIPT_DIR!\merge_location_into_server.ps1'; Merge-LocationIntoServer -ExistingConfig '%~1' -NewLocationBlock '%~2' -TargetServerName '%TARGET_SERVER_NAME%' -TargetListenRegex '%TARGET_LISTEN_REGEX%' }"
exit /b %ERRORLEVEL%
