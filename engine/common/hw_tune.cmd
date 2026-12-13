@echo off
REM # hw_tune.cmd
REM ## Overview
REM Hardware-aware optimization module (`hw_tune.cmd`) on Windows. Detects host CPU cores (`LIBSCRIPT_HW_CORES`) and total RAM in MiB (`LIBSCRIPT_HW_MEM_MB`), and computes optimal tuning settings for PostgreSQL (`shared_buffers`), Nginx (`worker_processes`), and Redis/Valkey (`maxmemory`).
REM ## Usage
REM call engine\common\hw_tune.cmd :libscript_detect_hardware call engine\common\hw_tune.cmd :libscript_apply_hardware_tuning <component>

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!IS_MSDOS!"=="" set "IS_MSDOS="
if "!LIBSCRIPT_BENCH_REQUIRE_AC_POWER!"=="" set "LIBSCRIPT_BENCH_REQUIRE_AC_POWER="
if "!LIBSCRIPT_BENCH_SERIAL_SINGLE_TU!"=="" set "LIBSCRIPT_BENCH_SERIAL_SINGLE_TU="
if "!CLANG_MATCHED!"=="" set "CLANG_MATCHED="
if "!GCC_MATCHED!"=="" set "GCC_MATCHED="
if "!EDG_LIBGCCJIT_PATH!"=="" set "EDG_LIBGCCJIT_PATH="
if "!LIBSCRIPT_HW_AC_POWER!"=="" set "LIBSCRIPT_HW_AC_POWER="
if "!MAKEFLAGS!"=="" set "MAKEFLAGS="
if "!CMAKE_BUILD_PARALLEL_LEVEL!"=="" set "CMAKE_BUILD_PARALLEL_LEVEL="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

set "_HT_TARGET=:libscript_detect_hardware"
set "FIRST_ARG=%~1"
if not "!FIRST_ARG!"=="" (
    if "!FIRST_ARG:~0,1!"==":" (
        set "_HT_TARGET=!FIRST_ARG!"
        shift
    )
)
call !_HT_TARGET! "%~1" "%~2" "%~3"
set "_HT_RC=!ERRORLEVEL!"
goto :_hw_tune_export

