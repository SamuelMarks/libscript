@echo off
REM # install.cmd
REM
REM ## Overview
REM Resolves and installs dependencies required by libscript components with reuse-else-create semantics.
REM
REM ## Usage
REM Execute this script to fetch and setup required dependencies.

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
if "!DATA_DISK_MOUNT!"=="" set "DATA_DISK_MOUNT="
if "!DATA_MOUNT_DIR!"=="" set "DATA_MOUNT_DIR="
if "!SERVICE_EXTRA_PATH!"=="" set "SERVICE_EXTRA_PATH="
if "!LIBSCRIPT_SECRETS!"=="" set "LIBSCRIPT_SECRETS="
if "!NODEJS_VERSION!"=="" set "NODEJS_VERSION="
if "!PYTHON_VERSION!"=="" set "PYTHON_VERSION="
if "!PYTHONHOME!"=="" set "PYTHONHOME="
if "!PYTHONPATH!"=="" set "PYTHONPATH="
if "!PYTHON_VENV!"=="" set "PYTHON_VENV="
if "!VIRTUAL_ENV!"=="" set "VIRTUAL_ENV="
if "!GOROOT!"=="" set "GOROOT="
if "!GO_VERSION!"=="" set "GO_VERSION="
if "!JAVA_HOME!"=="" set "JAVA_HOME="
if "!JAVA_VERSION!"=="" set "JAVA_VERSION="
if "!RUST_VERSION!"=="" set "RUST_VERSION="
if "!CARGO_HOME!"=="" set "CARGO_HOME="
if "!RUSTUP_HOME!"=="" set "RUSTUP_HOME="
if "!PHP_VERSION!"=="" set "PHP_VERSION="
if "!RUBY_VERSION!"=="" set "RUBY_VERSION="
if "!POSTGRES_VERSION!"=="" set "POSTGRES_VERSION="
if "!POSTGRESQL_VERSION!"=="" set "POSTGRESQL_VERSION="
if "!POSTGRES_URL!"=="" set "POSTGRES_URL="
if "!DATABASE_URL!"=="" set "DATABASE_URL="
if "!DUCKDB_PATH!"=="" set "DUCKDB_PATH="
if "!SQLITE_PATH!"=="" set "SQLITE_PATH="
if "!REDIS_URL!"=="" set "REDIS_URL="
if "!VALKEY_URL!"=="" set "VALKEY_URL="

set "json_file=libscript.json"
set "force_reinstall=0"
set "force_rebuild=0"
for %%A in (%2 %3 %4 %5 %6 %7 %8 %9) do (
    set "_ia=%%~A"
    if /i "!_ia!"=="--force-reinstall" (
        set "force_reinstall=1"
        REM wincheck disable=CMD2013
        set "FORCE_REINSTALL=1"
    ) else if /i "!_ia!"=="--force-rebuild" (
        set "force_rebuild=1"
        REM wincheck disable=CMD2013
        set "FORCE_REBUILD=1"
    ) else if /i "!_ia!"=="--prefer-distro" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT=distro"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT=distro"
    ) else if /i "!_ia!"=="--choose-official" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT=distro"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT=distro"
    ) else if /i "!_ia!"=="--prefer-libscript" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT=libscript"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT=libscript"
    ) else if /i "!_ia!"=="--strict-variant" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_STRICT_VARIANT=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT_FALLBACK=error"
    ) else if /i "!_ia!"=="--no-variant-fallback" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_STRICT_VARIANT=1"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT_FALLBACK=error"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT_FALLBACK=error"
    ) else if /i "!_ia:~0,10!"=="--variant=" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VARIANT=!_ia:~10!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VARIANT=!_ia:~10!"
    ) else if /i "!_ia:~0,20!"=="--distro-components=" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_DISTRO_COMPONENTS=!_ia:~20!"
    ) else if /i "!_ia:~0,23!"=="--libscript-components=" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_LIBSCRIPT_COMPONENTS=!_ia:~23!"
    ) else if /i "!_ia:~0,17!"=="--version-policy=" (
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_CLI_VERSION_POLICY=!_ia:~17!"
        REM wincheck disable=CMD2013
        set "LIBSCRIPT_VERSION_POLICY=!_ia:~17!"
    ) else if not "!_ia!"=="" (
        if not "!_ia:~0,1!"=="-" set "json_file=!_ia!"
    )
)
if not exist "!json_file!" (
    echo Error: !json_file! not found. 1>&2
    exit /b 1
)
REM wincheck disable=CMD2013
set "LIBSCRIPT_MANIFEST_FILE=!json_file!"
jq --version >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd"
    )
)
jq --version >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\setup.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\setup.cmd"
        if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
            set "STACK="
            call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd"
        )
    )
)
jq --version >nul 2>&1
if errorlevel 1 (
    echo Error: jq is required to parse !json_file!. 1>&2
    exit /b 1
)

