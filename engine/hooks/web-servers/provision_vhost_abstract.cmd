@echo off
REM # provision_vhost_abstract.cmd
REM ## Overview
REM Provisions a reverse proxy virtual host (Nginx or Apache httpd). Windows Batch equivalent of provision_vhost_abstract.sh Includes idempotent interpolation using block markers and tests.
REM ## Usage
REM provision_vhost_abstract.cmd --app-id <id> --server-name <domain> [--proxy-engine <nginx|apache2>] [--listen-port <port>] [--target <url>] [--doc-root <path>] --conf-file <path>

setlocal EnableDelayedExpansion
set "THIS_DIR=%~dp0"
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

set "APP_ID="
set "SERVER_NAME="
set "PROXY_ENGINE=nginx"
set "LISTEN_PORT=80"
set "TARGET="
set "DOC_ROOT="
set "CONF_FILE="
call :parse_args %*
if errorlevel 1 exit /b !ERRORLEVEL!
call :validate_args
if errorlevel 1 exit /b !ERRORLEVEL!
goto :interpolate_block

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_arg=%~1"
set "_val=%~2"
if /I "!_arg!"=="--app-id" (
    set "APP_ID=!_val!"
) else if /I "!_arg!"=="--server-name" (
    set "SERVER_NAME=!_val!"
) else if /I "!_arg!"=="--proxy-engine" (
    set "PROXY_ENGINE=!_val!"
) else if /I "!_arg!"=="--listen-port" (
    set "LISTEN_PORT=!_val!"
) else if /I "!_arg!"=="--target" (
    set "TARGET=!_val!"
) else if /I "!_arg!"=="--doc-root" (
    set "DOC_ROOT=!_val!"
) else if /I "!_arg!"=="--conf-file" (
    set "CONF_FILE=!_val!"
) else (
    echo [ERROR] Unknown argument: !_arg! >&2
    exit /b 1
)
shift
shift
goto :parse_args

REM ## validate_args
REM Validates required command-line arguments and configuration parameters.
:validate_args
if "%APP_ID%"=="" (
    echo [ERROR] --app-id is required >&2
    exit /b 1
)
if "%SERVER_NAME%"=="" (
    echo [ERROR] --server-name is required >&2
    exit /b 1
)
if "%CONF_FILE%"=="" (
    echo [ERROR] --conf-file is required >&2
    exit /b 1
)
exit /b 0

REM ## generate_nginx_block
REM Generates an Nginx server configuration block from an abstract vhost descriptor.
:generate_nginx_block
(
    echo # BEGIN libscript-managed: %APP_ID%
    echo server {
    echo     listen %LISTEN_PORT%;
    echo     server_name %SERVER_NAME%;
    if not "%DOC_ROOT%"=="" (
        echo     root %DOC_ROOT%;
        echo     index index.html index.php;
    )
    if not "%TARGET%"=="" (
        echo     location / {
        echo         proxy_pass http://%TARGET%;
        echo         proxy_set_header Host $host;
        echo         proxy_set_header X-Real-IP $remote_addr;
        echo     }
    )
    echo }
    echo # END libscript-managed: %APP_ID%
) > "%NEW_BLOCK_FILE%"
exit /b 0

REM ## generate_apache2_block
REM Generates an Apache httpd VirtualHost configuration block from an abstract vhost descriptor.
:generate_apache2_block
(
    echo # BEGIN libscript-managed: %APP_ID%
    echo ^<VirtualHost *:%LISTEN_PORT%^>
    echo     ServerName %SERVER_NAME%
    if not "%DOC_ROOT%"=="" (
        echo     DocumentRoot "%DOC_ROOT%"
    )
    if not "%TARGET%"=="" (
        echo     ProxyPreserveHost On
        echo     ProxyPass / http://%TARGET%/
        echo     ProxyPassReverse / http://%TARGET%/
    )
    echo ^</VirtualHost^>
    echo # END libscript-managed: %APP_ID%
) > "%NEW_BLOCK_FILE%"
exit /b 0