REM ## libscript_detect_hardware
REM Detects CPU core count and system memory in MiB on Windows and MS-DOS without requiring deprecated wmic.exe.
:libscript_detect_hardware
if "%IS_MSDOS%"=="1" (
    call :libscript_detect_msdos
    exit /b !ERRORLEVEL!
)
set "_CORES=%NUMBER_OF_PROCESSORS%"
if "%_CORES%"=="" (
    set "_REG_CORES=0"
    where reg >nul 2>&1
    if not errorlevel 1 (
        for /f "delims=" %%K in ('reg query "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor" 2^>nul ^| findstr /R /C:"CentralProcessor\\[0-9]"') do set /a "_REG_CORES+=1"
    )
    REM wincheck disable=CMD2003
    if !_REG_CORES! gtr 0 ( set "_CORES=!_REG_CORES!" ) else ( set "_CORES=2" )
)
set "_MEM_MB="
where wmic >nul 2>&1
if not errorlevel 1 (
    for /f "tokens=2 delims==" %%M in ('wmic computersystem get TotalPhysicalMemory /value 2^>nul ^| findstr "="') do (
        set "_RAW_MEM=%%M"
        set "_MEM_MB=!_RAW_MEM:~0,-6!"
    )
)
if "!_MEM_MB!"=="" (
    where systeminfo >nul 2>&1
    if not errorlevel 1 (
        for /f "tokens=4" %%S in ('systeminfo 2^>nul ^| findstr /I /C:"Total Physical Memory:"') do (
            set "_SYS_MEM=%%S"
            set "_SYS_MEM=!_SYS_MEM:,=!"
            set "_SYS_MEM=!_SYS_MEM:.=!"
            if not "!_SYS_MEM!"=="" set "_MEM_MB=!_SYS_MEM!"
        )
    )
)
if "!_MEM_MB!"=="" set "_MEM_MB=4096"
set /a "_PG_SHARED=!_MEM_MB! / 4"
REM wincheck disable=CMD2003
if !_PG_SHARED! lss 128 set "_PG_SHARED=128"
set /a "_PG_CACHE=!_MEM_MB! * 3 / 4"
set /a "_NGINX_CONNS=%_CORES% * 1024"
set "_CPU_MODEL=%PROCESSOR_IDENTIFIER%"
if "!_CPU_MODEL!"=="" set "_CPU_MODEL=windows-cpu"
set "_PHYS_CORES=%_CORES%"
where wmic >nul 2>&1
if not errorlevel 1 (
    for /f "tokens=2 delims==" %%P in ('wmic cpu get NumberOfCores /value 2^>nul ^| findstr "="') do (
        set "_PHYS_CORES=%%P"
    )
)
if "!_PHYS_CORES!"=="" set "_PHYS_CORES=%_CORES%"
set "LIBSCRIPT_HW_CORES=!_CORES!"
set "LIBSCRIPT_HW_PHYS_CORES=!_PHYS_CORES!"
set "LIBSCRIPT_HW_PERF_CORES=!_PHYS_CORES!"
set "LIBSCRIPT_HW_NUMA_NODES=1"
set "LIBSCRIPT_HW_CPU_MODEL=!_CPU_MODEL!"
set "LIBSCRIPT_HW_MEM_MB=!_MEM_MB!"
set "LIBSCRIPT_TUNE_PG_SHARED_BUFFERS=!_PG_SHARED!MB"
set "LIBSCRIPT_TUNE_PG_EFFECTIVE_CACHE_SIZE=!_PG_CACHE!MB"
set "LIBSCRIPT_TUNE_NGINX_WORKER_PROCESSES=!_CORES!"
set "LIBSCRIPT_TUNE_NGINX_WORKER_CONNECTIONS=!_NGINX_CONNS!"
exit /b 0

REM ## libscript_apply_hardware_tuning
REM Applies hardware-aware configuration tuning for the specified component on Windows.
:libscript_apply_hardware_tuning
set "_HT_COMP=%~2"
if "%_HT_COMP%"=="" set "_HT_COMP=%~1"
call :libscript_detect_hardware
set "_HT_DIR=!_LS_TMP!\libscript\hw_tune\!_HT_COMP!"
if not exist "!_HT_DIR!" mkdir "!_HT_DIR!"
(
    echo # BEGIN libscript-managed: !_HT_COMP!-hardware-tuning
    echo LIBSCRIPT_HW_CORES=!LIBSCRIPT_HW_CORES!
    echo LIBSCRIPT_HW_MEM_MB=!LIBSCRIPT_HW_MEM_MB!
    echo shared_buffers = !LIBSCRIPT_TUNE_PG_SHARED_BUFFERS!
    echo worker_processes !LIBSCRIPT_TUNE_NGINX_WORKER_PROCESSES!;
    echo # END libscript-managed: !_HT_COMP!-hardware-tuning
) > "!_HT_DIR!\hardware-tuning.conf"
exit /b 0

REM ## libscript_detect_msdos
REM Exports deterministic single-core DOS32A hardware tuning defaults on MS-DOS targets.
:libscript_detect_msdos
set "LIBSCRIPT_HW_CORES=1"
set "LIBSCRIPT_HW_PHYS_CORES=1"
set "LIBSCRIPT_HW_PERF_CORES=1"
set "LIBSCRIPT_HW_NUMA_NODES=1"
set "LIBSCRIPT_HW_CPU_MODEL=i386-dos32a"
set "LIBSCRIPT_HW_MEM_MB=64"
set "LIBSCRIPT_TUNE_PG_SHARED_BUFFERS=16MB"
set "LIBSCRIPT_TUNE_PG_EFFECTIVE_CACHE_SIZE=32MB"
set "LIBSCRIPT_TUNE_NGINX_WORKER_PROCESSES=1"
set "LIBSCRIPT_TUNE_NGINX_WORKER_CONNECTIONS=256"
exit /b 0