if "!LIBSCRIPT_SECRETS!"=="" (
    for /f "delims=" %%s in ('jq -r "if .secrets then .secrets else empty end" "!json_file!" 2^>nul') do (
        if not "%%s"=="" if not "%%s"=="null" set "LIBSCRIPT_SECRETS=%%s"
    )
    if "!LIBSCRIPT_SECRETS!"=="" (
        if defined LIBSCRIPT_ROOT_DIR (
            set "LIBSCRIPT_SECRETS=!LIBSCRIPT_ROOT_DIR!\secrets"
        ) else (
            set "LIBSCRIPT_SECRETS=!SCRIPT_DIR!\secrets"
        )
    )
)

if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" --hydrate "!json_file!"
)

for %%F in ("!json_file!") do set "_manifest_dir=%%~dpF"
if defined _manifest_dir if "!_manifest_dir:~-1!"=="\" set "_manifest_dir=!_manifest_dir:~0,-1!"
if "!force_reinstall!"=="1" (
    echo [INFO] [FORCE-REINSTALL] Cleaning local virtualenvs and node_modules in "!_manifest_dir!"...
    for /d %%D in ("!_manifest_dir!" "!_manifest_dir!\*") do (
        if exist "%%~fD\.venv" rmdir /s /q "%%~fD\.venv" 2>nul
        if exist "%%~fD\venv" rmdir /s /q "%%~fD\venv" 2>nul
        if exist "%%~fD\node_modules" rmdir /s /q "%%~fD\node_modules" 2>nul
    )
)
if "!force_rebuild!"=="1" (
    echo [INFO] [FORCE-REBUILD] Cleaning frontend build caches ^(dist, build, .angular, .vite^) in "!_manifest_dir!"...
    for /d %%D in ("!_manifest_dir!" "!_manifest_dir!\*") do (
        if exist "%%~fD\dist" rmdir /s /q "%%~fD\dist" 2>nul
        if exist "%%~fD\build" rmdir /s /q "%%~fD\build" 2>nul
        if exist "%%~fD\.angular" rmdir /s /q "%%~fD\.angular" 2>nul
        if exist "%%~fD\.vite" rmdir /s /q "%%~fD\.vite" 2>nul
        if exist "%%~fD\.libscript_build.sha256" del /f /q "%%~fD\.libscript_build.sha256" 2>nul
    )
)

set "_inst_def_mount=!DATA_DISK_MOUNT!"
if "!_inst_def_mount!"=="" set "_inst_def_mount=!DATA_MOUNT_DIR!"
if "!_inst_def_mount!"=="" set "_inst_def_mount=/mnt/data"
if exist "!LIBSCRIPT_ROOT_DIR!\traits\storage\mount.cmd" (
    for /f "tokens=1,2 delims=	 " %%M in ('jq -r --arg mp "!_inst_def_mount!" --arg fs "NTFS" ".infrastructure.node.data_disks[]? | [(.mount_path // $mp), (.fstype // $fs)] | @tsv" "!json_file!" 2^>nul') do (
        call "!LIBSCRIPT_ROOT_DIR!\traits\storage\mount.cmd" --auto-data-disk "%%M" "%%N"
    )
)

call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\run_hooks.cmd" "!json_file!" "pre_install"

