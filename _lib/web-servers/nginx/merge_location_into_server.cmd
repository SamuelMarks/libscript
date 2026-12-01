@echo off
:: # merge_location_into_server.cmd
:: ## Overview
:: Idempotently merges an Nginx location block snippet into a matching server block on Windows without PowerShell.
:: ## Usage
:: merge_location_into_server.cmd <EXISTING_CONFIG> <NEW_LOCATION_BLOCK> <TARGET_SERVER_NAME> [TARGET_LISTEN_REGEX]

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

if /I "%~1"=="--help" goto :show_help
if /I "%~1"=="-h" goto :show_help
if /I "%~1"=="/?" goto :show_help
if /I "%~1"=="-?" goto :show_help
if "%~1"=="" goto :usage_err
if "%~2"=="" goto :usage_err
if "%~3"=="" goto :usage_err
goto :run_merge

:: ## show_help
:: Prints usage syntax for merge_location_into_server.cmd.
:show_help
echo Usage: %~nx0 ^<EXISTING_CONFIG^> ^<NEW_LOCATION_BLOCK^> ^<TARGET_SERVER_NAME^> [TARGET_LISTEN_REGEX]
exit /b 0

:: ## usage_err
:: Prints usage error and exits with status 1.
:usage_err
echo Usage: %~nx0 ^<EXISTING_CONFIG^> ^<NEW_LOCATION_BLOCK^> ^<TARGET_SERVER_NAME^> [TARGET_LISTEN_REGEX] 1>&2
exit /b 1

:: ## run_merge
:: Executes token-aware Nginx location block merging via gawk/awk or dash/sh before PowerShell fallback.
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
        set "_TMP_NEW=%TEMP%\ngx_loc_!RANDOM!.conf"
        > "!_TMP_NEW!" echo.!NEW_LOCATION_BLOCK!
        set "_LOC_FILE=!_TMP_NEW!"
    )
    set "_AWK_EXT=%TEMP%\ngx_merge_!RANDOM!.awk"
    set "_TMP_OUT=%TEMP%\ngx_out_!RANDOM!.conf"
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

powershell -NoProfile -ExecutionPolicy Bypass -Command "& { . '!SCRIPT_DIR!\merge_location_into_server.ps1'; Merge-LocationIntoServer -ExistingConfig '%~1' -NewLocationBlock '%~2' -TargetServerName '%~3' -TargetListenRegex '%TARGET_LISTEN_REGEX%' }"
exit /b %ERRORLEVEL%