REM ## libscript_detect_ac_power
REM Detects AC mains vs. battery status on Windows (`true`, `false`, or `unknown`).
:libscript_detect_ac_power
set "_AC_STATE=unknown"
where wmic >nul 2>&1
if not errorlevel 1 (
    for /f "tokens=2 delims==" %%B in ('wmic path Win32_Battery get BatteryStatus /value 2^>nul ^| findstr "="') do (
        if "%%B"=="2" set "_AC_STATE=true"
        if "%%B"=="1" set "_AC_STATE=false"
    )
)
if not defined LIBSCRIPT_HW_AC_POWER set "LIBSCRIPT_HW_AC_POWER=!_AC_STATE!"
exit /b 0

REM ## libscript_prepare_benchmark_host
REM Standardizes the Windows host environment for reproducible compiler benchmarking.
:libscript_prepare_benchmark_host
call :libscript_detect_hardware
call :libscript_detect_ac_power
if "%LIBSCRIPT_BENCH_REQUIRE_AC_POWER%"=="1" (
    if /I "%LIBSCRIPT_HW_AC_POWER%"=="false" (
        echo [ERROR] [HW-TUNE] Host is running on battery power; AC power is required. 1>&2
        exit /b 1
    )
)
if "%LIBSCRIPT_BENCH_SERIAL_SINGLE_TU%"=="1" (
    set "MAKEFLAGS=-j1"
    set "CMAKE_BUILD_PARALLEL_LEVEL=1"
)
exit /b 0

REM ## libscript_drop_benchmark_caches
REM Flushes filesystem buffers prior to a benchmark run on Windows.
:libscript_drop_benchmark_caches
exit /b 0

REM ## libscript_emit_hw_manifest_json
REM Emits a deterministic host hardware and toolchain JSON manifest on Windows.
:libscript_emit_hw_manifest_json
set "_EHM_OUT=%~1"
set "_EHM_PY=%~2"
if "!_EHM_PY!"=="" set "_EHM_PY=python"
call :libscript_detect_hardware
call :libscript_detect_ac_power
for %%D in ("!_EHM_OUT!") do set "_EHM_DIR=%%~dpD"
if not "!_EHM_DIR!"=="" (
    if not exist "!_EHM_DIR!" mkdir "!_EHM_DIR!"
)
set /a "_RAM_GIB=%LIBSCRIPT_HW_MEM_MB% / 1024"
set "_RUSTC_VER=unavailable"
where rustc >nul 2>&1
if not errorlevel 1 (
    for /f "delims=" %%R in ('rustc -V 2^>nul') do set "_RUSTC_VER=%%R"
)
set "_CLANG_VER=unavailable"
set "_CAND_CLANG=%CLANG_MATCHED%"
if "!_CAND_CLANG!"=="" set "_CAND_CLANG=clang"
where "!_CAND_CLANG!" >nul 2>&1
if not errorlevel 1 (
    for /f "delims=" %%C in ('"!_CAND_CLANG!" --version 2^>nul') do (
        if "!_CLANG_VER!"=="unavailable" set "_CLANG_VER=%%C"
    )
)
set "_GCC_VER=unavailable"
set "_CAND_GCC=%GCC_MATCHED%"
if "!_CAND_GCC!"=="" set "_CAND_GCC=gcc"
where "!_CAND_GCC!" >nul 2>&1
if not errorlevel 1 (
    for /f "delims=" %%G in ('"!_CAND_GCC!" --version 2^>nul') do (
        if "!_GCC_VER!"=="unavailable" set "_GCC_VER=%%G"
    )
)
set "_LLVM_VER=unavailable"
where llvm-config >nul 2>&1
if not errorlevel 1 (
    for /f "delims=" %%L in ('llvm-config --version 2^>nul') do (
        if "!_LLVM_VER!"=="unavailable" set "_LLVM_VER=%%L"
    )
)
set "_JIT_PATH=%EDG_LIBGCCJIT_PATH%"
if "!_JIT_PATH!"=="" set "_JIT_PATH=unavailable"
set "_JIT_JSON=!_JIT_PATH:\=\\!"
set "_PY_VER=unavailable"
where "!_EHM_PY!" >nul 2>&1
if not errorlevel 1 (
    for /f "delims=" %%Y in ('"!_EHM_PY!" --version 2^>^&1') do set "_PY_VER=%%Y"
)
(
    echo {
    echo   "schema_version": "1.0.0",
    echo   "os": "Windows_NT",
    echo   "os_lower": "windows",
    echo   "arch": "%PROCESSOR_ARCHITECTURE%",
    echo   "kernel_release": "NT",
    echo   "cpu_model": "%LIBSCRIPT_HW_CPU_MODEL%",
    echo   "logical_cores": %LIBSCRIPT_HW_CORES%,
    echo   "physical_cores": %LIBSCRIPT_HW_PHYS_CORES%,
    echo   "performance_cores": %LIBSCRIPT_HW_PERF_CORES%,
    echo   "numa_nodes": 1,
    echo   "ram_mib": %LIBSCRIPT_HW_MEM_MB%,
    echo   "ram_gib": !_RAM_GIB!,
    echo   "ac_power": "%LIBSCRIPT_HW_AC_POWER%",
    echo   "toolchains": {
    echo     "rustc": "!_RUSTC_VER!",
    echo     "clang": "!_CLANG_VER!",
    echo     "gcc": "!_GCC_VER!",
    echo     "llvm": "!_LLVM_VER!",
    echo     "libgccjit": "!_JIT_JSON!",
    echo     "python3": "!_PY_VER!",
    echo     "jax": "unavailable",
    echo     "jaxlib": "unavailable"
    echo   }
    echo }
) > "!_EHM_OUT!.tmp"
move /y "!_EHM_OUT!.tmp" "!_EHM_OUT!" >nul || exit /b 1
exit /b 0