set "_RESOLVED_TEMP_DIR=%TEMP%"
if "!_RESOLVED_TEMP_DIR!"=="" set "_RESOLVED_TEMP_DIR=%TMP%"
if "!_RESOLVED_TEMP_DIR!"=="" set "_RESOLVED_TEMP_DIR=!LIBSCRIPT_ROOT_DIR!\tmp"
if not exist "!_RESOLVED_TEMP_DIR!" mkdir "!_RESOLVED_TEMP_DIR!"
set "_RESOLVED_JSON=!_RESOLVED_TEMP_DIR!\libscript_resolved_!RANDOM!_!RANDOM!.json"
call "!LIBSCRIPT_ROOT_DIR!\engine\solver\resolve_stack.cmd" "!json_file!" > "!_RESOLVED_JSON!" 2>nul
if errorlevel 1 (
    if exist "!_RESOLVED_JSON!" del /f /q "!_RESOLVED_JSON!" >nul 2>&1
    exit /b 1
)
REM Parallel Download Phase
echo Checking and downloading missing dependencies in parallel...
set "_DL_LOCK_DIR=!_RESOLVED_TEMP_DIR!\libscript_dl_!RANDOM!_!RANDOM!"
if not exist "!_DL_LOCK_DIR!" mkdir "!_DL_LOCK_DIR!"
set /a _DL_COUNT=0
for /f "tokens=1,2,3" %%a in ('jq -r --arg def "latest" --arg empty "" ".selected[] | [.name, (.version // $def), (.override // $empty)] | @tsv" "!_RESOLVED_JSON!" 2^>nul') do (
    set "_dl_skip=0"
    if not "%%c"=="" (
        if not "%%c"=="null" set "_dl_skip=1"
    )
    if "!_dl_skip!"=="0" (
        if "!force_reinstall!"=="0" (
            if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" (
                set "STACK="
                call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_check_installed_version "%%a" "%%b" >nul 2>&1
                if not errorlevel 1 set "_dl_skip=1"
            )
        )
    )
    if "!_dl_skip!"=="0" (
        set /a _DL_COUNT+=1
        echo pending > "!_DL_LOCK_DIR!\dl_!_DL_COUNT!.lock"
        start "" /b <nul cmd /c "call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" download "%%a" "%%b" & del /f /q "!_DL_LOCK_DIR!\dl_!_DL_COUNT!.lock" >nul 2>&1"
    )
)

set /a _DL_WAIT_ITER=0
call :wait_parallel_downloads
if exist "!_DL_LOCK_DIR!" rmdir /s /q "!_DL_LOCK_DIR!" 2>nul

REM Serial Reuse-Else-Create Install Phase
echo Resolving dependencies ^(reuse-else-create^)...
set "_DEP_INSTALL_FAILED=0"
for /f "tokens=1,2,3" %%a in ('jq -r --arg def "latest" --arg empty "" ".selected[] | [.name, (.version // $def), (.override // $empty)] | @tsv" "!_RESOLVED_JSON!" 2^>nul') do (
    if "!_DEP_INSTALL_FAILED!"=="0" (
        set "has_override=0"
        if not "%%c"=="" (
            if not "%%c"=="null" set "has_override=1"
        )
        if "!has_override!"=="1" (
            echo Skipping installation of %%a ^(override provided: %%c^)
        ) else (
            set "_dep_reused=0"
            if "!force_reinstall!"=="0" (
                if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" (
                    set "STACK="
                    call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_check_installed_version "%%a" "%%b" >nul 2>&1
                    if not errorlevel 1 set "_dep_reused=1"
                )
            )
            if "!_dep_reused!"=="1" (
                echo [REUSE] Dependency '%%a' ^(%%b^) is already installed; reusing existing installation.
            ) else (
                echo [CREATE] Installing missing dependency '%%a' ^(%%b^)...
                call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install "%%a" "%%b"
                if errorlevel 1 set "_DEP_INSTALL_FAILED=1"
            )
        )
        if "!_DEP_INSTALL_FAILED!"=="0" (
            for /d %%C in ("!LIBSCRIPT_ROOT_DIR!\_lib\*") do (
                if exist "%%C\%%a\env.cmd" (
                    set "STACK="
                    REM wincheck disable=CMD2013
                    set "LIBSCRIPT_VERSION=%%b"
                    set "_pkg_up=%%a"
                    set "_pkg_up=!_pkg_up:-=_!"
                    for %%U in (A B C D E F G H I J K L M N O P Q R S T U V W X Y Z) do set "_pkg_up=!_pkg_up:%%U=%%U!"
                    REM wincheck disable=CMD2013
                    set "!_pkg_up!_VERSION=%%b"
                    call "%%C\%%a\env.cmd"
                    REM wincheck disable=CMD2013
                    set "LIBSCRIPT_VERSION="
                )
            )
        )
    )
)
REM wincheck disable=CMD2013
set "LIBSCRIPT_VERSION="
if exist "!_RESOLVED_JSON!" del /f /q "!_RESOLVED_JSON!" >nul 2>&1
if "!_DEP_INSTALL_FAILED!"=="1" exit /b 1

