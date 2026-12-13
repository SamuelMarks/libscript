@echo off
REM # build_component_msi.cmd
REM ## Overview
REM Builds a standalone Windows Installer (.msi) package for an individual LibScript dependency. Supports lightweight online installer and air-gapped offline installer with pre-bundled dependencies.
REM ## Usage
REM call synthesis\msi\build_component_msi.cmd --component <name> [--version <ver>] [--variant <online|offline|all>] [--help]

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

set "COMPONENT="
set "VERSION="
set "VARIANT=all"
set "OUT_FILE="
set "OUT_DIR=!LIBSCRIPT_ROOT_DIR!\dist\msi"
set "OFFLINE_SOURCE=!LIBSCRIPT_ROOT_DIR!\cache"
set "HYDRATE=0"
if not defined LIBSCRIPT_TARGET_ARCH set "LIBSCRIPT_TARGET_ARCH=x64"
set "TARGET_ARCH=%LIBSCRIPT_TARGET_ARCH%"
set "_SHOW_HELP=0"
call :parse_args %*
if "!_SHOW_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :parse_done

REM ## parse_args
REM Parses command-line arguments and populates component MSI build variables.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--component" (
    set "COMPONENT=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--version" (
    set "VERSION=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--variant" (
    set "VARIANT=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--online" (
    set "VARIANT=online"
) else if /i "!_A!"=="--offline" (
    set "VARIANT=offline"
) else if /i "!_A!"=="--out" (
    set "OUT_FILE=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--out-dir" (
    set "OUT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--offline-source" (
    set "OFFLINE_SOURCE=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--hydrate" (
    set "HYDRATE=1"
) else if /i "!_A!"=="--arch" (
    set "TARGET_ARCH=%~2"
    set "_SHIFT=2"
) else if /i "!_A!"=="--branch" (
    set "_SHIFT=2"
) else if /i "!_A!"=="--help" (
    set "_SHOW_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_SHOW_HELP=1"
    exit /b 0
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo LibScript Standalone Component MSI Builder
echo.
echo Usage:
echo   call synthesis\msi\build_component_msi.cmd [OPTIONS]
echo.
echo Options:
echo   --component ^<name^>       Component identifier (mysql, redis, mongodb, python, nodejs, meilisearch)
echo   --version ^<ver^>          Release version (defaults to version from offline_bundle.json)
echo   --variant ^<var^>          Installer variant (online, offline, or all; default: all)
echo   --online                 Build lightweight online installer
echo   --offline                Build air-gapped offline installer with embedded payload
echo   --out ^<name^>             Output file base name or path
echo   --out-dir ^<dir^>          Output directory (default: dist\msi)
echo   --offline-source ^<dir^>   Offline cache directory containing binary archives (default: cache)
echo   --hydrate                Force hydration of offline cache before building
echo   --branch ^<name^>          Branch or tag ref (optional)
echo   --help, -h               Show this help text
exit /b 0

REM ## parse_done
REM Prepares configuration defaults and triggers requested variant builds.
:parse_done
if "%COMPONENT%"=="" (
    echo [ERROR] --component is mandatory. >&2
    exit /b 1
)

set "BUNDLE_JSON=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\offline_bundle.json"
if "%VERSION%"=="" if exist "%BUNDLE_JSON%" (
    call :resolve_jq_bin
    if not "!JQ_BIN!"=="" (
        if /i "%COMPONENT%"=="mysql" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".databases.mysql.version // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "VERSION=%%A"
        if /i "%COMPONENT%"=="redis" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".databases.redis.version // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "VERSION=%%A"
        if /i "%COMPONENT%"=="mongodb" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".databases.mongodb.version // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "VERSION=%%A"
        if /i "%COMPONENT%"=="python" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".runtimes.python.version // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "VERSION=%%A"
        if /i "%COMPONENT%"=="nodejs" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".runtimes.nodejs.version // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "VERSION=%%A"
        if /i "%COMPONENT%"=="meilisearch" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".databases.meilisearch.version // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "VERSION=%%A"
        if /i "%COMPONENT%"=="caddy" for /f "usebackq delims=" %%A in (`""!JQ_BIN!" -r ".webservers.caddy.version // empty" "%BUNDLE_JSON%"" 2^>nul`) do set "VERSION=%%A"
    )
)
if "%VERSION%"=="" set "VERSION=1.0.0"

if /i "%VARIANT%"=="online" (
    call :build_single_variant online
    exit /b !ERRORLEVEL!
)
if /i "%VARIANT%"=="offline" (
    call :build_single_variant offline
    exit /b !ERRORLEVEL!
)
if /i "%VARIANT%"=="all" (
    call :build_single_variant online
    if "!ERRORLEVEL!" neq "0" exit /b !ERRORLEVEL!
    call :build_single_variant offline
    exit /b !ERRORLEVEL!
)

echo [ERROR] Unknown variant: %VARIANT%. Use online, offline, or all. >&2
exit /b 1

REM ## build_single_variant
REM Compiles an individual variant (online or offline) for the specified component.
:build_single_variant
set "CURR_VAR=%~1"
set "STAGE_ROOT=!LIBSCRIPT_ROOT_DIR!\tmp\stage_component_%COMPONENT%_%CURR_VAR%"
if exist "%STAGE_ROOT%" rmdir /s /q "%STAGE_ROOT%" 2>nul
if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%" 2>nul

if /i "%CURR_VAR%"=="offline" (
    call :variant_offline_stage
    if not "!errorlevel!"=="0" exit /b !errorlevel!
) else (
    call :variant_online_stage
    if not "!errorlevel!"=="0" exit /b !errorlevel!
)
goto :after_variant_stage

REM ## variant_offline_stage
REM Hydrates and stages offline archives, binaries, and Python wheels into the staging directory.
:variant_offline_stage
    set "NEED_HYDRATE=0"
    if /i "%COMPONENT%"=="mysql" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\databases\mysql-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
    )
    if /i "%COMPONENT%"=="redis" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\databases\redis-*.zip" "%OFFLINE_SOURCE%\databases\Redis-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
    )
    if /i "%COMPONENT%"=="mongodb" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\databases\mongodb-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
    )
    if /i "%COMPONENT%"=="python" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\python-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
    )
    if /i "%COMPONENT%"=="nodejs" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\node-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
    )
    if /i "%COMPONENT%"=="meilisearch" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\databases\meilisearch-*.exe") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
    )
    if /i "%COMPONENT%"=="caddy" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\webservers\caddy\caddy*.exe" "%OFFLINE_SOURCE%\webservers\caddy*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
    )
    if /i "%COMPONENT%"=="gunicorn" (
        set "FOUND_ARC="
        set "FOUND_WHL="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\python-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        for %%F in ("%OFFLINE_SOURCE%\wheels\gunicorn-*.whl") do if exist "%%~fF" set "FOUND_WHL=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
        if "!FOUND_WHL!"=="" set "NEED_HYDRATE=1"
    )
    if /i "%COMPONENT%"=="nodeenv" (
        set "FOUND_ARC="
        set "FOUND_WHL="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\python-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        for %%F in ("%OFFLINE_SOURCE%\wheels\nodeenv-*.whl") do if exist "%%~fF" set "FOUND_WHL=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
        if "!FOUND_WHL!"=="" set "NEED_HYDRATE=1"
    )
    if /i "%COMPONENT%"=="exim" (
        set "FOUND_ARC="
        set "FOUND_WHL="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\python-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        for %%F in ("%OFFLINE_SOURCE%\wheels\aiosmtpd-*.whl") do if exist "%%~fF" set "FOUND_WHL=%%~fF"
        if "!FOUND_ARC!"=="" set "NEED_HYDRATE=1"
        if "!FOUND_WHL!"=="" set "NEED_HYDRATE=1"
    )

    if "%HYDRATE%"=="1" set "NEED_HYDRATE=1"
    if "!NEED_HYDRATE!"=="1" (
        echo [INFO] Hydrating %COMPONENT% offline cache before build...
        call "!SCRIPT_DIR!\hydrate_offline_cache.cmd" --manifest "%BUNDLE_JSON%" --cache-dir "%OFFLINE_SOURCE%" --component "%COMPONENT%"
        if "!ERRORLEVEL!" neq "0" (
            echo [ERROR] Offline cache hydration failed for %COMPONENT%. >&2
            exit /b 1
        )
    )

    if /i "%COMPONENT%"=="mysql" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\databases\mysql-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if not "!FOUND_ARC!"=="" (
            call :extract_zip "!FOUND_ARC!" "%STAGE_ROOT%"
            for /d %%D in ("%STAGE_ROOT%\*") do (
                if /i not "%%~nxD"=="bin" (
                    if exist "%%~fD\bin" (
                        xcopy /E /Y /Q "%%~fD\*" "%STAGE_ROOT%" >nul 2>&1
                        rmdir /s /q "%%~fD" >nul 2>&1
                    )
                )
            )
        ) else (
            echo [ERROR] Offline MySQL archive missing from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
    )
    if /i "%COMPONENT%"=="redis" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\databases\redis-*.zip" "%OFFLINE_SOURCE%\databases\Redis-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if not "!FOUND_ARC!"=="" (
            call :extract_zip "!FOUND_ARC!" "%STAGE_ROOT%"
            for /d %%D in ("%STAGE_ROOT%\*") do (
                if /i not "%%~nxD"=="bin" (
                    if exist "%%~fD\bin" (
                        xcopy /E /Y /Q "%%~fD\*" "%STAGE_ROOT%" >nul 2>&1
                        rmdir /s /q "%%~fD" >nul 2>&1
                    ) else (
                        if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
                        xcopy /E /Y /Q "%%~fD\*" "%STAGE_ROOT%\bin" >nul 2>&1
                        rmdir /s /q "%%~fD" >nul 2>&1
                    )
                )
            )
            if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
            if exist "%STAGE_ROOT%\redis-server.exe" if not exist "%STAGE_ROOT%\bin\redis-server.exe" (
                copy /y "%STAGE_ROOT%\redis-server.exe" "%STAGE_ROOT%\bin\" >nul 2>&1
                copy /y "%STAGE_ROOT%\redis-cli.exe" "%STAGE_ROOT%\bin\" >nul 2>&1
            )
        ) else (
            echo [ERROR] Offline Redis archive missing from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
    )
    if /i "%COMPONENT%"=="mongodb" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\databases\mongodb-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if not "!FOUND_ARC!"=="" (
            call :extract_zip "!FOUND_ARC!" "%STAGE_ROOT%"
            for /d %%D in ("%STAGE_ROOT%\*") do (
                if /i not "%%~nxD"=="bin" (
                    if exist "%%~fD\bin" (
                        xcopy /E /Y /Q "%%~fD\*" "%STAGE_ROOT%" >nul 2>&1
                        rmdir /s /q "%%~fD" >nul 2>&1
                    )
                )
            )
        ) else (
            echo [ERROR] Offline MongoDB archive missing from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
    )
    if /i "%COMPONENT%"=="python" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\python-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if not "!FOUND_ARC!"=="" (
            call :extract_zip "!FOUND_ARC!" "%STAGE_ROOT%"
            if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
            if exist "%STAGE_ROOT%\python.exe" if not exist "%STAGE_ROOT%\bin\python.exe" (
                copy /y "%STAGE_ROOT%\python.exe" "%STAGE_ROOT%\bin\" >nul 2>&1
            )
        ) else (
            echo [ERROR] Offline Python archive missing from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
    )
    if /i "%COMPONENT%"=="nodejs" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\node-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if not "!FOUND_ARC!"=="" (
            call :extract_zip "!FOUND_ARC!" "%STAGE_ROOT%"
            for /d %%D in ("%STAGE_ROOT%\*") do (
                if /i not "%%~nxD"=="bin" (
                    xcopy /E /Y /Q "%%~fD\*" "%STAGE_ROOT%" >nul 2>&1
                    rmdir /s /q "%%~fD" >nul 2>&1
                )
            )
            if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
            if exist "%STAGE_ROOT%\node.exe" if not exist "%STAGE_ROOT%\bin\node.exe" (
                copy /y "%STAGE_ROOT%\node.exe" "%STAGE_ROOT%\bin\" >nul 2>&1
            )
        ) else (
            echo [ERROR] Offline Node.js archive missing from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
    )
    if /i "%COMPONENT%"=="meilisearch" (
        set "FOUND_BIN="
        for %%F in ("%OFFLINE_SOURCE%\databases\meilisearch-*.exe") do if exist "%%~fF" set "FOUND_BIN=%%~fF"
        if not "!FOUND_BIN!"=="" (
            if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
            copy /y "!FOUND_BIN!" "%STAGE_ROOT%\bin\meilisearch.exe" >nul 2>&1
            copy /y "!FOUND_BIN!" "%STAGE_ROOT%\meilisearch.exe" >nul 2>&1
        ) else (
            echo [ERROR] Offline Meilisearch binary missing from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
    )
    if /i "%COMPONENT%"=="caddy" (
        set "FOUND_BIN="
        for %%F in ("%OFFLINE_SOURCE%\webservers\caddy\caddy*.exe") do if exist "%%~fF" set "FOUND_BIN=%%~fF"
        if "!FOUND_BIN!"=="" (
            for %%F in ("%OFFLINE_SOURCE%\webservers\caddy*.zip") do (
                if exist "%%~fF" (
                    call :extract_zip "%%~fF" "%STAGE_ROOT%"
                    if exist "%STAGE_ROOT%\caddy.exe" set "FOUND_BIN=%STAGE_ROOT%\caddy.exe"
                )
            )
        )
        if not "!FOUND_BIN!"=="" (
            if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
            copy /y "!FOUND_BIN!" "%STAGE_ROOT%\bin\caddy.exe" >nul 2>&1
            copy /y "!FOUND_BIN!" "%STAGE_ROOT%\caddy.exe" >nul 2>&1
        ) else (
            echo [ERROR] Offline Caddy binary missing from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
    )
    if /i "%COMPONENT%"=="gunicorn" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\python-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if not "!FOUND_ARC!"=="" (
            call :extract_zip "!FOUND_ARC!" "%STAGE_ROOT%"
            if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
            if exist "%STAGE_ROOT%\python.exe" if not exist "%STAGE_ROOT%\bin\python.exe" (
                copy /y "%STAGE_ROOT%\python.exe" "%STAGE_ROOT%\bin\" >nul 2>&1
            )
        ) else (
            echo [ERROR] Offline Python runtime archive missing for gunicorn from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
        if exist "!LIBSCRIPT_ROOT_DIR!\_lib\app-servers\gunicorn" (
            xcopy /E /I /Y /Q "!LIBSCRIPT_ROOT_DIR!\_lib\app-servers\gunicorn\*" "%STAGE_ROOT%" >nul 2>&1
        )
        if exist "%OFFLINE_SOURCE%\wheels" (
            if not exist "%STAGE_ROOT%\wheels" mkdir "%STAGE_ROOT%\wheels" 2>nul
            for %%F in ("%OFFLINE_SOURCE%\wheels\gunicorn*.whl" "%OFFLINE_SOURCE%\wheels\waitress*.whl" "%OFFLINE_SOURCE%\wheels\uvicorn*.whl" "%OFFLINE_SOURCE%\wheels\packaging*.whl" "%OFFLINE_SOURCE%\wheels\click*.whl" "%OFFLINE_SOURCE%\wheels\h11*.whl") do (
                if exist "%%~fF" (
                    copy /y "%%~fF" "%STAGE_ROOT%\wheels\" >nul 2>&1
                    tar.exe -xf "%%~fF" -C "%STAGE_ROOT%" 2>nul
                )
            )
        )
        (
            echo @echo off
            echo "%%~dp0..\python.exe" -m waitress %%*
        ) > "%STAGE_ROOT%\bin\gunicorn.cmd"
        echo {"component":"%COMPONENT%","version":"%VERSION%","variant":"offline"} > "%STAGE_ROOT%\component.json"
        echo LibScript %COMPONENT% Offline Standalone Installer > "%STAGE_ROOT%\README.txt"
    )
    if /i "%COMPONENT%"=="nodeenv" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\python-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if not "!FOUND_ARC!"=="" (
            call :extract_zip "!FOUND_ARC!" "%STAGE_ROOT%"
            if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
            if exist "%STAGE_ROOT%\python.exe" if not exist "%STAGE_ROOT%\bin\python.exe" (
                copy /y "%STAGE_ROOT%\python.exe" "%STAGE_ROOT%\bin\" >nul 2>&1
            )
        ) else (
            echo [ERROR] Offline Python runtime archive missing for nodeenv from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
        if exist "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\nodeenv" (
            xcopy /E /I /Y /Q "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\nodeenv\*" "%STAGE_ROOT%" >nul 2>&1
        )
        if exist "%OFFLINE_SOURCE%\wheels" (
            if not exist "%STAGE_ROOT%\wheels" mkdir "%STAGE_ROOT%\wheels" 2>nul
            for %%F in ("%OFFLINE_SOURCE%\wheels\nodeenv*.whl" "%OFFLINE_SOURCE%\wheels\packaging*.whl") do (
                if exist "%%~fF" (
                    copy /y "%%~fF" "%STAGE_ROOT%\wheels\" >nul 2>&1
                    tar.exe -xf "%%~fF" -C "%STAGE_ROOT%" 2>nul
                )
            )
        )
        (
            echo @echo off
            echo "%%~dp0..\python.exe" -m nodeenv %%*
        ) > "%STAGE_ROOT%\bin\nodeenv.cmd"
        echo {"component":"%COMPONENT%","version":"%VERSION%","variant":"offline"} > "%STAGE_ROOT%\component.json"
        echo LibScript %COMPONENT% Offline Standalone Installer > "%STAGE_ROOT%\README.txt"
    )
    if /i "%COMPONENT%"=="exim" (
        set "FOUND_ARC="
        for %%F in ("%OFFLINE_SOURCE%\runtimes\python-*.zip") do if exist "%%~fF" set "FOUND_ARC=%%~fF"
        if not "!FOUND_ARC!"=="" (
            call :extract_zip "!FOUND_ARC!" "%STAGE_ROOT%"
            if not exist "%STAGE_ROOT%\bin" mkdir "%STAGE_ROOT%\bin" 2>nul
            if exist "%STAGE_ROOT%\python.exe" if not exist "%STAGE_ROOT%\bin\python.exe" (
                copy /y "%STAGE_ROOT%\python.exe" "%STAGE_ROOT%\bin\" >nul 2>&1
            )
        ) else (
            echo [ERROR] Offline Python runtime archive missing for exim from %OFFLINE_SOURCE% >&2
            exit /b 1
        )
        if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\exim" (
            xcopy /E /I /Y /Q "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\exim\*" "%STAGE_ROOT%" >nul 2>&1
        )
        if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\hmailserver" (
            if not exist "%STAGE_ROOT%\hmailserver" mkdir "%STAGE_ROOT%\hmailserver" 2>nul
            xcopy /E /I /Y /Q "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\hmailserver\*" "%STAGE_ROOT%\hmailserver" >nul 2>&1
        )
        if exist "%OFFLINE_SOURCE%\wheels" (
            if not exist "%STAGE_ROOT%\wheels" mkdir "%STAGE_ROOT%\wheels" 2>nul
            for %%F in ("%OFFLINE_SOURCE%\wheels\aiosmtpd*.whl" "%OFFLINE_SOURCE%\wheels\atpublic*.whl" "%OFFLINE_SOURCE%\wheels\attrs*.whl") do (
                if exist "%%~fF" (
                    copy /y "%%~fF" "%STAGE_ROOT%\wheels\" >nul 2>&1
                    tar.exe -xf "%%~fF" -C "%STAGE_ROOT%" 2>nul
                )
            )
        )
        (
            echo @echo off
            echo "%%~dp0..\python.exe" -m aiosmtpd -n -l 127.0.0.1:2525 %%*
        ) > "%STAGE_ROOT%\bin\exim.cmd"
        echo {"component":"%COMPONENT%","version":"%VERSION%","variant":"offline"} > "%STAGE_ROOT%\component.json"
        echo LibScript %COMPONENT% Offline Standalone Installer > "%STAGE_ROOT%\README.txt"
    )
    if /i "%COMPONENT%"=="mysql" if not exist "%STAGE_ROOT%\bin\mysqld.exe" ( echo [ERROR] Missing staged bin\mysqld.exe >&2 & exit /b 1 )
    if /i "%COMPONENT%"=="redis" if not exist "%STAGE_ROOT%\bin\redis-server.exe" ( echo [ERROR] Missing staged bin\redis-server.exe >&2 & exit /b 1 )
    if /i "%COMPONENT%"=="mongodb" if not exist "%STAGE_ROOT%\bin\mongod.exe" ( echo [ERROR] Missing staged bin\mongod.exe >&2 & exit /b 1 )
    if /i "%COMPONENT%"=="python" if not exist "%STAGE_ROOT%\bin\python.exe" ( echo [ERROR] Missing staged bin\python.exe >&2 & exit /b 1 )
    if /i "%COMPONENT%"=="nodejs" if not exist "%STAGE_ROOT%\bin\node.exe" ( echo [ERROR] Missing staged bin\node.exe >&2 & exit /b 1 )
    if /i "%COMPONENT%"=="meilisearch" if not exist "%STAGE_ROOT%\bin\meilisearch.exe" ( echo [ERROR] Missing staged bin\meilisearch.exe >&2 & exit /b 1 )
    if /i "%COMPONENT%"=="caddy" if not exist "%STAGE_ROOT%\bin\caddy.exe" ( echo [ERROR] Missing staged bin\caddy.exe >&2 & exit /b 1 )
    if /i "%COMPONENT%"=="gunicorn" if not exist "%STAGE_ROOT%\bin\python.exe" ( echo [ERROR] Missing staged bin\python.exe >&2 & exit /b 1 )
    if /i "%COMPONENT%"=="nodeenv" if not exist "%STAGE_ROOT%\bin\python.exe" ( echo [ERROR] Missing staged bin\python.exe >&2 & exit /b 1 )
    if /i "%COMPONENT%"=="exim" if not exist "%STAGE_ROOT%\bin\python.exe" ( echo [ERROR] Missing staged bin\python.exe >&2 & exit /b 1 )