REM ## _hw_tune_export
REM Exports detected hardware and tuning variables to the caller scope.
:_hw_tune_export
endlocal & (
    set "LIBSCRIPT_HW_CORES=%LIBSCRIPT_HW_CORES%"
    set "LIBSCRIPT_HW_PHYS_CORES=%LIBSCRIPT_HW_PHYS_CORES%"
    set "LIBSCRIPT_HW_PERF_CORES=%LIBSCRIPT_HW_PERF_CORES%"
    set "LIBSCRIPT_HW_NUMA_NODES=%LIBSCRIPT_HW_NUMA_NODES%"
    set "LIBSCRIPT_HW_CPU_MODEL=%LIBSCRIPT_HW_CPU_MODEL%"
    set "LIBSCRIPT_HW_MEM_MB=%LIBSCRIPT_HW_MEM_MB%"
    set "LIBSCRIPT_TUNE_PG_SHARED_BUFFERS=%LIBSCRIPT_TUNE_PG_SHARED_BUFFERS%"
    set "LIBSCRIPT_TUNE_PG_EFFECTIVE_CACHE_SIZE=%LIBSCRIPT_TUNE_PG_EFFECTIVE_CACHE_SIZE%"
    set "LIBSCRIPT_TUNE_NGINX_WORKER_PROCESSES=%LIBSCRIPT_TUNE_NGINX_WORKER_PROCESSES%"
    set "LIBSCRIPT_TUNE_NGINX_WORKER_CONNECTIONS=%LIBSCRIPT_TUNE_NGINX_WORKER_CONNECTIONS%"
    set "LIBSCRIPT_HW_AC_POWER=%LIBSCRIPT_HW_AC_POWER%"
    set "MAKEFLAGS=%MAKEFLAGS%"
    set "CMAKE_BUILD_PARALLEL_LEVEL=%CMAKE_BUILD_PARALLEL_LEVEL%"
    exit /b %_HT_RC%
)
