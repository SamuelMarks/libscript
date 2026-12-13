@echo off
REM # state.cmd
REM ## Overview
REM Network control library module for state.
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

if /i "%~1"=="init" (call :init %* & exit /b !errorlevel!)
if /i "%~1"=="domain" (call :domain %* & exit /b !errorlevel!)
if /i "%~1"=="tls" (call :netctl_set_tls %* & exit /b !errorlevel!)
if /i "%~1"=="cert-store-dir" (call :netctl_set_cert_store_dir %* & exit /b !errorlevel!)
if /i "%~1"=="cert_store_dir" (call :netctl_set_cert_store_dir %* & exit /b !errorlevel!)
if /i "%~1"=="acme-webroot" (call :netctl_set_acme_webroot %* & exit /b !errorlevel!)
if /i "%~1"=="acme_webroot" (call :netctl_set_acme_webroot %* & exit /b !errorlevel!)
if /i "%~1"=="proxy-connect-timeout" (call :netctl_set_proxy_connect_timeout %* & exit /b !errorlevel!)
if /i "%~1"=="proxy_connect_timeout" (call :netctl_set_proxy_connect_timeout %* & exit /b !errorlevel!)
if /i "%~1"=="proxy-send-timeout" (call :netctl_set_proxy_send_timeout %* & exit /b !errorlevel!)
if /i "%~1"=="proxy_send_timeout" (call :netctl_set_proxy_send_timeout %* & exit /b !errorlevel!)
if /i "%~1"=="proxy-read-timeout" (call :netctl_set_proxy_read_timeout %* & exit /b !errorlevel!)
if /i "%~1"=="proxy_read_timeout" (call :netctl_set_proxy_read_timeout %* & exit /b !errorlevel!)
if /i "%~1"=="proxy-buffering" (call :netctl_set_proxy_buffering %* & exit /b !errorlevel!)
if /i "%~1"=="proxy_buffering" (call :netctl_set_proxy_buffering %* & exit /b !errorlevel!)
if /i "%~1"=="listen" (call :listen %* & exit /b !errorlevel!)
if /i "%~1"=="static" (call :static %* & exit /b !errorlevel!)
if /i "%~1"=="spa" (call :spa %* & exit /b !errorlevel!)
if /i "%~1"=="proxy" (call :proxy %* & exit /b !errorlevel!)
if /i "%~1"=="ws" (call :ws %* & exit /b !errorlevel!)
if /i "%~1"=="rewrite" (call :rewrite %* & exit /b !errorlevel!)
exit /b 1

REM ## init
REM Initializes default environment variables and module state.
:init
if not exist "%NETCTL_STATE_FILE%" (
    echo {"domain":"_","listen":[],"tls":"","cert_store_dir":"","acme_webroot":"","routes":{}} > "%NETCTL_STATE_FILE%"
) else (
    for %%I in ("%NETCTL_STATE_FILE%") do if "%%~zI" equ "0" (
        echo {"domain":"_","listen":[],"tls":"","cert_store_dir":"","acme_webroot":"","routes":{}} > "%NETCTL_STATE_FILE%"
    )
)
exit /b 0

REM ## domain
REM Sets the server_name / domain in the state file.
:domain
call :init
jq --arg d "%~2" ".domain = $d" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## netctl_set_tls
REM Sets the TLS provider mode in the state file.
:netctl_set_tls
call :init
jq --arg t "%~2" ".tls = $t" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## netctl_set_cert_store_dir
REM Sets the persistent read-only certificate store directory in the state file.
:netctl_set_cert_store_dir
call :init
jq --arg c "%~2" ".cert_store_dir = $c" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## netctl_set_acme_webroot
REM Sets the ACME HTTP-01 challenge webroot directory in the state file.
:netctl_set_acme_webroot
call :init
jq --arg w "%~2" ".acme_webroot = $w" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## netctl_set_proxy_connect_timeout
REM Sets the upstream proxy connect timeout in the state file.
:netctl_set_proxy_connect_timeout
call :init
jq --arg t "%~2" ".proxy_connect_timeout = $t" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## netctl_set_proxy_send_timeout
REM Sets the upstream proxy send timeout in the state file.
:netctl_set_proxy_send_timeout
call :init
jq --arg t "%~2" ".proxy_send_timeout = $t" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## netctl_set_proxy_read_timeout
REM Sets the upstream proxy read timeout in the state file.
:netctl_set_proxy_read_timeout
call :init
jq --arg t "%~2" ".proxy_read_timeout = $t" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## netctl_set_proxy_buffering
REM Sets the upstream proxy buffering mode in the state file.
:netctl_set_proxy_buffering
call :init
jq --arg b "%~2" ".proxy_buffering = $b" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## listen
REM Records a port listen directive in the netctl state file.
:listen
call :init
jq --arg p "%~2" ".listen += [$p] | .listen |= unique" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## static
REM Records a static file serving route in the netctl state file.
:static
call :init
jq --arg p "%~2" --arg ty "static" --arg t "%~3" ".routes[$p] = {type: $ty, target: $t}" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## spa
REM Registers a Single-Page Application (SPA) static route with index.html fallback.
:spa
call :init
jq --arg p "%~2" --arg ty "spa" --arg t "%~3" ".routes[$p] = {type: $ty, target: $t}" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## proxy
REM Records a reverse-proxy route mapping in the netctl state file.
:proxy
call :init
jq --arg p "%~2" --arg ty "proxy" --arg t "%~3" ".routes[$p] = {type: $ty, target: $t}" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## ws
REM Registers a WebSocket reverse proxy route with Upgrade headers.
:ws
call :init
set "ws_target=%~3"
set "ws_target=!ws_target:ws://=http://!"
set "ws_target=!ws_target:wss://=https://!"
jq --arg p "%~2" --arg ty "ws" --arg t "!ws_target!" ".routes[$p] = {type: $ty, target: $t}" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0

REM ## rewrite
REM Records a URL rewrite rule in the netctl state file.
:rewrite
call :init
jq --arg p "%~2" --arg ty "rewrite" --arg pt "%~3" ".routes[$p] = {type: $ty, pattern: $pt}" "%NETCTL_STATE_FILE%" > "%NETCTL_STATE_FILE%.tmp"
move /Y "%NETCTL_STATE_FILE%.tmp" "%NETCTL_STATE_FILE%" >nul || exit /b 1
exit /b 0