REM ## interpolate_block
REM Substitutes template placeholders in a virtual host block with concrete runtime values.
:interpolate_block
set "NEW_BLOCK_FILE=%THIS_DIR%.tmp_block_%APP_ID%"
set "BACKUP_FILE=%CONF_FILE%.bak"
set "AWK_SCRIPT=%THIS_DIR%.tmp_awk_%APP_ID%.awk"

if /I "%PROXY_ENGINE%"=="nginx" (
    call :generate_nginx_block
) else if /I "%PROXY_ENGINE%"=="apache2" (
    call :generate_apache2_block
) else (
    echo [ERROR] Unsupported proxy engine: %PROXY_ENGINE% >&2
    exit /b 1
)

if not exist "%CONF_FILE%" (
    for %%F in ("%CONF_FILE%") do if not exist "%%~dpF" mkdir "%%~dpF"
    copy /y "%NEW_BLOCK_FILE%" "%CONF_FILE%" >nul
) else (
    copy /y "%CONF_FILE%" "%BACKUP_FILE%" >nul
    
    REM Generates the AWK script file to avoid complex Windows escaping
    (
        echo BEGIN {
        echo   begin_marker = "# BEGIN libscript-managed: " "%APP_ID%"
        echo   end_marker = "# END libscript-managed: " "%APP_ID%"
        echo   in_block = 0
        echo   replaced = 0
        echo }
        echo $0 == begin_marker {
        echo   in_block = 1
        echo   while ^(^(getline line ^< "%NEW_BLOCK_FILE%"^) ^> 0^) {
        echo     print line
        echo   }
        echo   close^("%NEW_BLOCK_FILE%"^)
        echo   replaced = 1
        echo   next
        echo }
        echo $0 == end_marker {
        echo   in_block = 0
        echo   next
        echo }
        echo ^^!in_block {
        echo   print $0
        echo }
        echo END {
        echo   if ^(^^!replaced^) {
        echo     print ""
        echo     while ^(^(getline line ^< "%NEW_BLOCK_FILE%"^) ^> 0^) {
        echo       print line
        echo     }
        echo     close^("%NEW_BLOCK_FILE%"^)
        echo   }
        echo }
    ) > "%AWK_SCRIPT%"

    REM Use AWK expected to be present in libscript msi-rs build environments
    awk -f "%AWK_SCRIPT%" "%BACKUP_FILE%" > "%CONF_FILE%"
    del /f /q "%AWK_SCRIPT%"
)
del /f /q "%NEW_BLOCK_FILE%"
goto test_and_reload

REM ## test_and_reload
REM Validates the web server configuration syntax and reloads the daemon or rolls back on error.
:test_and_reload
set "TEST_CMD="

if /I "%PROXY_ENGINE%"=="nginx" (
    set "TEST_CMD=nginx.exe -t"
) else if /I "%PROXY_ENGINE%"=="apache2" (
    set "TEST_CMD=httpd.exe -t"
)

echo [INFO] Testing %PROXY_ENGINE% configuration...
!TEST_CMD!
if "%ERRORLEVEL%" EQU "0" (
    echo [INFO] Syntax OK. Reloading...
    set "STACK="
    if /I "%PROXY_ENGINE%"=="nginx" (
        nginx.exe -s reload
    ) else if /I "%PROXY_ENGINE%"=="apache2" (
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\service.cmd" reload Apache2.4
    )
    if exist "%BACKUP_FILE%" del /f /q "%BACKUP_FILE%"
    echo [PASS] Interpolation successful.
) else (
    echo [ERROR] Syntax test failed. Rolling back changes. >&2
    if exist "%BACKUP_FILE%" (
        move /y "%BACKUP_FILE%" "%CONF_FILE%" >nul || exit /b 1
    ) else (
        del /f /q "%CONF_FILE%"
    )
    exit /b 1
)

endlocal
exit /b 0
