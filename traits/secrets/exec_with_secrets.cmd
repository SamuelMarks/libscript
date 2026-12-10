@echo off
:: # exec_with_secrets.cmd
:: ## Overview
:: Zero-Env-Leak wrapper creating an ACL-locked temporary secret file on Windows without polluting process environment.
:: ## Usage
:: traits\secrets\exec_with_secrets.cmd --source <secrets_file> [--template <tpl> --output <out>] [-- <cmd> [args...]]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "SCRIPT_NAME="
set "SOURCE_FILE="
set "TPL_FILE="
set "OUT_FILE="
set "_EXEC_CMD="
goto :parse_args

:: ## parse_args
:: Parses secret source, template, output, and target command arguments.
:parse_args
if "%~1"=="" goto :args_done
set "_a=%~1"
if /i "!_a!"=="--help" goto :help
if /i "!_a!"=="-h" goto :help
if /i "!_a!"=="--source" ( set "SOURCE_FILE=%~2" & shift & shift & goto :parse_args )
if /i "!_a:~0,9!"=="--source=" ( set "SOURCE_FILE=!_a:~9!" & shift & goto :parse_args )
if /i "!_a!"=="--template" ( set "TPL_FILE=%~2" & shift & shift & goto :parse_args )
if /i "!_a:~0,11!"=="--template=" ( set "TPL_FILE=!_a:~11!" & shift & goto :parse_args )
if /i "!_a!"=="--output" ( set "OUT_FILE=%~2" & shift & shift & goto :parse_args )
if /i "!_a!"=="--out" ( set "OUT_FILE=%~2" & shift & shift & goto :parse_args )
if /i "!_a:~0,9!"=="--output=" ( set "OUT_FILE=!_a:~9!" & shift & goto :parse_args )
if /i "!_a:~0,6!"=="--out=" ( set "OUT_FILE=!_a:~6!" & shift & goto :parse_args )
if "!_a!"=="--" ( shift & goto :collect_cmd )
goto :collect_cmd

:: ## collect_cmd
:: Collects the target command and arguments following option flags.
:collect_cmd
if "%~1"=="" goto :args_done
if defined _EXEC_CMD (
    set "_EXEC_CMD=!_EXEC_CMD! "%~1""
) else (
    set "_EXEC_CMD="%~1""
)
shift
goto :collect_cmd

:: ## args_done
:: Stages ACL-locked temporary secrets, renders template if requested, and invokes the target command cleanly.
:args_done
set "TMP_SECRET=%TEMP%\libscript_secret_%RANDOM%_%RANDOM%.kv"
type nul > "!TMP_SECRET!"
icacls "!TMP_SECRET!" /inheritance:r /grant:r "%USERNAME%:F" >nul 2>&1
if not "!SOURCE_FILE!"=="" if exist "!SOURCE_FILE!" (
    copy /y "!SOURCE_FILE!" "!TMP_SECRET!" >nul
)

set "_EXEC_RC=0"
if not "!TPL_FILE!"=="" if not "!OUT_FILE!"=="" (
    call "!SCRIPT_DIR!\render.cmd" "!TPL_FILE!" "!OUT_FILE!" "!TMP_SECRET!"
    set "_EXEC_RC=!ERRORLEVEL!"
)

if "!_EXEC_RC!"=="0" if defined _EXEC_CMD (
    set "SCRIPT_NAME="
    call !_EXEC_CMD! --secrets-file "!TMP_SECRET!"
    set "_EXEC_RC=!ERRORLEVEL!"
)

del /f /q "!TMP_SECRET!" >nul 2>&1
exit /b !_EXEC_RC!

:: ## help
:: Prints usage help for exec_with_secrets.cmd.
:help
echo Usage: exec_with_secrets.cmd --source ^<secrets_file^> [--template ^<tpl^> --output ^<out^>] [-- ^<cmd^> [args...]]
exit /b 0