exit /b 0

REM ## variant_online_stage
REM Emits lightweight online stub metadata for the component staging root.
:variant_online_stage
echo {"component":"%COMPONENT%","version":"%VERSION%","variant":"online"} > "%STAGE_ROOT%\component.json"
echo LibScript %COMPONENT% Online Standalone Installer > "%STAGE_ROOT%\README.txt"
echo LibScript %COMPONENT% Online Stub > "%STAGE_ROOT%\bin\README.txt"
exit /b 0

REM ## after_variant_stage
REM Continues MSI manifest templating and payload harvesting after variant staging.
:after_variant_stage

set "MAIN_WXS=!LIBSCRIPT_ROOT_DIR!\tmp\%COMPONENT%_%CURR_VAR%_main.wxs"
set "PAYLOAD_WXS=!LIBSCRIPT_ROOT_DIR!\tmp\%COMPONENT%_%CURR_VAR%_payload.wxs"

call "!SCRIPT_DIR!\template_component_msi.cmd" --component "%COMPONENT%" --version "%VERSION%" --variant "%CURR_VAR%" --out "%MAIN_WXS%"
if "!ERRORLEVEL!" neq "0" exit /b !ERRORLEVEL!
copy /y "%MAIN_WXS%" "!LIBSCRIPT_ROOT_DIR!\tmp\%COMPONENT%_main.wxs" >nul 2>&1

