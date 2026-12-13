@echo off
REM # env.cmd
REM ## Overview
REM Environment configuration for the EDG C/C++ Compiler Frontend (edgcpp) on Windows.
REM ## Usage
REM call _lib\languages\edgcpp\env.cmd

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

if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
set "_edg_home=%LIBSCRIPT_HOME%\edgcpp\default"
if not exist "!_edg_home!" set "_edg_home=%LIBSCRIPT_HOME%\edgcpp\7.0.2"
if not exist "!_edg_home!" set "_edg_home=%LIBSCRIPT_HOME%\edgcpp\7.0.1"
set "_edg_rt_lib=!_edg_home!\lib\libedg.a"
if not exist "!_edg_rt_lib!" if exist "!_edg_home!\lib\libedg_gcc_eh_rt.a" set "_edg_rt_lib=!_edg_home!\lib\libedg_gcc_eh_rt.a"
set "_CAND_P=!_edg_home!\bin"
echo ";%PATH%;" | findstr /I /C:";%_CAND_P%;" >nul 2>&1
if errorlevel 1 set "PATH=!_CAND_P!;!PATH!"
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "edgcpp"
endlocal & (
    set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%"
    REM wincheck disable=CMD2013
    set "EDGCPP_HOME=%_edg_home%"
    REM wincheck disable=CMD2013
    set "CPFE_BIN=%_edg_home%\bin\cpfe.exe"
    REM wincheck disable=CMD2013
    set "CPFE_CP_BIN=%_edg_home%\bin\cpfe-cp.exe"
    REM wincheck disable=CMD2013
    set "EDG_RT_LIB=%_edg_rt_lib%"
    REM wincheck disable=CMD2013
    set "EDGCPP_RT_LIB=%_edg_rt_lib%"
    REM wincheck disable=CMD2013
    set "CC=%SCRIPT_DIR%\edgcpp_wrapper.cmd"
    REM wincheck disable=CMD2013
    set "CXX=%SCRIPT_DIR%\edgcpp_wrapper.cmd"
    REM wincheck disable=CMD2013
    set "HOSTCC=%SCRIPT_DIR%\edgcpp_wrapper.cmd"
    REM wincheck disable=CMD2013
    set "CC_BACKEND=edgcpp"
    REM wincheck disable=CMD2013
    set "CXX_BACKEND=edgcpp"
    REM wincheck disable=CMD2013
    set "EDGCPP_LOG_FILE=%LIBSCRIPT_HOME%\edgcpp\compile_events.jsonl"
    set "PATH=%PATH%"
)
exit /b 0