if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" --hydrate "!json_file!"
)

for %%F in ("!json_file!") do set "_MANIFEST_DIR=%%~dpF"
if defined _MANIFEST_DIR if "!_MANIFEST_DIR:~-1!"=="\" set "_MANIFEST_DIR=!_MANIFEST_DIR:~0,-1!"
set "_ENV_OUT=!_MANIFEST_DIR!\.env.libscript"
if exist "!_ENV_OUT!" (
    findstr /v /b /c:"PATH=" /c:"SERVICE_PATH=" /c:"SERVICE_EXTRA_PATH=" "!_ENV_OUT!" > "!_ENV_OUT!.tmp" 2>nul
    move /y "!_ENV_OUT!.tmp" "!_ENV_OUT!" >nul 2>&1 || exit /b 1
)
if defined SERVICE_EXTRA_PATH (
    echo SERVICE_EXTRA_PATH=!SERVICE_EXTRA_PATH!>> "!_ENV_OUT!"
)
echo SERVICE_PATH=!PATH!>> "!_ENV_OUT!"

if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\python_env.cmd" (
    set "_PY_VER=3.12"
    for /f "delims=" %%V in ('jq -r --arg def "3.12" ".deps.python // .dependencies.python // $def" "!json_file!" 2^>nul') do set "_PY_VER=%%V"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\python_env.cmd" libscript_python_ensure_venv_owner "!_MANIFEST_DIR!" "!_PY_VER!"
    for /d %%P in ("!_MANIFEST_DIR!\*") do (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\python_env.cmd" libscript_python_ensure_venv_owner "%%~fP" "!_PY_VER!"
    )
)

call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\run_hooks.cmd" "!json_file!" "install"
if errorlevel 1 exit /b 1

set "_HAS_EMBEDDED_DB=0"
for /f "delims=" %%E in ('jq -r --arg obj "object" --arg arr "array" --arg empty "" --arg d1 "duckdb" --arg d2 "sqlite" --arg d3 "sqlite3" "[((.databases // .infrastructure.databases) | if type == $obj then [to_entries[].value] elif type == $arr then . else [] end)[]? | (.engine // .type // $empty) | ascii_downcase | select(. == $d1 or . == $d2 or . == $d3)] | length" "!json_file!" 2^>nul') do set "_HAS_EMBEDDED_DB=%%E"
if not "!_HAS_EMBEDDED_DB!"=="0" (
    if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\daemonize.cmd" stop "!json_file!" >nul 2>&1
    )
)

if exist "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_db.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\databases\provision_db.cmd" "!json_file!"
    if errorlevel 1 exit /b 1
)
if exist "!_MANIFEST_DIR!\.env.libscript" (
    for /f "usebackq tokens=1* delims==" %%A in ("!_MANIFEST_DIR!\.env.libscript") do (
        set "_env_k=%%A"
        if defined _env_k if not "!_env_k:~0,1!"=="#" (
            REM wincheck disable=CMD2013
            set "%%A=%%~B"
        )
    )
)

