@echo off
REM # env.cmd
REM ## Overview
REM Environment initialization for Ollama on Windows.
REM ## Usage
REM Sets up default environment variables for Ollama.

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

if "%OLLAMA_INSTALL_METHOD%"=="" set "OLLAMA_INSTALL_METHOD=libscript_native"
if "%OLLAMA_VERSION%"=="" set "OLLAMA_VERSION=latest"
if "%OLLAMA_HOST%"=="" set "OLLAMA_HOST=http://127.0.0.1:11434"
if "%OLLAMA_NUM_PARALLEL%"=="" set "OLLAMA_NUM_PARALLEL=1"
if "%OLLAMA_MAX_LOADED_MODELS%"=="" set "OLLAMA_MAX_LOADED_MODELS=1"
if "%OLLAMA_FLASH_ATTENTION%"=="" set "OLLAMA_FLASH_ATTENTION=0"
if "%OLLAMA_KV_CACHE_TYPE%"=="" set "OLLAMA_KV_CACHE_TYPE=f16"
if "%OLLAMA_CONTEXT_LENGTH%"=="" set "OLLAMA_CONTEXT_LENGTH=2048"
if "%OLLAMA_MAX_QUEUE%"=="" set "OLLAMA_MAX_QUEUE=16"
if "%OLLAMA_KEEP_ALIVE%"=="" set "OLLAMA_KEEP_ALIVE=10m"
if "%GGML_BACKEND_AMX%"=="" set "GGML_BACKEND_AMX=0"
where nvidia-smi >nul 2>&1
if errorlevel 1 (
    if "%OLLAMA_LLM_LIBRARY%"=="" set "OLLAMA_LLM_LIBRARY=cpu_avx2"
    if "%OLLAMA_NUM_GPU%"=="" set "OLLAMA_NUM_GPU=0"
)
if "%LIBSCRIPT_HOME%"=="" set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
if "%LIBSCRIPT_DATA_DIR%"=="" set "LIBSCRIPT_DATA_DIR=%LIBSCRIPT_HOME%\data"
set "_OL_DEF_MOUNT=%DATA_DISK_MOUNT%"
if "!_OL_DEF_MOUNT!"=="" set "_OL_DEF_MOUNT=%DATA_MOUNT_DIR%"
if "!_OL_DEF_MOUNT!"=="" set "_OL_DEF_MOUNT=/mnt/data"
if exist "!_OL_DEF_MOUNT!" (
    set "_OL_DEF_MODELS=!_OL_DEF_MOUNT!/ollama_models"
) else (
    set "_OL_DEF_MODELS=!LIBSCRIPT_DATA_DIR!\ollama\models"
)
if not "%OLLAMA_MODELS_DIR%"=="" (
    if not "%OLLAMA_MODELS_DIR:~0,1%"=="/" if not "%OLLAMA_MODELS_DIR:~0,1%"=="\" if not "%OLLAMA_MODELS_DIR:~1,1%"==":" set "OLLAMA_MODELS_DIR="
)
if "!OLLAMA_MODELS_DIR!"=="" (
    if not "%OLLAMA_MODELS%"=="" (
        if "%OLLAMA_MODELS:~0,1%"=="/" set "OLLAMA_MODELS_DIR=%OLLAMA_MODELS%"
        if "%OLLAMA_MODELS:~0,1%"=="\" set "OLLAMA_MODELS_DIR=%OLLAMA_MODELS%"
        if "%OLLAMA_MODELS:~1,1%"==":" set "OLLAMA_MODELS_DIR=%OLLAMA_MODELS%"
    )
)
if "!OLLAMA_MODELS_DIR!"=="" set "OLLAMA_MODELS_DIR=!_OL_DEF_MODELS!"
if "%OLLAMA_MODELS%"=="" set "OLLAMA_MODELS=!OLLAMA_MODELS_DIR!"
set "_CAND_P=%LIBSCRIPT_HOME%\ollama\%OLLAMA_VERSION%\bin"
echo ";%PATH%;" | findstr /I /C:";%_CAND_P%;" >nul 2>&1
if errorlevel 1 set "PATH=!_CAND_P!;!PATH!"
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "ollama"

endlocal & (
    set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%"
    set "OLLAMA_INSTALL_METHOD=%OLLAMA_INSTALL_METHOD%"
    set "OLLAMA_VERSION=%OLLAMA_VERSION%"
    set "OLLAMA_HOST=%OLLAMA_HOST%"
    set "OLLAMA_NUM_PARALLEL=%OLLAMA_NUM_PARALLEL%"
    set "OLLAMA_MAX_LOADED_MODELS=%OLLAMA_MAX_LOADED_MODELS%"
    set "OLLAMA_FLASH_ATTENTION=%OLLAMA_FLASH_ATTENTION%"
    set "OLLAMA_KV_CACHE_TYPE=%OLLAMA_KV_CACHE_TYPE%"
    set "OLLAMA_CONTEXT_LENGTH=%OLLAMA_CONTEXT_LENGTH%"
    set "OLLAMA_MAX_QUEUE=%OLLAMA_MAX_QUEUE%"
    set "OLLAMA_KEEP_ALIVE=%OLLAMA_KEEP_ALIVE%"
    set "GGML_BACKEND_AMX=%GGML_BACKEND_AMX%"
    set "OLLAMA_LLM_LIBRARY=%OLLAMA_LLM_LIBRARY%"
    set "OLLAMA_NUM_GPU=%OLLAMA_NUM_GPU%"
    set "OLLAMA_MODELS_DIR=%OLLAMA_MODELS_DIR%"
    set "OLLAMA_MODELS=%OLLAMA_MODELS%"
    set "PATH=%PATH%"
)
exit /b 0
