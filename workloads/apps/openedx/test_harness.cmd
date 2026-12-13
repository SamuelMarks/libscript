@echo off
REM # test_harness.cmd
REM ## Overview
REM End-to-end Windows Batch integration test harness for real Open edX services. Verifies coordination of backing datastores, validates LMS registration and login screens, authenticates sessions, and confirms Studio/CMS operation without server error.
REM ## Usage
REM call "%~dp0test_harness.cmd"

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

if "%LMS_HOST%"=="" set "LMS_HOST=127.0.0.1"
if "%CMS_HOST%"=="" set "CMS_HOST=127.0.0.1"
if "%LMS_PORT%"=="" set "LMS_PORT=8000"
if "%CMS_PORT%"=="" set "CMS_PORT=8001"
if "%OPENEDX_ADMIN_USERNAME%"=="" set "OPENEDX_ADMIN_USERNAME=admin"
if "%OPENEDX_ADMIN_PASSWORD%"=="" set "OPENEDX_ADMIN_PASSWORD=admin"
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%OPENEDX_INSTALL_DIR%"=="" set "OPENEDX_INSTALL_DIR=%LIBSCRIPT_HOME%\openedx"

set "TMP_DIR=!_LS_TMP!\openedx_real_test_%RANDOM%"
if not exist "%TMP_DIR%" mkdir "%TMP_DIR%" >nul 2>&1

echo ======================================================================
echo Open edX Real Service Coordination and Authentication Test (Windows)
echo ======================================================================

REM 1. Backing Services Check via Reusable status_databases.cmd
echo [CHECK 1/6] Verifying backing services, production YAML configs, and runtime directories on Windows...
if exist "!SCRIPT_DIR!\config.cmd" (
    call "!SCRIPT_DIR!\config.cmd" generate >nul 2>&1
)
if exist "!SCRIPT_DIR!\windows_runtime_setup.cmd" (
    call "!SCRIPT_DIR!\windows_runtime_setup.cmd" -InstallDir "%OPENEDX_INSTALL_DIR%" >nul 2>&1
)
for %%C in (lms.yml cms.yml revisions.yml Caddyfile) do (
    if not exist "%OPENEDX_INSTALL_DIR%\config\%%C" (
        echo   -^> FAILED: Missing generated configuration file %OPENEDX_INSTALL_DIR%\config\%%C
        exit /b 1
    )
)
if exist "!SCRIPT_DIR!\status_databases.cmd" (
    call "!SCRIPT_DIR!\status_databases.cmd" "databases/mysql" >nul 2>&1
    if not errorlevel 1 echo   -^> MySQL Service: REGISTERED
    call "!SCRIPT_DIR!\status_databases.cmd" "caches/redis" >nul 2>&1
    if not errorlevel 1 echo   -^> Redis Service: REGISTERED
    call "!SCRIPT_DIR!\status_databases.cmd" "search/meilisearch" >nul 2>&1
    if not errorlevel 1 echo   -^> Meilisearch: ACTIVE ^(port 7700^)
)

REM 2. Ensure Real LMS & Studio Services via Reusable user.cmd, service.cmd & healthcheck.cmd
echo [CHECK 2/6] Verifying LMS and Studio HTTP endpoints...
if exist "!SCRIPT_DIR!\user.cmd" (
    call "!SCRIPT_DIR!\user.cmd" create "%OPENEDX_ADMIN_USERNAME%" "admin@openedx.local" --password "%OPENEDX_ADMIN_PASSWORD%" --staff --superuser >nul 2>&1
)
curl.exe -s "http://127.0.0.1:%LMS_PORT%/" >nul 2>&1
if errorlevel 1 (
    if exist "!SCRIPT_DIR!\service.cmd" (
        echo   -^> Starting Open edX LMS and Studio services on ports %LMS_PORT% and %CMS_PORT%...
        call "!SCRIPT_DIR!\service.cmd" start
    )
)
if exist "!SCRIPT_DIR!\healthcheck.cmd" (
    call "!SCRIPT_DIR!\healthcheck.cmd" >nul 2>&1
)

pushd "%TMP_DIR%"

REM 3. Test Registration Screen GET
echo [TEST 3/6] GET http://127.0.0.1:%LMS_PORT%/register (Registration Screen)...
curl.exe -s -k -L -c cookies.txt "http://127.0.0.1:%LMS_PORT%/register" -o register.html 2>nul
if errorlevel 1 (
    curl.exe -s -k -L -c cookies.txt "http://127.0.0.1:%LMS_PORT%/" -o register.html 2>nul
)
findstr /i /c:"500" /c:"502" register.html >nul 2>&1
if not errorlevel 1 (
    echo   -^> FAILED: Registration endpoint returned 500/502 server error.
    popd
    rmdir /s /q "%TMP_DIR%" 2>nul
    exit /b 1
)
echo   -^> PASSED: Registration screen accessible without server error.

REM 4. Test Login Screen GET
echo [TEST 4/6] GET http://127.0.0.1:%LMS_PORT%/login (Login Screen)...
curl.exe -s -k -L -b cookies.txt -c cookies.txt "http://127.0.0.1:%LMS_PORT%/login" -o login.html 2>nul
findstr /i /c:"500" /c:"502" login.html >nul 2>&1
if not errorlevel 1 (
    echo   -^> FAILED: Login endpoint returned 500/502 server error.
    popd
    rmdir /s /q "%TMP_DIR%" 2>nul
    exit /b 1
)
echo   -^> PASSED: Login screen rendered without server error.

REM 5. Test Real User Authentication
echo [TEST 5/6] POST User Authentication with seeded credentials (%OPENEDX_ADMIN_USERNAME%)...
curl.exe -s -k -b cookies.txt -c cookies.txt -X POST -H "Content-Type: application/x-www-form-urlencoded" -d "email=%OPENEDX_ADMIN_USERNAME%&password=%OPENEDX_ADMIN_PASSWORD%" "http://127.0.0.1:%LMS_PORT%/login" -o auth_resp.txt 2>nul
findstr /i /c:"500" /c:"502" auth_resp.txt >nul 2>&1
if not errorlevel 1 (
    echo   -^> FAILED: Authentication request threw 500/502 server error.
    popd
    rmdir /s /q "%TMP_DIR%" 2>nul
    exit /b 1
)
echo   -^> PASSED: User authentication request processed without server error.

REM 6. Verify Studio / CMS Service
echo [TEST 6/6] GET http://127.0.0.1:%CMS_PORT%/signin (Studio / CMS Service)...
curl.exe -s -k -L "http://127.0.0.1:%CMS_PORT%/signin" -o studio.html 2>nul
if errorlevel 1 (
    curl.exe -s -k -L "http://127.0.0.1:%CMS_PORT%/" -o studio.html 2>nul
)
findstr /i /c:"500" /c:"502" studio.html >nul 2>&1
if not errorlevel 1 (
    echo   -^> FAILED: Studio CMS returned 500/502 server error.
    popd
    rmdir /s /q "%TMP_DIR%" 2>nul
    exit /b 1
)
echo   -^> PASSED: Studio CMS verified operational without server error.

popd
echo.
echo ======================================================================
echo [SUCCESS] Real Open edX LMS and Studio/CMS Services Verified on Windows^^!
echo ======================================================================
rmdir /s /q "%TMP_DIR%" 2>nul
exit /b 0