call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\run_hooks.cmd" "!json_file!" "post_install"
if errorlevel 1 exit /b 1
call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\run_hooks.cmd" "!json_file!" "db_migrate"
if errorlevel 1 exit /b 1
set "LIBSCRIPT_PRE_BUILD_TS="
for /f "delims=" %%T in ('jq -rn "now | floor" 2^>nul') do (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_PRE_BUILD_TS=%%T"
)
if "!LIBSCRIPT_PRE_BUILD_TS!"=="" (
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_PRE_BUILD_TS=1"
)
call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\run_hooks.cmd" "!json_file!" "build"
if errorlevel 1 exit /b 1
set "_HAS_FE=0"
for /f "delims=" %%F in ('jq -r --arg arr "array" --arg obj "object" --arg s1 "static" --arg s2 "spa" --arg s3 "frontend" --arg s4 "kmp" "([ (.services | if type == $arr then .[] elif type == $obj then to_entries[].value else empty end) | select(.type == $s1 or .type == $s2 or .type == $s3 or .type == $s4 or .framework ^!= null or .target ^!= null) ] + [ (.frontends | if type == $arr then .[] elif type == $obj then to_entries[].value else empty end) ]) | length" "!json_file!" 2^>nul') do set "_HAS_FE=%%F"
if "!_HAS_FE!"=="0" (
    for /d %%D in ("!_MANIFEST_DIR!" "!_MANIFEST_DIR!\*") do (
        if exist "%%~fD\angular.json" set "_HAS_FE=1"
        if exist "%%~fD\vite.config.ts" set "_HAS_FE=1"
        if exist "%%~fD\vite.config.js" set "_HAS_FE=1"
        if exist "%%~fD\vite.config.mts" set "_HAS_FE=1"
    )
)
if not "!_HAS_FE!"=="0" (
    if exist "!LIBSCRIPT_ROOT_DIR!\engine\hooks\app-servers\provision_frontend.cmd" (
        set "_FE_FLAGS="
        if "!force_rebuild!"=="1" set "_FE_FLAGS=--force-rebuild"
        if "!force_reinstall!"=="1" set "_FE_FLAGS=!_FE_FLAGS! --force-reinstall"
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\hooks\app-servers\provision_frontend.cmd" --app-dir "!_MANIFEST_DIR!" --manifest "!json_file!" !_FE_FLAGS!
        if errorlevel 1 exit /b 1
    )
)
goto :_install_export

REM ## wait_parallel_downloads
REM Polls active background download lock files until all parallel downloads complete.
:wait_parallel_downloads
if not exist "!_DL_LOCK_DIR!\*.lock" exit /b 0
REM wincheck disable=CMD2003
if !_DL_WAIT_ITER! geq 300 exit /b 0
set /a _DL_WAIT_ITER+=1
ping 127.0.0.1 -n 2 >nul
goto :wait_parallel_downloads

REM ## _install_export
REM Exports resolved toolchain and database environment variables to the caller scope.
:_install_export
endlocal & (
    set "PATH=%PATH%"
    REM wincheck disable=CMD2013
    set "SERVICE_PATH=%PATH%"
    set "NODEJS_VERSION=%NODEJS_VERSION%"
    set "PYTHON_VERSION=%PYTHON_VERSION%"
    set "PYTHONHOME=%PYTHONHOME%"
    set "PYTHONPATH=%PYTHONPATH%"
    set "PYTHON_VENV=%PYTHON_VENV%"
    set "VIRTUAL_ENV=%VIRTUAL_ENV%"
    set "GOROOT=%GOROOT%"
    set "GO_VERSION=%GO_VERSION%"
    set "JAVA_HOME=%JAVA_HOME%"
    set "JAVA_VERSION=%JAVA_VERSION%"
    set "RUST_VERSION=%RUST_VERSION%"
    set "CARGO_HOME=%CARGO_HOME%"
    set "RUSTUP_HOME=%RUSTUP_HOME%"
    set "PHP_VERSION=%PHP_VERSION%"
    set "RUBY_VERSION=%RUBY_VERSION%"
    set "POSTGRES_VERSION=%POSTGRES_VERSION%"
    set "POSTGRESQL_VERSION=%POSTGRESQL_VERSION%"
    set "POSTGRES_URL=%POSTGRES_URL%"
    set "DATABASE_URL=%DATABASE_URL%"
    set "DUCKDB_PATH=%DUCKDB_PATH%"
    set "SQLITE_PATH=%SQLITE_PATH%"
    set "REDIS_URL=%REDIS_URL%"
    set "VALKEY_URL=%VALKEY_URL%"
)
exit /b 0