call "!SCRIPT_DIR!\harvest_payload.cmd" --source-dir "%STAGE_ROOT%" --wix-fragment "%PAYLOAD_WXS%" --component-group "PayloadComponents" --directory-id "INSTALLFOLDER"
if "!ERRORLEVEL!" neq "0" exit /b !ERRORLEVEL!

if defined OUT_FILE (
    set "TARGET_MSI=%OUT_FILE%"
    if /i "!TARGET_MSI:~-4!"==".msi" set "TARGET_MSI=!TARGET_MSI:~0,-4!"
    if /i "%VARIANT%"=="all" (
        set "TARGET_MSI=!TARGET_MSI!-%TARGET_ARCH%-%VERSION%-%CURR_VAR%.msi"
    ) else (
        set "TARGET_MSI=!TARGET_MSI!.msi"
    )
) else (
    set "TARGET_MSI=%OUT_DIR%\%COMPONENT%-%TARGET_ARCH%-%VERSION%-%CURR_VAR%.msi"
)

for %%I in ("%TARGET_MSI%") do (
    if not exist "%%~dpI" mkdir "%%~dpI" 2>nul
)

if exist "%USERPROFILE%\.libscript\msi-rs\default\bin\candle.exe" (
    set "PATH=!PATH!;%USERPROFILE%\.libscript\msi-rs\default\bin"
) else if exist "%USERPROFILE%\.libscript\msi-rs\latest\bin\candle.exe" (
    set "PATH=!PATH!;%USERPROFILE%\.libscript\msi-rs\latest\bin"
) else if exist "%USERPROFILE%\.libscript\msi-rs\v0.0.1\bin\candle.exe" (
    set "PATH=!PATH!;%USERPROFILE%\.libscript\msi-rs\v0.0.1\bin"
)

