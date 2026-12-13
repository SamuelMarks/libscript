@echo off
REM # ch4_jumpbox_to_targets.cmd
REM ## Overview
REM Automates Ch4 of Kubernetes the Hard Way.
REM ## Usage
REM Executes the steps for Ch4.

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "DIR=!SCRIPT_DIR!"

call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends openssl

set "CA_CONF=%DIR%\kubernetes-the-hard-way\ca.conf"
if not exist "%CA_CONF%" (
  echo Error: %CA_CONF% not found
  exit /b 1
)

set "MACHINES_TXT=%DIR%\kubernetes-the-hard-way\machines.txt"
if not exist "%MACHINES_TXT%" (
  echo Error: %MACHINES_TXT% not found
  exit /b 1
)

if "%LIBSCRIPT_DATA_DIR%"=="" set "LIBSCRIPT_DATA_DIR=!_LS_TMP!\libscript_data"
if not exist "%LIBSCRIPT_DATA_DIR%" mkdir "%LIBSCRIPT_DATA_DIR%"

set NODES=
for /f "tokens=3" %%a in ('type "%MACHINES_TXT%" ^| findstr "node-"') do (
  set NODES=!NODES! %%a
)
if "!NODES!"=="" set NODES=node-0 node-1
for %%i in (%NODES%) do (
  findstr /b /e /c:"[%%i]" "%CA_CONF%" >nul 2>&1
  if errorlevel 1 (
    (
      echo.
      echo [%%i]
      echo distinguished_name = %%i_distinguished_name
      echo prompt             = no
      echo req_extensions     = %%i_req_extensions
      echo.
      echo [%%i_req_extensions]
      echo basicConstraints     = CA:FALSE
      echo extendedKeyUsage     = clientAuth, serverAuth
      echo keyUsage             = critical, digitalSignature, keyEncipherment
      echo nsCertType           = client
      echo nsComment            = "%%i Certificate"
      echo subjectAltName       = DNS:%%i, IP:127.0.0.1
      echo subjectKeyIdentifier = hash
      echo.
      echo [%%i_distinguished_name]
      echo CN = system:node:%%i
      echo O  = system:nodes
      echo C  = US
      echo ST = Washington
      echo L  = Seattle
    ) > "%CA_CONF%.tmp"
    type "%CA_CONF%.tmp" >> "%CA_CONF%"
    del /f /q "%CA_CONF%.tmp" >nul 2>&1
  )
)

if not exist "%LIBSCRIPT_DATA_DIR%\ca.key" (
  openssl genrsa -out "%LIBSCRIPT_DATA_DIR%\ca.key" 4096
  openssl req -x509 -new -sha512 -noenc -key "%LIBSCRIPT_DATA_DIR%\ca.key" -days 3653 -config "%CA_CONF%" -out "%LIBSCRIPT_DATA_DIR%\ca.crt"
)

set CERTS=%NODES% admin kube-proxy kube-scheduler kube-controller-manager kube-api-server service-accounts
for %%i in (%CERTS%) do (
  if not exist "%LIBSCRIPT_DATA_DIR%\%%i.key" (
    openssl genrsa -out "%LIBSCRIPT_DATA_DIR%\%%i.key" 4096
    openssl req -new -key "%LIBSCRIPT_DATA_DIR%\%%i.key" -sha256 -config "%CA_CONF%" -section "%%i" -out "%LIBSCRIPT_DATA_DIR%\%%i.csr"
    openssl x509 -req -days 3653 -in "%LIBSCRIPT_DATA_DIR%\%%i.csr" -copy_extensions copyall -sha256 -CA "%LIBSCRIPT_DATA_DIR%\ca.crt" -CAkey "%LIBSCRIPT_DATA_DIR%\ca.key" -CAcreateserial -out "%LIBSCRIPT_DATA_DIR%\%%i.crt"
  )
)

for %%f in (ca.key ca.crt kube-api-server.key kube-api-server.crt service-accounts.key service-accounts.crt) do (
  set "STACK="
  call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%LIBSCRIPT_DATA_DIR%\%%f" "root@server" "~/"
)

for %%i in (%NODES%) do (
  for %%f in (ca.crt %%i.key %%i.crt) do (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" :libscript_scp_to_remote "%LIBSCRIPT_DATA_DIR%\%%f" "root@%%i" "~/"
  )
)
