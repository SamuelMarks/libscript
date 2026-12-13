@echo off
REM # setup_generic.cmd
REM ## Overview
REM Generic Windows setup and multi-mode build module for SQLite. Supports Mode 1 (specific package manager), Mode 2 (amalgamation source build with default toolchain), and Mode 3 (amalgamation source build with custom toolchain).
REM ## Usage
REM setup_generic.cmd [ACTION]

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
if "!LIBSCRIPT_BUILD_TARGET_DIR!"=="" set "LIBSCRIPT_BUILD_TARGET_DIR="
if "!LIBSCRIPT_BUILD_TOOLCHAIN!"=="" set "LIBSCRIPT_BUILD_TOOLCHAIN="
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
if "!LIBSCRIPT_EXTRACTED_SRC_DIR!"=="" set "LIBSCRIPT_EXTRACTED_SRC_DIR="
if "!LIBSCRIPT_RESOLVED_CC_BIN!"=="" set "LIBSCRIPT_RESOLVED_CC_BIN="
if "!SQLITE_AMALGAMATION_URL!"=="" set "SQLITE_AMALGAMATION_URL="
if "!SQLITE_BIN!"=="" set "SQLITE_BIN="
if "!SQLITE_BUILD_TOOLCHAIN!"=="" set "SQLITE_BUILD_TOOLCHAIN="
if "!SQLITE_COMPILER!"=="" set "SQLITE_COMPILER="
if "!SQLITE_DOWNLOAD_URL!"=="" set "SQLITE_DOWNLOAD_URL="
if "!SQLITE_PKG_MGR!"=="" set "SQLITE_PKG_MGR="
if "!SQLITE_STAGE_DIR!"=="" set "SQLITE_STAGE_DIR="

if "%ACTION%"=="" set "ACTION=install"
if "%SQLITE_VERSION%"=="" set "SQLITE_VERSION=latest"
if "%SQLITE_VERSION%"=="latest" (set "EXACT_VERSION=3.46.1") else (set "EXACT_VERSION=%SQLITE_VERSION%")
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%DOWNLOAD_DIR%"=="" set "DOWNLOAD_DIR=!LIBSCRIPT_ROOT_DIR!\cache\downloads"
REM wincheck disable=CMD2013
if not "%SQLITE_PKG_MGR%"=="" set "LIBSCRIPT_PKG_MGR=%SQLITE_PKG_MGR%"

if "%SQLITE_INSTALL_METHOD%"=="" (
    if not "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="" (
        set "SQLITE_INSTALL_METHOD=%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"
    ) else (
        set "SQLITE_INSTALL_METHOD=libscript_native"
    )
)

if /i "%ACTION%"=="ls" (call :action_ls & exit /b !errorlevel!)
if /i "%ACTION%"=="ls-remote" (call :action_ls_remote & exit /b !errorlevel!)
if /i "%ACTION%"=="stage-benchmark-inputs" (call :action_stage_bench & exit /b !errorlevel!)
if /i "%ACTION%"=="run-sql-regression" (call :action_sql_regression & exit /b !errorlevel!)
if /i "%ACTION%"=="use" (call :action_use & exit /b !errorlevel!)
if /i "%ACTION%"=="download" (call :action_download & exit /b !errorlevel!)
if /i "%ACTION%"=="install" (call :action_install & exit /b !errorlevel!)
if /i "%ACTION%"=="uninstall" (call :action_uninstall & exit /b !errorlevel!)
if /i "%ACTION%"=="start" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="stop" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="restart" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="status" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="health" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="logs" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="up" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="down" (call :action_service & exit /b !errorlevel!)
if /i "%ACTION%"=="install-service" (call :action_install_service & exit /b !errorlevel!)
if /i "%ACTION%"=="uninstall-service" (call :action_uninstall_service & exit /b !errorlevel!)
goto :action_install

REM ## action_ls
REM Lists locally installed SQLite versions under LIBSCRIPT_HOME.
:action_ls
if exist "%LIBSCRIPT_HOME%\sqlite" dir /b "%LIBSCRIPT_HOME%\sqlite"
exit /b 0

REM ## action_ls_remote
REM Lists remote SQLite release versions.
:action_ls_remote
echo 3.45.3
echo 3.46.0
echo 3.46.1
exit /b 0

REM ## action_stage_bench
REM Stages SQLite amalgamation benchmark inputs on Windows.
:action_stage_bench
set "_ST_DIR=%SQLITE_STAGE_DIR%"
if "!_ST_DIR!"=="" set "_ST_DIR=!LIBSCRIPT_ROOT_DIR!\cache\benchmarks\sqlite-%EXACT_VERSION%"
if not exist "!_ST_DIR!" mkdir "!_ST_DIR!"
echo {"version":"%EXACT_VERSION%","stage_dir":"!_ST_DIR:\=/!"}
exit /b 0