where candle.exe >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" >nul 2>&1
    )
)

where candle.exe >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install msi-rs v0.0.1 >nul 2>&1
        if exist "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" (
            call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\env.cmd" >nul 2>&1
        )
    )
)

where candle.exe >nul 2>&1
if errorlevel 1 (
    echo [ERROR] msi-rs not found. Please install msi-rs. >&2
    exit /b 1
)

echo [INFO] Compiling standalone %CURR_VAR% MSI via msi-rs: %TARGET_MSI%
call :verify_payload_sources "%PAYLOAD_WXS%" "%STAGE_ROOT%"
if "!ERRORLEVEL!" neq "0" (
    echo [ERROR] Harvested payload file missing on disk. >&2
    call :cleanup
    exit /b 1
)
candle.exe -nologo -arch %TARGET_ARCH% -out "!LIBSCRIPT_ROOT_DIR!\tmp\%COMPONENT%_%CURR_VAR%_main.wixobj" "%MAIN_WXS%"
if "!ERRORLEVEL!" neq "0" (
    echo [ERROR] msi-rs candle compilation failed for %MAIN_WXS%. >&2
    call :cleanup
    exit /b 1
)
candle.exe -nologo -arch %TARGET_ARCH% -out "!LIBSCRIPT_ROOT_DIR!\tmp\%COMPONENT%_%CURR_VAR%_payload.wixobj" "%PAYLOAD_WXS%"
if "!ERRORLEVEL!" neq "0" (
    echo [ERROR] msi-rs candle compilation failed for %PAYLOAD_WXS%. >&2
    call :cleanup
    exit /b 1
)
light.exe -nologo -sval -ext WixUIExtension -b "%STAGE_ROOT%" -b "!LIBSCRIPT_ROOT_DIR!" -out "%TARGET_MSI%" "!LIBSCRIPT_ROOT_DIR!\tmp\%COMPONENT%_%CURR_VAR%_main.wixobj" "!LIBSCRIPT_ROOT_DIR!\tmp\%COMPONENT%_%CURR_VAR%_payload.wixobj"
if "!ERRORLEVEL!" neq "0" (
    echo [ERROR] msi-rs light linking failed. >&2
    call :cleanup
    exit /b 1
)
if not exist "%TARGET_MSI%" (
    echo [ERROR] Target MSI was not generated: %TARGET_MSI% >&2
    call :cleanup
    exit /b 1
)
for %%S in ("%TARGET_MSI%") do set "MSI_SIZE=%%~zS"
if /i "%CURR_VAR%"=="offline" (
    REM wincheck disable=CMD2003
    if !MSI_SIZE! LSS 1048576 (
        echo [ERROR] Offline MSI validation failed: %TARGET_MSI% is abnormally small ^(!MSI_SIZE! bytes ^< 1048576 bytes^). >&2
        call :cleanup
        exit /b 1
    )
) else (
    REM wincheck disable=CMD2003
    if !MSI_SIZE! LSS 16384 (
        echo [ERROR] Online MSI validation failed: %TARGET_MSI% is abnormally small ^(!MSI_SIZE! bytes ^< 16384 bytes^). >&2
        call :cleanup
        exit /b 1
    )
)
for %%I in ("%TARGET_MSI%") do (
    if /i not "%%~dpI"=="%OUT_DIR%\" (
        if not exist "%OUT_DIR%" mkdir "%OUT_DIR%" 2>nul
        copy /y "%TARGET_MSI%" "%OUT_DIR%" >nul 2>&1
    )
)
if not defined OUT_FILE (
    copy /y "%TARGET_MSI%" "%OUT_DIR%\libscript-%COMPONENT%-%VERSION%-%CURR_VAR%.msi" >nul 2>&1
)
echo [PASS] Successfully processed standalone component MSI (%CURR_VAR%): %TARGET_MSI%
call :cleanup
exit /b 0

