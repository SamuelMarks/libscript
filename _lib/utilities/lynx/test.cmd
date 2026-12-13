@echo off
REM # test.cmd
REM ## Overview
REM Smoke test suite for the lynx component on Windows. Verifies lynx version reporting and stdin HTML-to-plaintext conversion.
REM ## Usage
REM test.cmd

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
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

set "STACK="
if exist "%SCRIPT_DIR%\env.cmd" call "%SCRIPT_DIR%\env.cmd"
set "STACK="
call lynx -version >nul 2>&1
if errorlevel 1 exit /b 1
set "_LYNX_IN=!_LS_TMP!\lynx_in_%RANDOM%.html"
set "_LYNX_OUT=!_LS_TMP!\lynx_out_%RANDOM%.txt"
> "!_LYNX_IN!" echo ^<p^>Hello Open edX^</p^>
set "STACK="
call lynx -nomargins -stdin -dump -nolist "!_LYNX_IN!" > "!_LYNX_OUT!" 2>nul
findstr /C:"Hello Open edX" "!_LYNX_OUT!" >nul 2>&1
set "_LYNX_RC=!errorlevel!"
del /f /q "!_LYNX_IN!" "!_LYNX_OUT!" >nul 2>&1
if "!_LYNX_RC!" neq "0" (
    echo [FAIL] lynx HTML-to-text conversion failed. >&2
    exit /b 1
)
echo [PASS] lynx HTML-to-text conversion verified.
exit /b 0