REM ## action_sql_regression
REM Runs relational SQL integrity checks against SQLITE_BIN on Windows.
:action_sql_regression
set "_SQ_BIN=%SQLITE_BIN%"
if "!_SQ_BIN!"=="" set "_SQ_BIN=sqlite3"
"!_SQ_BIN!" ":memory:" "CREATE TABLE t(x INT); INSERT INTO t VALUES(1),(2); SELECT SUM(x) FROM t;"
exit /b !errorlevel!

REM ## action_use
REM Activates the specified SQLite version junction.
:action_use
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "sqlite" "default" "%EXACT_VERSION%"
exit /b 0

REM ## action_download
REM Downloads the SQLite amalgamation or prebuilt archive into the local offline cache.
:action_download
if not exist "%DOWNLOAD_DIR%\sqlite" mkdir "%DOWNLOAD_DIR%\sqlite"
if /i "%SQLITE_INSTALL_METHOD%"=="from-source" (
    set "_dl_url=%SQLITE_AMALGAMATION_URL%"
    if "!_dl_url!"=="" set "_dl_url=https://www.sqlite.org/2024/sqlite-amalgamation-3460100.zip"
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_dl_url!" "%DOWNLOAD_DIR%\sqlite\sqlite-amalgamation-3460100.zip"
    exit /b !errorlevel!
)
set "_dl_url=%SQLITE_DOWNLOAD_URL%"
if "!_dl_url!"=="" set "_dl_url=https://www.sqlite.org/2024/sqlite-tools-win-x64-3460100.zip"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_dl_url!" "%DOWNLOAD_DIR%\sqlite\sqlite-tools-%EXACT_VERSION%.zip"
exit /b !errorlevel!

REM ## action_install
REM Routes SQLite installation to Mode 1 (package manager), Mode 2/3 (from-source amalgamation), or prebuilt binary.
:action_install
if not "%SQLITE_BUILD_TOOLCHAIN%"=="" if /i not "%SQLITE_BUILD_TOOLCHAIN%"=="default" (call :build_sqlite_from_source & exit /b !errorlevel!)
if not "%SQLITE_COMPILER%"=="" if /i not "%SQLITE_COMPILER%"=="default" (call :build_sqlite_from_source & exit /b !errorlevel!)
if not "%LIBSCRIPT_BUILD_TOOLCHAIN%"=="" if /i not "%LIBSCRIPT_BUILD_TOOLCHAIN%"=="default" (call :build_sqlite_from_source & exit /b !errorlevel!)
if /i "%SQLITE_INSTALL_METHOD%"=="from-source" (call :build_sqlite_from_source & exit /b !errorlevel!)
if /i "%SQLITE_INSTALL_METHOD%"=="system" (call :install_sqlite_via_pkg_mgr & exit /b !errorlevel!)
if /i "%SQLITE_INSTALL_METHOD%"=="winget" (call :install_sqlite_via_pkg_mgr & exit /b !errorlevel!)
if /i "%SQLITE_INSTALL_METHOD%"=="choco" (call :install_sqlite_via_pkg_mgr & exit /b !errorlevel!)
if /i "%SQLITE_INSTALL_METHOD%"=="scoop" (call :install_sqlite_via_pkg_mgr & exit /b !errorlevel!)
if /i "%SQLITE_INSTALL_METHOD%"=="vcpkg" (call :install_sqlite_via_pkg_mgr & exit /b !errorlevel!)

set "TARGET_DIR=%LIBSCRIPT_HOME%\sqlite\%EXACT_VERSION%"
if exist "%TARGET_DIR%\bin\sqlite3.exe" (
    echo [INFO] sqlite %EXACT_VERSION% is already installed at %TARGET_DIR%.
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "sqlite" "default" "%EXACT_VERSION%"
    exit /b 0
)
if not exist "%TARGET_DIR%\bin" mkdir "%TARGET_DIR%\bin"
set "_win_url=%SQLITE_DOWNLOAD_URL%"
if "!_win_url!"=="" set "_win_url=https://www.sqlite.org/2024/sqlite-tools-win-x64-3460100.zip"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_win_url!" "%DOWNLOAD_DIR%\sqlite\sqlite-tools-%EXACT_VERSION%.zip"
tar -xf "%DOWNLOAD_DIR%\sqlite\sqlite-tools-%EXACT_VERSION%.zip" -C "%TARGET_DIR%\bin"
for /d %%D in ("%TARGET_DIR%\bin\sqlite-tools-*") do (
    if exist "%%~fD\sqlite3.exe" (
        move /y "%%~fD\*" "%TARGET_DIR%\bin" >nul 2>&1
        rmdir "%%~fD" >nul 2>&1
    )
)
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "sqlite" "%SQLITE_VERSION%" "%EXACT_VERSION%"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "sqlite" "default" "%EXACT_VERSION%"
exit /b 0

