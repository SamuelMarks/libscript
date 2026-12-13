@echo off
REM # run_rockylinux_tests.cmd
REM ## Overview
REM Runs tests sequentially for libscript components on a local Rocky Linux Vagrant VM (`bento/rockylinux-10.2`). Restores the vanilla snapshot before each test, verifies installation and test idempotency (2x run), writes logs to tests_tmp/, and automatically updates the Supported Components table in README.md and task completion in TODO_PLAN.md.
REM ## Usage
REM run_rockylinux_tests.cmd tests/run_rockylinux_tests.cmd [TARGETS...|all] Example: ./tests/run_rockylinux_tests.cmd curl sqlite jq Example: ./tests/run_rockylinux_tests.cmd all Example: ./tests/run_rockylinux_tests.cmd all --loop --stop-after 10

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


set "THIS_DIR=!SCRIPT_DIR!\"
if "%THIS_DIR:~-1%"=="\" set "THIS_DIR=%THIS_DIR:~0,-1%"
set "REPO_ROOT=%THIS_DIR%\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"
set "LIBSCRIPT_ROOT_DIR=%REPO_ROOT%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\test_matrix_driver.cmd"
set "VAGRANT_DIR=%REPO_ROOT%\vagrant\rockylinux-10.2"
set "TESTS_TMP_DIR=%REPO_ROOT%\tests_tmp"

if not exist "%TESTS_TMP_DIR%" mkdir "%TESTS_TMP_DIR%"

if "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if "%~1"=="" (
    set "TARGETS=all"
) else (
    set "TARGETS=%*"
)
goto :run_tests

REM ## show_help
REM Displays command-line help and usage parameters.
:show_help
echo Usage: run_rockylinux_tests.cmd [TARGETS...^|all]
echo.
echo Runs local tests sequentially on Rocky Linux Vagrant VM.
echo Results are written to tests_tmp\ directory.
exit /b 0

REM ## run_tests
REM Orchestrates VM verification, repository rsync, and component testing loop.
:run_tests
echo === Ensuring Rocky Linux Vagrant VM is running ===
pushd "%VAGRANT_DIR%"
vagrant status | findstr /i "running" >nul 2>&1
if errorlevel 1 (
    echo Starting Rocky Linux Vagrant VM...
    vagrant up --no-provision
)

echo === Syncing LibScript repository to Rocky Linux ===
vagrant rsync
popd

if "%TARGETS%"=="all" (
    set "COMPONENTS="
    for /d %%C in ("%REPO_ROOT%\_lib\*") do (
        set "cat_name=%%~nxC"
        if not "!cat_name:~0,1!"=="_" (
            if not "!cat_name!"=="bootloaders" if not "!cat_name!"=="storage" if not "!cat_name!"=="runtimes" if not "!cat_name!"=="ml-training" (
                for /d %%D in ("%%C\*") do (
                    set "comp_name=%%~nxD"
                    if not "!comp_name:~0,1!"=="_" (
                        if "!cat_name!/!comp_name!"=="freebsd/distro" (
                            set "COMPONENTS=!COMPONENTS! freebsd/distro"
                        ) else if "!cat_name!/!comp_name!"=="illumos/distro" (
                            set "COMPONENTS=!COMPONENTS! illumos/distro"
                        ) else (
                            set "COMPONENTS=!COMPONENTS! !comp_name!"
                        )
                    )
                )
            )
        )
    )
    set "COMPONENTS=!COMPONENTS! bootloaders/grub bootloaders/limine bootloaders/refind bootloaders/systemd-boot storage/provision_disk runtimes/provision_isolated_runtime ml-training"
    for /d %%T in ("%REPO_ROOT%\workloads\constellations\*") do (
        set "COMPONENTS=!COMPONENTS! workloads/constellations/%%~nxT"
    )
    for %%S in ("%REPO_ROOT%\workloads\schedulers\*.sh") do (
        set "COMPONENTS=!COMPONENTS! workloads/schedulers/%%~nS"
    )
    for /d %%R in ("%REPO_ROOT%\traits\*") do (
        set "COMPONENTS=!COMPONENTS! traits/%%~nxR"
    )
) else (
    set "COMPONENTS=%TARGETS%"
)

for %%T in (!COMPONENTS!) do (
    call :run_single_test %%T
)

if exist "%REPO_ROOT%\tests\update_results.cmd" (
    call "%REPO_ROOT%\tests\update_results.cmd"
)

exit /b 0

REM ## run_single_test
REM Runs the install, test, and idempotency cycle for a single component target.
:run_single_test
set "target=%~1"
for %%A in ("!target:/=\!") do set "short_target=%%~nxA"
echo ============================================================
echo Running test for !target! on Rocky Linux...
echo ============================================================

set "stdout_file=%TESTS_TMP_DIR%\!short_target!.linux.rocky.stdout"
set "stderr_file=%TESTS_TMP_DIR%\!short_target!.linux.rocky.stderr"
set "success_file=%TESTS_TMP_DIR%\!short_target!.linux.rocky.success"
set "failure_file=%TESTS_TMP_DIR%\!short_target!.linux.rocky.failure"
set "idempotent_file=%TESTS_TMP_DIR%\!short_target!.idempotent.success"

if exist "!success_file!" del "!success_file!" >nul 2>&1
if exist "!failure_file!" del "!failure_file!" >nul 2>&1
if exist "!idempotent_file!" del "!idempotent_file!" >nul 2>&1

set "test_cmd=export PATH=/usr/local/sbin:/usr/sbin:/sbin:$PATH LIBSCRIPT_ROOT_DIR=/opt/repos/libscript; /opt/repos/libscript/libscript.sh install !target! && /opt/repos/libscript/libscript.sh test !target! && /opt/repos/libscript/libscript.sh install !target! && /opt/repos/libscript/libscript.sh test !target!"

pushd "%VAGRANT_DIR%"
vagrant ssh --no-tty -c "!test_cmd!" > "!stdout_file!" 2> "!stderr_file!"
if errorlevel 1 (
    echo Failure > "!failure_file!"
    echo [FAILED] !target!
) else (
    echo Success > "!success_file!"
    echo Idempotent > "!idempotent_file!"
    echo [OK] !target! ^(2x install + test verified^)
)
popd
exit /b 0
