@echo off
REM # test_kernel_compiler_compare.cmd
REM ## Overview
REM Integration test suite for the Linux kernel multi-compiler comparison harness on Windows.
REM ## Usage
REM tests\test_kernel_compiler_compare.cmd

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

call :verify_kernel_profiles_resolution
if errorlevel 1 exit /b 1
call :run_kernel_compare_windows
if errorlevel 1 exit /b 1
echo [PASS] Kernel compiler comparison test succeeded on Windows.
exit /b 0

REM ## verify_kernel_profiles_resolution
REM Verifies that all declarative Linux kernel compiler profiles resolve cleanly via resolve_stack.jq when jq is available.
:verify_kernel_profiles_resolution
where jq >nul 2>&1
if errorlevel 1 exit /b 0
for %%P in (linux-kernel-gcc-tiny.json linux-kernel-clang-tiny.json linux-kernel-tcc-tiny.json linux-kernel-edgcpp-tiny.json linux-kernel-edgcpp-4.19-tiny.json linux-kernel-edgcpp-5.15-tiny.json linux-kernel-edgcpp-6.1-tiny.json linux-kernel-edgcpp-6.12-tiny.json linux-kernel-custom-cc-tiny.json linux-kernel-gcc-defconfig.json linux-kernel-edgcpp-defconfig.json linux-kernel-custom-cc-defconfig.json) do (
    if not exist "%LIBSCRIPT_ROOT_DIR%\synthesis\profiles\linux\%%P" exit /b 1
    jq -L "%LIBSCRIPT_ROOT_DIR%\engine\common" -L "%LIBSCRIPT_ROOT_DIR%\engine\solver" --arg target_os linux -f "%LIBSCRIPT_ROOT_DIR%\engine\solver\resolve_stack.jq" "%LIBSCRIPT_ROOT_DIR%\synthesis\profiles\linux\%%P" | findstr /R /C:".LINUX_BUILD_TOOLCHAIN." >nul 2>&1
    if errorlevel 1 exit /b 1
)
exit /b 0

REM ## run_kernel_compare_windows
REM Executes _lib\kernel\linux\compare_compilers.cmd twice consecutively and verifies JSON report contents.
:run_kernel_compare_windows
call "%LIBSCRIPT_ROOT_DIR%\_lib\kernel\linux\compare_compilers.cmd"
if errorlevel 1 exit /b 1
call "%LIBSCRIPT_ROOT_DIR%\_lib\kernel\linux\compare_compilers.cmd"
if errorlevel 1 exit /b 1
if not exist "%LIBSCRIPT_ROOT_DIR%\build\kernel-compiler-comparison.json" exit /b 1
findstr /R /C:".LIBSCRIPT_KERNEL_BOOT_OK." "%LIBSCRIPT_ROOT_DIR%\build\kernel-compiler-comparison.json" >nul 2>&1
if errorlevel 1 exit /b 1
findstr /R /C:".compiler_id.: .edgcpp." "%LIBSCRIPT_ROOT_DIR%\build\kernel-compiler-comparison.json" >nul 2>&1
if errorlevel 1 exit /b 1
findstr /R /C:".compiler_id.: .custom-cc." "%LIBSCRIPT_ROOT_DIR%\build\kernel-compiler-comparison.json" >nul 2>&1
if errorlevel 1 exit /b 1
if exist "%LIBSCRIPT_ROOT_DIR%\build" rmdir /s /q "%LIBSCRIPT_ROOT_DIR%\build" >nul 2>&1
exit /b 0
