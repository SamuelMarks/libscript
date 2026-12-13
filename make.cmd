@echo off
REM # make.cmd
REM ## Overview
REM Entry point for common make tasks in Windows batch environment.
REM ## Usage
REM make.cmd <target> [component_name] Targets: test, local_tests_all, test_component, local_tests_toolchain, local_tests_languages, local_tests_databases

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
if "!LIBSCRIPT_USE_VAGRANT!"=="" set "LIBSCRIPT_USE_VAGRANT="

if "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if "%~1"=="-?" (call :show_help & exit /b !errorlevel!)

if "%~1"=="test" (call :local_tests_all & exit /b !errorlevel!)
if "%~1"=="local_tests_all" (call :local_tests_all & exit /b !errorlevel!)
if "%~1"=="test_component" (call :test_component %* & exit /b !errorlevel!)
if "%~1"=="local_tests_toolchain" (call :local_tests_toolchain & exit /b !errorlevel!)
if "%~1"=="local_tests_languages" (call :local_tests_languages & exit /b !errorlevel!)
if "%~1"=="local_tests_databases" (call :local_tests_databases & exit /b !errorlevel!)
if "%~1"=="audit" (call :audit & exit /b !errorlevel!)
if "%~1"=="update_results" (call :update_results & exit /b !errorlevel!)
if "%~1"=="register_bento_boxes" (call :register_bento_boxes & exit /b !errorlevel!)
if "%~1"=="test_canary_6os" (call :test_canary_6os & exit /b !errorlevel!)
if "%~1"=="test_matrix_6os" (call :test_matrix_6os & exit /b !errorlevel!)

echo Unknown target %1 >&2
echo Usage: make.cmd ^<target^> [component_name] >&2
exit /b 1

REM ## show_help
REM Displays available targets.
:show_help
echo Usage: make.cmd ^<target^> [component_name]
echo Targets: audit, update_results, register_bento_boxes, test_canary_6os, test_matrix_6os, test, local_tests_all, test_component, local_tests_toolchain, local_tests_languages, local_tests_databases
exit /b 0

REM ## audit
REM Executes the full static and behavioral standards audit suite.
:audit
where git >nul 2>&1
if not errorlevel 1 (
    if exist "%LIBSCRIPT_ROOT_DIR%\.git" (
        git -C "%LIBSCRIPT_ROOT_DIR%" config core.hooksPath .githooks >nul 2>&1
    )
)
call "%LIBSCRIPT_ROOT_DIR%\devtools\audit\audit_standards.cmd" --all
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\devtools\audit\audit_posix.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\devtools\audit\audit_tiers.cmd" --all
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\devtools\audit\audit_shellcheck.cmd" --all
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\devtools\audit\audit_cmd.cmd" --all
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\devtools\audit\audit_version_manager.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\devtools\audit\audit_schema_vars.cmd" --all
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\devtools\audit\audit_stacks.cmd" --strict
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\devtools\audit\doc_coverage.cmd" --strict
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_doc_coverage.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_vm_contract.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_global_var_hygiene.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_var_aliases_and_env_printer.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_os_info_matrix.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_pkg_mapper_parity.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_cli_arg_forwarding.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_rest_api.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_shellcheck_vm_and_hooks.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_win_cmd_rs_vm_and_hooks.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_cloud_experiment_lifecycle.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_experiment_harness.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_libtpu_experiments.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_win_port_experiments.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_edgcpp_backends_experiments.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_tfrc_guard.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_gcp_tpu_vm_qr_multihost.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_gemma_4_sql_matrix.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_tier1_languages_and_package_managers.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_tier1_data_and_server_components.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_tier1_utilities_security_logging_storage.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_tier15_2_3_system_orchestration_cloud.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_update_results.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_standards_remediation.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\test_win_dos_component_pm.cmd"
exit /b %ERRORLEVEL%

REM ## update_results
REM Regenerates the tiered Supported Components tables in README.md and matrix_results.json.
:update_results
call "%LIBSCRIPT_ROOT_DIR%\tests\update_results.cmd" --json
exit /b %ERRORLEVEL%

REM ## register_bento_boxes
REM Registers all 6 target OS Vagrant boxes from ..\bento\builds\build_complete\.
:register_bento_boxes
call "%LIBSCRIPT_ROOT_DIR%\tests\register_bento_boxes.cmd"
exit /b %ERRORLEVEL%

REM ## test_canary_6os
REM Runs the 10 canary components across all 6 Vagrant OS VMs.
:test_canary_6os
call "%LIBSCRIPT_ROOT_DIR%\tests\run_omnios_tests.cmd" jq curl sqlite c cmake nodejs python rust postgres nginx
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\run_alpine_tests.cmd" jq curl sqlite c cmake nodejs python rust postgres nginx
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\run_debian_tests.cmd" jq curl sqlite c cmake nodejs python rust postgres nginx
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\run_rockylinux_tests.cmd" jq curl sqlite c cmake nodejs python rust postgres nginx
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\run_freebsd_tests.cmd" jq curl sqlite c cmake nodejs python rust postgres nginx
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\tests\run_windows_tests.cmd" jq curl sqlite c cmake nodejs python rust postgres nginx
if errorlevel 1 exit /b 1
exit /b 0

REM ## test_matrix_6os
REM Runs the full Vagrant 6-OS test matrix.
:test_matrix_6os
call "%LIBSCRIPT_ROOT_DIR%\tests\run_vagrant_matrix.cmd"
exit /b %ERRORLEVEL%

REM ## local_tests_all
REM Executes all local component tests via run_local_tests.cmd.
:local_tests_all
call "%LIBSCRIPT_ROOT_DIR%\tests\run_local_tests.cmd" all
exit /b

REM ## test_component
REM Executes installation and smoke tests for a single specified component.
:test_component
if "%~2"=="" (
    echo Usage: make.cmd test_component ^<component_name^> >&2
    exit /b 1
)
if "%LIBSCRIPT_USE_VAGRANT%"=="1" (
    call "%LIBSCRIPT_ROOT_DIR%\tests\run_local_tests.cmd" %2
    exit /b !ERRORLEVEL!
)
call "%LIBSCRIPT_ROOT_DIR%\libscript.cmd" install %2 latest
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\libscript.cmd" test %2
exit /b !ERRORLEVEL!

REM ## local_tests_toolchain
REM Executes local tests for all toolchain components.
:local_tests_toolchain
call "%LIBSCRIPT_ROOT_DIR%\tests\run_local_tests.cmd" toolchains
exit /b

REM ## local_tests_languages
REM Executes local tests for all programming language components.
:local_tests_languages
call "%LIBSCRIPT_ROOT_DIR%\tests\run_local_tests.cmd" languages
exit /b

REM ## local_tests_databases
REM Executes local tests for all database components.
:local_tests_databases
call "%LIBSCRIPT_ROOT_DIR%\tests\run_local_tests.cmd" databases
exit /b
