@echo off
REM # env.cmd
REM
REM ## Overview
REM Environment initialization for Python on Windows.
REM
REM ## Usage
REM Sets `PYTHON_VERSION` and `PYTHON_VENV`, adding them to PATH.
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
if "!UV_PYTHON_INSTALL_DIR!"=="" set "UV_PYTHON_INSTALL_DIR="
if "!PYTHONPATH!"=="" set "PYTHONPATH="
if "!LIBSCRIPT_FORCE_PYTHONHOME!"=="" set "LIBSCRIPT_FORCE_PYTHONHOME="
if "!PYTHON_VENV!"=="" set "PYTHON_VENV="
if "!VIRTUAL_ENV!"=="" set "VIRTUAL_ENV="
REM wincheck disable=CMD2013
set "CALLER_SCRIPT_DIR=%SCRIPT_DIR%"
call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" "python"

if "%LIBSCRIPT_HOME%"=="" (
    set "LIBSCRIPT_BASE_DIR=%USERPROFILE%\.libscript"
) else (
    set "LIBSCRIPT_BASE_DIR=%LIBSCRIPT_HOME%"
)
if "%PYTHON_VERSION%"=="" set "PYTHON_VERSION=latest"
if /i "%PYTHON_VERSION%"=="latest" (
    if exist "%LIBSCRIPT_BASE_DIR%\python\default" (
        set "PYTHON_VERSION=default"
    ) else if exist "%LIBSCRIPT_BASE_DIR%\python\latest" (
        set "PYTHON_VERSION=latest"
    ) else if exist "%LIBSCRIPT_BASE_DIR%\python\3.12" (
        set "PYTHON_VERSION=3.12"
    ) else if exist "%LIBSCRIPT_BASE_DIR%\python\3.11.9" (
        set "PYTHON_VERSION=3.11.9"
    ) else (
        set "PYTHON_VERSION=3.12"
    )
)
set "_PY_DIR=%LIBSCRIPT_BASE_DIR%\python\%PYTHON_VERSION%"
set "_NEW_PATH=!PATH!"
call :prepend_new_path "!_PY_DIR!\Scripts"
call :prepend_new_path "!_PY_DIR!\bin"
call :prepend_new_path "!_PY_DIR!"

for %%U in ("%UV_PYTHON_INSTALL_DIR%" "%APPDATA%\uv\python" "%LOCALAPPDATA%\uv\python") do (
    if not "%%~U"=="" if exist "%%~U" (
        for /d %%P in ("%%~U\cpython-%PYTHON_VERSION%*") do (
            if exist "%%~fP\Scripts" call :prepend_new_path "%%~fP\Scripts"
            if exist "%%~fP" call :prepend_new_path "%%~fP"
        )
    )
)

set "_NEW_PYPATH=!PYTHONPATH!"
set "PYTHONHOME="
set "_DO_PY_HOME=0"
if "%LIBSCRIPT_FORCE_PYTHONHOME%"=="1" (
    if "%PYTHON_VENV%"=="" (
        if "%VIRTUAL_ENV%"=="" (
            if exist "!_PY_DIR!\Lib\encodings" set "_DO_PY_HOME=1"
        )
    )
)
if "!_DO_PY_HOME!"=="1" (
    set "PYTHONHOME=!_PY_DIR!"
    call :prepend_new_pypath "!PYTHONHOME!\Lib\site-packages"
)

set "_NEW_VENV=%VIRTUAL_ENV%"
if not "%PYTHON_VENV%"=="" (
    call :prepend_new_path "%PYTHON_VENV%"
    call :prepend_new_path "%PYTHON_VENV%\Scripts"
    set "_NEW_VENV=%PYTHON_VENV%"
    set "PYTHONHOME="
)
goto :export_env

REM ## prepend_new_path
REM Idempotently prepends a directory to _NEW_PATH if not already present.
:prepend_new_path
if "%~1"=="" exit /b 0
echo ";%_NEW_PATH%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 set "_NEW_PATH=%~1;!_NEW_PATH!"
exit /b 0

REM ## prepend_new_pypath
REM Idempotently prepends a directory to _NEW_PYPATH if not already present.
:prepend_new_pypath
if "%~1"=="" exit /b 0
echo ";%_NEW_PYPATH%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 (
    if "!_NEW_PYPATH!"=="" (
        set "_NEW_PYPATH=%~1"
    ) else (
        set "_NEW_PYPATH=%~1;!_NEW_PYPATH!"
    )
)
exit /b 0

REM ## export_env
REM Exports environment modifications to the caller scope.
:export_env
endlocal & set "PYTHON_VERSION=%PYTHON_VERSION%" & set "LIBSCRIPT_HOME=%LIBSCRIPT_BASE_DIR%" & set "LIBSCRIPT_BASE_DIR=%LIBSCRIPT_BASE_DIR%" & set "PYTHONHOME=%PYTHONHOME%" & set "PYTHONPATH=%_NEW_PYPATH%" & set "VIRTUAL_ENV=%_NEW_VENV%" & set "PATH=%_NEW_PATH%"
exit /b 0