REM ## cleanup
REM Cleans up temporary WiX manifests and intermediate object files.
:cleanup
del /f /q "!LIBSCRIPT_ROOT_DIR!\tmp\%COMPONENT%_%CURR_VAR%_main.wixobj" >nul 2>&1
del /f /q "!LIBSCRIPT_ROOT_DIR!\tmp\%COMPONENT%_%CURR_VAR%_payload.wixobj" >nul 2>&1
del /f /q "%MAIN_WXS%" >nul 2>&1
del /f /q "%PAYLOAD_WXS%" >nul 2>&1
exit /b 0

REM ## resolve_jq_bin
REM Locates or bootstraps jq.exe via LibScript component isolation.
:resolve_jq_bin
set "JQ_BIN="
for %%J in (jq.exe jq) do if "!JQ_BIN!"=="" for /f "delims=" %%P in ('where %%J 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if not "!JQ_BIN!"=="" exit /b 0
set "_LS_H=%LIBSCRIPT_HOME%"
if "!_LS_H!"=="" set "_LS_H=%USERPROFILE%\.libscript"
if exist "!_LS_H!\jq\default\bin\jq.exe" (
    set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
    exit /b 0
)
if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" depends jq >nul 2>&1
    if exist "!_LS_H!\jq\default\bin\jq.exe" set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
)
exit /b 0

