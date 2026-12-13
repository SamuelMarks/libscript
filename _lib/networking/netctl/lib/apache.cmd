@echo off
REM # apache.cmd
REM ## Overview
REM Network control library module for apache on Windows. Supports SPA FallbackResource and WebSocket RewriteEngine rules.
REM ## Usage
REM This script provides internal functions and should not be executed directly.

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

if "%NETCTL_STATE_FILE%"=="" set NETCTL_STATE_FILE=.netctl.json

if not exist "%NETCTL_STATE_FILE%" (
    echo Error: State file '%NETCTL_STATE_FILE%' not found. >&2
    exit /b 1
)

for /f "delims=" %%i in ('jq -r ".listen[]" "%NETCTL_STATE_FILE%"') do (
    echo Listen %%i
)
echo.

set FIRST_PORT=
for /f "delims=" %%i in ('jq -r --arg p80 "80" ".listen[0] // $p80" "%NETCTL_STATE_FILE%"') do (
    set FIRST_PORT=%%i
)

echo ^<VirtualHost *:%FIRST_PORT%^>

for /f "usebackq tokens=1,2,3,4 delims=|" %%a in (`jq -r --arg sep "|" --arg emp "" ".routes | to_entries[] | (.key + $sep + (.value.type // $emp) + $sep + (.value.target // $emp) + $sep + (.value.pattern // $emp))" "%NETCTL_STATE_FILE%"`) do (
    if "%%b"=="static" (
        echo     Alias "%%a" "%%c"
        echo     ^<Directory "%%c"^>
        echo         Require all granted
        echo     ^</Directory^>
    ) else if "%%b"=="spa" (
        echo     Alias "%%a" "%%c"
        echo     ^<Directory "%%c"^>
        echo         Require all granted
        echo         FallbackResource /index.html
        echo     ^</Directory^>
    ) else if "%%b"=="proxy" (
        echo     ProxyPass "%%a" "%%c"
        echo     ProxyPassReverse "%%a" "%%c"
    ) else if "%%b"=="ws" (
        set "ws_t=%%c"
        set "ws_t=!ws_t:http://=ws://!"
        set "ws_t=!ws_t:https://=wss://!"
        echo     RewriteEngine On
        echo     RewriteCond %%{HTTP:Upgrade} websocket [NC]
        echo     RewriteCond %%{HTTP:Connection} upgrade [NC]
        echo     RewriteRule "^%%a(.*)$" "!ws_t!$1" [P,L]
        echo     ProxyPass "%%a" "%%c"
        echo     ProxyPassReverse "%%a" "%%c"
    ) else if "%%b"=="rewrite" (
        echo     RewriteEngine On
        echo     RewriteRule "^%%a(.*)$" "%%d" [L]
    )
)

echo ^</VirtualHost^>
exit /b 0
