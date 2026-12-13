@echo off
REM # provision_proxy.cmd
REM
REM ## Overview
REM Declarative Reverse Proxy Synthesizer. Generates Nginx, Caddy, Httpd, or IIS configurations
REM to map multi-vHost architectures to underlying WSGI ports, static webroots, MFEs, and WebSockets.
REM
REM ## Usage
REM   call provision_proxy.cmd --proxy <nginx|caddy|httpd|iis> --app-dir <dir> --packaging <path>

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

set "PROXY_TYPE="
set "APP_DIR="
set "PACKAGING_PATH="
call :parse_args %*
goto :run_provision

REM ## parse_args
REM Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" exit /b 0
set "_arg=%~1"
set "_val=%~2"
set "_shifts=1"
if "!_arg!"=="--proxy" (
    set "PROXY_TYPE=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--app-dir" (
    set "APP_DIR=!_val!"
    set "_shifts=2"
) else if "!_arg!"=="--packaging" (
    set "PACKAGING_PATH=!_val!"
    set "_shifts=2"
)
shift
if "!_shifts!"=="2" shift
goto :parse_args

REM ## run_provision
REM Validates arguments and executes the provisioning workflow.
:run_provision
if "%PROXY_TYPE%"=="" ( echo Error: Missing proxy >&2 & exit /b 1 )
if "%APP_DIR%"=="" ( echo Error: Missing app-dir >&2 & exit /b 1 )
if "%PACKAGING_PATH%"=="" ( echo Error: Missing packaging >&2 & exit /b 1 )
if not exist "%PACKAGING_PATH%" ( echo Error: Packaging manifest not found: %PACKAGING_PATH% >&2 & exit /b 1 )

set "CONF_DIR=%APP_DIR%\proxy"
if not exist "%CONF_DIR%" mkdir "%CONF_DIR%"
set "WEBROOT_BASE=%APP_DIR%\webroot"

call :ensure_jq_and_dash

where dash >nul 2>&1
if not errorlevel 1 (
    if defined LIBSCRIPT_ROOT_DIR set "LIBSCRIPT_ROOT_DIR=!LIBSCRIPT_ROOT_DIR:\=/!"
    set "_PP_SH=!SCRIPT_DIR:\=/!/provision_proxy.sh"
    set "_PP_APP="
    if defined APP_DIR set "_PP_APP=!APP_DIR:\=/!"
    set "_PP_PKG="
    if defined PACKAGING_PATH set "_PP_PKG=!PACKAGING_PATH:\=/!"
    set "STACK="
    dash "!_PP_SH!" --proxy "%PROXY_TYPE%" --app-dir "!_PP_APP!" --packaging "!_PP_PKG!"
    exit /b !ERRORLEVEL!
)
where sh >nul 2>&1
if not errorlevel 1 (
    if defined LIBSCRIPT_ROOT_DIR set "LIBSCRIPT_ROOT_DIR=!LIBSCRIPT_ROOT_DIR:\=/!"
    set "_PP_SH=!SCRIPT_DIR:\=/!/provision_proxy.sh"
    set "_PP_APP="
    if defined APP_DIR set "_PP_APP=!APP_DIR:\=/!"
    set "_PP_PKG="
    if defined PACKAGING_PATH set "_PP_PKG=!PACKAGING_PATH:\=/!"
    set "STACK="
    sh "!_PP_SH!" --proxy "%PROXY_TYPE%" --app-dir "!_PP_APP!" --packaging "!_PP_PKG!"
    exit /b !ERRORLEVEL!
)

where jq >nul 2>&1
if not errorlevel 1 (
    call :render_via_jq
    exit /b !ERRORLEVEL!
)

set "PS1_TMP=%CONF_DIR%\_proxy_gen.ps1"

echo $ErrorActionPreference = 'Stop' > "%PS1_TMP%"
echo $proxyType = '%PROXY_TYPE%' >> "%PS1_TMP%"
echo $confDir = '%CONF_DIR%' >> "%PS1_TMP%"
echo $webrootBase = '%WEBROOT_BASE%'.Replace^('\', '/'^) >> "%PS1_TMP%"
echo $packagingPath = '%PACKAGING_PATH%' >> "%PS1_TMP%"
echo if ^(-not ^(Test-Path $packagingPath^)^) { exit 1 } >> "%PS1_TMP%"
echo $manifest = Get-Content -Raw $packagingPath ^| ConvertFrom-Json >> "%PS1_TMP%"
echo if ^($null -eq $manifest.services^) { exit 0 } >> "%PS1_TMP%"
echo. >> "%PS1_TMP%"

REM NGINX
echo if ^($proxyType -eq 'nginx'^) { >> "%PS1_TMP%"
echo   $confFile = Join-Path $confDir 'nginx.conf' >> "%PS1_TMP%"
echo   Set-Content -Path $confFile -Value '# Auto-generated Nginx Config' >> "%PS1_TMP%"
echo   foreach ^($svc in $manifest.services^) { >> "%PS1_TMP%"
echo     $domain = if ^($svc.domain^) { $svc.domain } else { ^"$^($svc.id^).local^" } >> "%PS1_TMP%"
echo     if ^($svc.type -eq 'wsgi' -or $svc.type -eq 'asgi'^) { >> "%PS1_TMP%"
echo       $port = $svc.port_binding >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"server {`n    listen 80;`n    server_name $domain;^" >> "%PS1_TMP%"
echo       if ^($svc.static_paths^) { foreach ^($sp in $svc.static_paths^) { >> "%PS1_TMP%"
echo         Add-Content -Path $confFile -Value ^"    location $^($sp.path^) {`n        alias $^($sp.dir^)/;`n    }^" >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       if ^($svc.mfes^) { foreach ^($mfe in $svc.mfes^) { >> "%PS1_TMP%"
echo         if ^($mfe.port^) { >> "%PS1_TMP%"
echo           Add-Content -Path $confFile -Value ^"    location $^($mfe.path^) {`n        proxy_pass http://127.0.0.1:$^($mfe.port^);`n        proxy_set_header Host `$host;`n    }^" >> "%PS1_TMP%"
echo         } elseif ^($mfe.dir^) { >> "%PS1_TMP%"
echo           Add-Content -Path $confFile -Value ^"    location $^($mfe.path^) {`n        alias $^($mfe.dir^)/;`n        try_files `$uri `$uri/ /index.html;`n    }^" >> "%PS1_TMP%"
echo         } >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       if ^($svc.websockets^) { foreach ^($ws in $svc.websockets^) { >> "%PS1_TMP%"
echo         Add-Content -Path $confFile -Value ^"    location $^($ws.path^) {`n        proxy_pass http://127.0.0.1:$^($ws.port^);`n        proxy_http_version 1.1;`n        proxy_set_header Upgrade `$http_upgrade;`n        proxy_set_header Connection `^"Upgrade`^";`n        proxy_set_header Host `$host;`n    }^" >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"    location / {`n        proxy_pass http://127.0.0.1:$port;`n        proxy_set_header Host `$host;`n        proxy_set_header X-Real-IP `$remote_addr;`n        proxy_set_header X-Forwarded-For `$proxy_add_x_forwarded_for;`n    }`n}^" >> "%PS1_TMP%"
echo     } elseif ^($svc.type -eq 'static'^) { >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"server {`n    listen 80;`n    server_name $domain;`n    root $webrootBase/$^($svc.id^);`n    index index.html;`n    location / {`n        try_files `$uri `$uri/ /index.html;`n    }`n}^" >> "%PS1_TMP%"
echo     } >> "%PS1_TMP%"
echo   } >> "%PS1_TMP%"
echo } >> "%PS1_TMP%"

REM CADDY
echo elseif ^($proxyType -eq 'caddy'^) { >> "%PS1_TMP%"
echo   $confFile = Join-Path $confDir 'Caddyfile' >> "%PS1_TMP%"
echo   Set-Content -Path $confFile -Value '# Auto-generated Caddyfile' >> "%PS1_TMP%"
echo   foreach ^($svc in $manifest.services^) { >> "%PS1_TMP%"
echo     $domain = if ^($svc.domain^) { $svc.domain } else { ^"$^($svc.id^).local^" } >> "%PS1_TMP%"
echo     if ^($svc.type -eq 'wsgi' -or $svc.type -eq 'asgi'^) { >> "%PS1_TMP%"
echo       $port = $svc.port_binding >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"$domain {^" >> "%PS1_TMP%"
echo       if ^($svc.static_paths^) { foreach ^($sp in $svc.static_paths^) { >> "%PS1_TMP%"
echo         Add-Content -Path $confFile -Value ^"    handle_path $^($sp.path^)* {`n        root * $^($sp.dir^)`n        file_server`n    }^" >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       if ^($svc.mfes^) { foreach ^($mfe in $svc.mfes^) { >> "%PS1_TMP%"
echo         if ^($mfe.port^) { >> "%PS1_TMP%"
echo           Add-Content -Path $confFile -Value ^"    handle_path $^($mfe.path^)* {`n        reverse_proxy 127.0.0.1:$^($mfe.port^)`n    }^" >> "%PS1_TMP%"
echo         } elseif ^($mfe.dir^) { >> "%PS1_TMP%"
echo           Add-Content -Path $confFile -Value ^"    handle_path $^($mfe.path^)* {`n        root * $^($mfe.dir^)`n        file_server`n        try_files {path} {path}/ /index.html`n    }^" >> "%PS1_TMP%"
echo         } >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       if ^($svc.websockets^) { foreach ^($ws in $svc.websockets^) { >> "%PS1_TMP%"
echo         Add-Content -Path $confFile -Value ^"    handle $^($ws.path^)* {`n        reverse_proxy 127.0.0.1:$^($ws.port^)`n    }^" >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"    reverse_proxy 127.0.0.1:$port`n}^" >> "%PS1_TMP%"
echo     } elseif ^($svc.type -eq 'static'^) { >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"$domain {`n    root * $webrootBase/$^($svc.id^)`n    file_server`n    try_files {path} {path}/ /index.html`n}^" >> "%PS1_TMP%"
echo     } >> "%PS1_TMP%"
echo   } >> "%PS1_TMP%"
echo } >> "%PS1_TMP%"

REM HTTPD
echo elseif ^($proxyType -eq 'httpd' -or $proxyType -eq 'apache2'^) { >> "%PS1_TMP%"
echo   $confFile = Join-Path $confDir 'httpd-vhosts.conf' >> "%PS1_TMP%"
echo   Set-Content -Path $confFile -Value '# Auto-generated Httpd Config' >> "%PS1_TMP%"
echo   foreach ^($svc in $manifest.services^) { >> "%PS1_TMP%"
echo     $domain = if ^($svc.domain^) { $svc.domain } else { ^"$^($svc.id^).local^" } >> "%PS1_TMP%"
echo     if ^($svc.type -eq 'wsgi' -or $svc.type -eq 'asgi'^) { >> "%PS1_TMP%"
echo       $port = $svc.port_binding >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"^<VirtualHost *:80^>`n    ServerName $domain^" >> "%PS1_TMP%"
echo       if ^($svc.static_paths^) { foreach ^($sp in $svc.static_paths^) { >> "%PS1_TMP%"
echo         Add-Content -Path $confFile -Value ^"    Alias $^($sp.path^) `^"$^($sp.dir^)/`^"^" >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       if ^($svc.mfes^) { foreach ^($mfe in $svc.mfes^) { >> "%PS1_TMP%"
echo         if ^($mfe.port^) { >> "%PS1_TMP%"
echo           Add-Content -Path $confFile -Value ^"    ProxyPass $^($mfe.path^) http://127.0.0.1:$^($mfe.port^)$^($mfe.path^)`n    ProxyPassReverse $^($mfe.path^) http://127.0.0.1:$^($mfe.port^)$^($mfe.path^)^" >> "%PS1_TMP%"
echo         } elseif ^($mfe.dir^) { >> "%PS1_TMP%"
echo           Add-Content -Path $confFile -Value ^"    Alias $^($mfe.path^) `^"$^($mfe.dir^)/`^"^" >> "%PS1_TMP%"
echo         } >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       if ^($svc.websockets^) { foreach ^($ws in $svc.websockets^) { >> "%PS1_TMP%"
echo         Add-Content -Path $confFile -Value ^"    ProxyPass $^($ws.path^) ws://127.0.0.1:$^($ws.port^)$^($ws.path^)`n    ProxyPassReverse $^($ws.path^) ws://127.0.0.1:$^($ws.port^)$^($ws.path^)^" >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"    ProxyPass / http://127.0.0.1:$port/`n    ProxyPassReverse / http://127.0.0.1:$port/`n^</VirtualHost^>^" >> "%PS1_TMP%"
echo     } elseif ^($svc.type -eq 'static'^) { >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"^<VirtualHost *:80^>`n    ServerName $domain`n    DocumentRoot `^"$webrootBase/$^($svc.id^)`^"`n^</VirtualHost^>^" >> "%PS1_TMP%"
echo     } >> "%PS1_TMP%"
echo   } >> "%PS1_TMP%"
echo } >> "%PS1_TMP%"

REM IIS
echo elseif ^($proxyType -eq 'iis'^) { >> "%PS1_TMP%"
echo   $confFile = Join-Path $confDir 'Web.config' >> "%PS1_TMP%"
echo   Set-Content -Path $confFile -Value ^"^<?xml version=`^"1.0`^" encoding=`^"UTF-8`^"?^>^<configuration^>^<system.webServer^>^<rewrite^>^<rules^>^" >> "%PS1_TMP%"
echo   foreach ^($svc in $manifest.services^) { >> "%PS1_TMP%"
echo     $domain = if ^($svc.domain^) { $svc.domain } else { ^"$^($svc.id^).local^" } >> "%PS1_TMP%"
echo     if ^($svc.type -eq 'wsgi' -or $svc.type -eq 'asgi'^) { >> "%PS1_TMP%"
echo       $port = $svc.port_binding >> "%PS1_TMP%"
echo       if ^($svc.websockets^) { foreach ^($ws in $svc.websockets^) { >> "%PS1_TMP%"
echo         $pmatch = $^($ws.path^).TrimStart^('/'^) >> "%PS1_TMP%"
echo         Add-Content -Path $confFile -Value ^"        ^<rule name=`^"ReverseProxyWebSocket_$^($svc.id^)_$^($ws.port^)`^" stopProcessing=`^"true`^"^>^<match url=`^"^^$pmatch^(.*^)`^" /^>^<conditions^>^<add input=`^"{HTTP_HOST}`^" pattern=`^"^^$domain$`^" /^>^</conditions^>^<action type=`^"Rewrite`^" url=`^"ws://127.0.0.1:$^($ws.port^)$^($ws.path^){R:1}`^" /^>^</rule^>^" >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       if ^($svc.mfes^) { foreach ^($mfe in $svc.mfes^) { >> "%PS1_TMP%"
echo         if ^($mfe.port^) { >> "%PS1_TMP%"
echo           $pmatch = $^($mfe.path^).TrimStart^('/'^) >> "%PS1_TMP%"
echo           Add-Content -Path $confFile -Value ^"        ^<rule name=`^"ReverseProxyMFE_$^($svc.id^)_$^($mfe.port^)`^" stopProcessing=`^"true`^"^>^<match url=`^"^^$pmatch^(.*^)`^" /^>^<conditions^>^<add input=`^"{HTTP_HOST}`^" pattern=`^"^^$domain$`^" /^>^</conditions^>^<action type=`^"Rewrite`^" url=`^"http://127.0.0.1:$^($mfe.port^)$^($mfe.path^){R:1}`^" /^>^</rule^>^" >> "%PS1_TMP%"
echo         } >> "%PS1_TMP%"
echo       } } >> "%PS1_TMP%"
echo       Add-Content -Path $confFile -Value ^"        ^<rule name=`^"ReverseProxyInbound_$^($svc.id^)`^" stopProcessing=`^"true`^"^>^<match url=`^"^(.*^)`^" /^>^<conditions^>^<add input=`^"{HTTP_HOST}`^" pattern=`^"^^$domain$`^" /^>^</conditions^>^<action type=`^"Rewrite`^" url=`^"http://127.0.0.1:$port/{R:1}`^" /^>^</rule^>^" >> "%PS1_TMP%"
echo     } >> "%PS1_TMP%"
echo   } >> "%PS1_TMP%"
echo   Add-Content -Path $confFile -Value ^"^</rules^>^</rewrite^>^</system.webServer^>^</configuration^>^" >> "%PS1_TMP%"
echo } >> "%PS1_TMP%"
echo else { Write-Error `^"Unsupported proxy type $proxyType`^"; exit 1 } >> "%PS1_TMP%"

where powershell >nul 2>&1
if errorlevel 1 (
    del /f /q "%PS1_TMP%" >nul 2>&1
    echo [ERROR] Neither dash/sh, jq, nor PowerShell found for provision_proxy.cmd. >&2
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1_TMP%"
set "PS1_EXIT=%ERRORLEVEL%"
del "%PS1_TMP%"
exit /b !PS1_EXIT!

REM ## ensure_jq_and_dash
REM Loads LibScript's isolated jq and dash environments onto PATH when available.
:ensure_jq_and_dash
set "_PP_LS_HOME=%LIBSCRIPT_HOME%"
if "!_PP_LS_HOME!"=="" set "_PP_LS_HOME=%USERPROFILE%\.libscript"
if exist "!_PP_LS_HOME!\bin" set "PATH=!_PP_LS_HOME!\bin;!PATH!"
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
    set "_PP_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    set "STACK=!_PP_SAVED_ST!"
)
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\dash\env.cmd" (
    set "_PP_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\dash\env.cmd" >nul 2>&1
    set "STACK=!_PP_SAVED_ST!"
)
exit /b 0

REM ## render_via_jq
REM Synthesizes nginx, caddy, httpd/apache2, or iis reverse-proxy configurations using pure jq without PowerShell.
:render_via_jq
set "_PP_WEB="
if defined WEBROOT_BASE set "_PP_WEB=!WEBROOT_BASE:\=/!"
set "_PP_JQ=%CONF_DIR%\_proxy_gen.jq"
set "_PP_OUT="
if /I "%PROXY_TYPE%"=="nginx" set "_PP_OUT=%CONF_DIR%\nginx.conf"
if /I "%PROXY_TYPE%"=="caddy" set "_PP_OUT=%CONF_DIR%\Caddyfile"
if /I "%PROXY_TYPE%"=="httpd" set "_PP_OUT=%CONF_DIR%\httpd-vhosts.conf"
if /I "%PROXY_TYPE%"=="apache2" set "_PP_OUT=%CONF_DIR%\httpd-vhosts.conf"
if /I "%PROXY_TYPE%"=="iis" set "_PP_OUT=%CONF_DIR%\Web.config"
if "!_PP_OUT!"=="" (
    echo Error: Unsupported proxy type %PROXY_TYPE% >&2
    exit /b 1
)
> "!_PP_JQ!" echo def dom($s): ($s.domain // "\($s.id).local");
>> "!_PP_JQ!" echo if $pt == "nginx" then
>> "!_PP_JQ!" echo   "# Auto-generated Nginx Config",
>> "!_PP_JQ!" echo   (.services[]? ^| dom(.) as $d ^| if .type == "wsgi" or .type == "asgi" then
>> "!_PP_JQ!" echo     "server {\n    listen 80;\n    server_name \($d);",
>> "!_PP_JQ!" echo     (.static_paths[]? ^| "    location \(.path) {\n        alias \(.dir)/;\n    }"),
>> "!_PP_JQ!" echo     (.mfes[]? ^| if .port then "    location \(.path) {\n        proxy_pass http://127.0.0.1:\(.port);\n        proxy_set_header Host $host;\n    }" elif .dir then "    location \(.path) {\n        alias \(.dir)/;\n        try_files $uri $uri/ /index.html;\n    }" else empty end),
>> "!_PP_JQ!" echo     (.websockets[]? ^| "    location \(.path) {\n        proxy_pass http://127.0.0.1:\(.port);\n        proxy_http_version 1.1;\n        proxy_set_header Upgrade $http_upgrade;\n        proxy_set_header Connection \u0022Upgrade\u0022;\n        proxy_set_header Host $host;\n    }"),
>> "!_PP_JQ!" echo     "    location / {\n        proxy_pass http://127.0.0.1:\(.port_binding);\n        proxy_set_header Host $host;\n        proxy_set_header X-Real-IP $remote_addr;\n        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;\n    }\n}"
>> "!_PP_JQ!" echo   elif .type == "static" then "server {\n    listen 80;\n    server_name \($d);\n    root \($wb)/\(.id);\n    index index.html;\n    location / {\n        try_files $uri $uri/ /index.html;\n    }\n}" else empty end)
>> "!_PP_JQ!" echo elif $pt == "caddy" then
>> "!_PP_JQ!" echo   "# Auto-generated Caddyfile",
>> "!_PP_JQ!" echo   (.services[]? ^| dom(.) as $d ^| if .type == "wsgi" or .type == "asgi" then
>> "!_PP_JQ!" echo     "\($d) {",
>> "!_PP_JQ!" echo     (.static_paths[]? ^| "    handle_path \(.path)* {\n        root * \(.dir)\n        file_server\n    }"),
>> "!_PP_JQ!" echo     (.mfes[]? ^| if .port then "    handle_path \(.path)* {\n        reverse_proxy 127.0.0.1:\(.port)\n    }" elif .dir then "    handle_path \(.path)* {\n        root * \(.dir)\n        file_server\n        try_files {path} {path}/ /index.html\n    }" else empty end),
>> "!_PP_JQ!" echo     (.websockets[]? ^| "    handle \(.path)* {\n        reverse_proxy 127.0.0.1:\(.port)\n    }"),
>> "!_PP_JQ!" echo     "    reverse_proxy 127.0.0.1:\(.port_binding)\n}"
>> "!_PP_JQ!" echo   elif .type == "static" then "\($d) {\n    root * \($wb)/\(.id)\n    file_server\n    try_files {path} {path}/ /index.html\n}" else empty end)
>> "!_PP_JQ!" echo elif ($pt == "httpd" or $pt == "apache2") then
>> "!_PP_JQ!" echo   "# Auto-generated Httpd Config",
>> "!_PP_JQ!" echo   (.services[]? ^| dom(.) as $d ^| if .type == "wsgi" or .type == "asgi" then
>> "!_PP_JQ!" echo     "\u003cVirtualHost *:80\u003e\n    ServerName \($d)",
>> "!_PP_JQ!" echo     (.static_paths[]? ^| "    Alias \(.path) \u0022\(.dir)/\u0022"),
>> "!_PP_JQ!" echo     (.mfes[]? ^| if .port then "    ProxyPass \(.path) http://127.0.0.1:\(.port)\(.path)\n    ProxyPassReverse \(.path) http://127.0.0.1:\(.port)\(.path)" elif .dir then "    Alias \(.path) \u0022\(.dir)/\u0022" else empty end),
>> "!_PP_JQ!" echo     (.websockets[]? ^| "    ProxyPass \(.path) ws://127.0.0.1:\(.port)\(.path)\n    ProxyPassReverse \(.path) ws://127.0.0.1:\(.port)\(.path)"),
>> "!_PP_JQ!" echo     "    ProxyPass / http://127.0.0.1:\(.port_binding)/\n    ProxyPassReverse / http://127.0.0.1:\(.port_binding)/\n\u003c/VirtualHost\u003e"
>> "!_PP_JQ!" echo   elif .type == "static" then "\u003cVirtualHost *:80\u003e\n    ServerName \($d)\n    DocumentRoot \u0022\($wb)/\(.id)\u0022\n\u003c/VirtualHost\u003e" else empty end)
>> "!_PP_JQ!" echo elif $pt == "iis" then
>> "!_PP_JQ!" echo   "\($lt)?xml version=\u00221.0\u0022 encoding=\u0022UTF-8\u0022?\($gt)\($lt)configuration\($gt)\($lt)system.webServer\($gt)\($lt)rewrite\($gt)\($lt)rules\($gt)",
>> "!_PP_JQ!" echo   (.services[]? ^| select(.type == "wsgi" or .type == "asgi") ^| . as $s ^| dom($s) as $d ^|
>> "!_PP_JQ!" echo     ($s.websockets[]? ^| (.path ^| ltrimstr("/")) as $pm ^| "        \($lt)rule name=\u0022ReverseProxyWebSocket_\($s.id)_\(.port)\u0022 stopProcessing=\u0022true\u0022\($gt)\($lt)match url=\u0022\u005E\($pm)(.*)\u0022 /\($gt)\($lt)conditions\($gt)\($lt)add input=\u0022{HTTP_HOST}\u0022 pattern=\u0022\u005E\($d)$\u0022 /\($gt)\($lt)/conditions\($gt)\($lt)action type=\u0022Rewrite\u0022 url=\u0022ws://127.0.0.1:\(.port)\(.path){R:1}\u0022 /\($gt)\($lt)/rule\($gt)"),
>> "!_PP_JQ!" echo     ($s.mfes[]? ^| select(.port) ^| (.path ^| ltrimstr("/")) as $pm ^| "        \($lt)rule name=\u0022ReverseProxyMFE_\($s.id)_\(.port)\u0022 stopProcessing=\u0022true\u0022\($gt)\($lt)match url=\u0022\u005E\($pm)(.*)\u0022 /\($gt)\($lt)conditions\($gt)\($lt)add input=\u0022{HTTP_HOST}\u0022 pattern=\u0022\u005E\($d)$\u0022 /\($gt)\($lt)/conditions\($gt)\($lt)action type=\u0022Rewrite\u0022 url=\u0022http://127.0.0.1:\(.port)\(.path){R:1}\u0022 /\($gt)\($lt)/rule\($gt)"),
>> "!_PP_JQ!" echo     "        \($lt)rule name=\u0022ReverseProxyInbound_\($s.id)\u0022 stopProcessing=\u0022true\u0022\($gt)\($lt)match url=\u0022(.*)\u0022 /\($gt)\($lt)conditions\($gt)\($lt)add input=\u0022{HTTP_HOST}\u0022 pattern=\u0022\u005E\($d)$\u0022 /\($gt)\($lt)/conditions\($gt)\($lt)action type=\u0022Rewrite\u0022 url=\u0022http://127.0.0.1:\($s.port_binding)/{R:1}\u0022 /\($gt)\($lt)/rule\($gt)"),
>> "!_PP_JQ!" echo   "\($lt)/rules\($gt)\($lt)/rewrite\($gt)\($lt)/system.webServer\($gt)\($lt)/configuration\($gt)"
>> "!_PP_JQ!" echo else empty end
jq -r --arg pt "%PROXY_TYPE%" --arg wb "!_PP_WEB!" --arg lt "<" --arg gt ">" -f "!_PP_JQ!" "%PACKAGING_PATH%" > "!_PP_OUT!"
set "_PP_RC=!ERRORLEVEL!"
del /f /q "!_PP_JQ!" >nul 2>&1
exit /b !_PP_RC!