REM ## extract_zip
REM Extracts a .zip archive using 7za, 7z, bsdunzip, unzip, or tar without PowerShell.
:extract_zip
set "_EZ_ARC=%~1"
set "_EZ_DST=%~2"
if not exist "!_EZ_DST!" mkdir "!_EZ_DST!" 2>nul
for %%Z in (7za.exe 7z.exe) do (
    where %%Z >nul 2>&1
    if not errorlevel 1 (
        %%Z x "!_EZ_ARC!" -o"!_EZ_DST!" -y >nul 2>&1
        exit /b !errorlevel!
    )
)
for %%U in (bsdunzip.exe unzip.exe) do (
    where %%U >nul 2>&1
    if not errorlevel 1 (
        %%U -q -o "!_EZ_ARC!" -d "!_EZ_DST!" >nul 2>&1
        exit /b !errorlevel!
    )
)
tar.exe -xf "!_EZ_ARC!" -C "!_EZ_DST!" >nul 2>&1
exit /b !errorlevel!

REM ## verify_payload_sources
REM Verifies every File Source="..." attribute in a harvested WiX fragment exists on disk.
:verify_payload_sources
set "_VP_WXS=%~1"
set "_VP_STAGE=%~2"
if not exist "!_VP_WXS!" exit /b 1
set "_VP_FAIL=0"
for /f "usebackq tokens=*" %%L in (`findstr /C:"Source=" "!_VP_WXS!" 2^>nul`) do (
    set "_VP_LINE=%%L"
    set "_VP_REST=!_VP_LINE:*Source=!"
    set "_VP_REST=!_VP_REST:~1!"
    for /f "delims=" %%S in ("!_VP_REST!") do (
        set "_VP_S=%%S"
        if not exist "!_VP_STAGE!\!_VP_S!" if not exist "!LIBSCRIPT_ROOT_DIR!\!_VP_S!" if not exist "!_VP_S!" (
            echo [ERROR] Missing payload source: !_VP_S! >&2
            set "_VP_FAIL=1"
        )
    )
)
exit /b !_VP_FAIL!