REM ## install_sqlite_via_pkg_mgr
REM Installs SQLite on Windows via the selected package manager (winget, choco, scoop, vcpkg).
:install_sqlite_via_pkg_mgr
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_depends "sqlite"
exit /b !errorlevel!

REM ## build_sqlite_from_source
REM Compiles the SQLite C amalgamation from source on Windows using the resolved C toolchain.
:build_sqlite_from_source
call "!LIBSCRIPT_ROOT_DIR!\engine\common\source_builder.cmd" :libscript_resolve_build_toolchain "sqlite" "%EXACT_VERSION%"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\source_builder.cmd" :libscript_check_source_build_idempotency "sqlite" "%EXACT_VERSION%" "sqlite3.exe"
if "!errorlevel!" equ "0" exit /b 0

set "_amal_url=%SQLITE_AMALGAMATION_URL%"
if "!_amal_url!"=="" set "_amal_url=https://www.sqlite.org/2024/sqlite-amalgamation-3460100.zip"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\source_builder.cmd" :libscript_fetch_and_extract_source "sqlite" "!_amal_url!" ""
call "!LIBSCRIPT_ROOT_DIR!\engine\common\source_builder.cmd" :libscript_execute_source_build "custom" "!LIBSCRIPT_EXTRACTED_SRC_DIR!"

if /i "!LIBSCRIPT_RESOLVED_CC_BIN!"=="cl" (
    cl /O2 /Fe:"!LIBSCRIPT_BUILD_TARGET_DIR!\bin\sqlite3.exe" "!LIBSCRIPT_EXTRACTED_SRC_DIR!\shell.c" "!LIBSCRIPT_EXTRACTED_SRC_DIR!\sqlite3.c"
) else (
    "!LIBSCRIPT_RESOLVED_CC_BIN!" -O2 -DSQLITE_ENABLE_MATH_FUNCTIONS -DSQLITE_ENABLE_FTS5 -DSQLITE_ENABLE_RTREE "!LIBSCRIPT_EXTRACTED_SRC_DIR!\shell.c" "!LIBSCRIPT_EXTRACTED_SRC_DIR!\sqlite3.c" -o "!LIBSCRIPT_BUILD_TARGET_DIR!\bin\sqlite3.exe"
)
copy /y "!LIBSCRIPT_EXTRACTED_SRC_DIR!\sqlite3.h" "!LIBSCRIPT_BUILD_TARGET_DIR!\include\sqlite3.h" >nul 2>&1
call "!LIBSCRIPT_ROOT_DIR!\engine\common\source_builder.cmd" :libscript_emit_build_metrics "sqlite" "%EXACT_VERSION%" "!LIBSCRIPT_BUILD_TARGET_DIR!\bin\sqlite3.exe" "-O2" ""
for %%D in ("!LIBSCRIPT_BUILD_TARGET_DIR!") do set "_leaf_dir=%%~nxD"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\versioning.cmd" :libscript_symlink_alias "sqlite" "default" "!_leaf_dir!"
exit /b 0

REM ## action_uninstall
REM Removes installed SQLite directories under LIBSCRIPT_HOME.
:action_uninstall
if exist "%LIBSCRIPT_HOME%\sqlite\%EXACT_VERSION%" rmdir /s /q "%LIBSCRIPT_HOME%\sqlite\%EXACT_VERSION%"
exit /b 0

REM ## action_service
REM Routes service daemon control actions (start, stop, restart, status) to the common handler.
:action_service
goto :action_install_service
REM ## action_install_service
REM Registers and configures the component as a persistent system service.
:action_install_service
goto :action_uninstall_service
REM ## action_uninstall_service
REM Stops and removes the registered system service for the component.
:action_uninstall_service
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\setup_base.cmd" :libscript_handle_generic_action "sqlite" "%ACTION%" "%SQLITE_VERSION%" "%SQLITE_INSTALL_METHOD%" "" "" "" "%LIBSCRIPT_HOME%\sqlite\%SQLITE_VERSION%\bin\sqlite.exe" "%LIBSCRIPT_HOME%\sqlite\%SQLITE_VERSION%"
exit /b !errorlevel!
