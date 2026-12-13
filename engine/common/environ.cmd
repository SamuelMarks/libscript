@echo off
REM # environ.cmd
REM ## Overview
REM Provides utility subroutines to safely save and clear environment variables to/from a file (`:save_environment`, `:clear_environment`), and to parse JSON objects into batch/shell variable assignments (`:libscript_object2key_val`).
REM ## Usage
REM call "%LIBSCRIPT_ROOT_DIR%\engine\common\environ.cmd" :save_environment [out_file] call "%LIBSCRIPT_ROOT_DIR%\engine\common\environ.cmd" :libscript_object2key_val "<json>" "SET " """"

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if "%~1"=="" exit /b 0
set "_ENV_FN=%~1"
shift
set "_ENV_TARGET="
if /i "!_ENV_FN!"==":save_environment" set "_ENV_TARGET=:save_environment"
if /i "!_ENV_FN!"=="save_environment" set "_ENV_TARGET=:save_environment"
if /i "!_ENV_FN!"==":clear_environment" set "_ENV_TARGET=:clear_environment"
if /i "!_ENV_FN!"=="clear_environment" set "_ENV_TARGET=:clear_environment"
if /i "!_ENV_FN!"==":libscript_object2key_val" set "_ENV_TARGET=:libscript_object2key_val"
if /i "!_ENV_FN!"=="libscript_object2key_val" set "_ENV_TARGET=:libscript_object2key_val"
if /i "!_ENV_FN!"==":load_env" set "_ENV_TARGET=:load_env"
if /i "!_ENV_FN!"=="load_env" set "_ENV_TARGET=:load_env"
if "!_ENV_TARGET!"=="" exit /b 0
goto !_ENV_TARGET!

REM ## save_environment
REM Exports current environment variables as SET assignments to stdout or a target file.
:save_environment
set "_OUT_FILE=%~1"
if not "!_OUT_FILE!"=="" type nul > "!_OUT_FILE!"
for /f "delims=" %%L in ('set') do (
    for /f "tokens=1* delims==" %%A in ("%%L") do (
        if not "%%A"=="" (
            if "!_OUT_FILE!"=="" (
                echo SET "%%A=%%B"
            ) else (
                echo SET "%%A=%%B">> "!_OUT_FILE!"
            )
        )
    )
)
exit /b 0

REM ## load_env
REM Loads SET or KEY=VALUE lines from a specified file into the environment.
:load_env
set "_IN_FILE=%~1"
if exist "!_IN_FILE!" (
    for /f "usebackq tokens=1* delims==" %%A in ("!_IN_FILE!") do (
        set "_K=%%A"
        if not "!_K:~0,1!"=="#" (
            REM wincheck disable=CMD2013
            set "%%A=%%~B"
        )
    )
)
exit /b 0

REM ## libscript_object2key_val
REM Formats a JSON object into key-value assignment lines using jq.
:libscript_object2key_val
set "_OBJ=%~1"
set "_PREFIX=%~2"
set "_QUOTE=%~3"
if "!_PREFIX!"=="" set "_PREFIX=SET "
set "_USE_DQ=0"
if "!_QUOTE!"=="" set "_USE_DQ=1"
where jq >nul 2>&1
if errorlevel 1 exit /b 1
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!"
set "_ENV_IN=!_LS_TMP!\ls_env_o2kv_!RANDOM!_!RANDOM!.json"
>"!_ENV_IN!" echo.!_OBJ!
jq -r --arg prefix "!_PREFIX!" --arg q "!_QUOTE!" --arg dq "!_USE_DQ!" --arg one "1" --arg eq "=" "(if $dq == $one then ([34] | implode) else $q end) as $qf | to_entries[] | ($prefix + .key + $eq + $qf + (.value | tostring) + $qf)" "!_ENV_IN!"
set "_ENV_RC=!ERRORLEVEL!"
del /f /q "!_ENV_IN!" >nul 2>&1
exit /b !_ENV_RC!

REM ## clear_environment
REM Resets non-essential user environment variables while preserving system paths.
:clear_environment
endlocal & set "PATH=%SystemRoot%\system32;%SystemRoot%"
exit /b 0
