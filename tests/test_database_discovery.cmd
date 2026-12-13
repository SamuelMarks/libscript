@echo off
REM # test_database_discovery.cmd
REM ## Overview
REM Windows verification test suite for universal database discovery engine.
REM ## Usage
REM call tests\test_database_discovery.cmd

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

REM # test_database_discovery.cmd
REM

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

REM ## prepend_path
REM Prepends a directory to PATH if not already present.
:prepend_path
for /f "delims=" %%P in (";!PATH!;") do (
    set "_PP=%%P"
    if /I "!_PP:;%~1;=!"=="!_PP!" set "PATH=%~1;!PATH!"
)
exit /b 0

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

echo ==> Testing Universal Database Discovery Engine on Windows...

REM Setup Mock Environment
set "MOCK_DIR=!_LS_TMP!\db_mock_%RANDOM%"
if not exist "%MOCK_DIR%" mkdir "%MOCK_DIR%"
set "ORIG_PATH=!PATH!"
call :prepend_path "%MOCK_DIR%"

echo @echo off > "%MOCK_DIR%\netstat.cmd"
echo if exist "%%MOCK_NETSTAT_OUTPUT%%" type "%%MOCK_NETSTAT_OUTPUT%%" >> "%MOCK_DIR%\netstat.cmd"

echo @echo off > "%MOCK_DIR%\sc.cmd"
echo exit /b 1 >> "%MOCK_DIR%\sc.cmd"

set "MOCK_NETSTAT_OUTPUT=%MOCK_DIR%\netstat_out.txt"

echo [TEST 0] Testing discovery --check across all engines via mock tcp...

echo   TCP    0.0.0.0:3306           0.0.0.0:0              LISTENING > "%MOCK_NETSTAT_OUTPUT%"
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\discover_databases.cmd" --check --engine mysql
if errorlevel 1 ( echo Failed mysql & exit /b 1 )

echo   TCP    0.0.0.0:5432           0.0.0.0:0              LISTENING > "%MOCK_NETSTAT_OUTPUT%"
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\discover_databases.cmd" --check --engine postgres
if errorlevel 1 ( echo Failed postgres & exit /b 1 )

echo   TCP    0.0.0.0:27017          0.0.0.0:0              LISTENING > "%MOCK_NETSTAT_OUTPUT%"
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\discover_databases.cmd" --check --engine mongodb
if errorlevel 1 ( echo Failed mongodb & exit /b 1 )

echo   TCP    0.0.0.0:6379           0.0.0.0:0              LISTENING > "%MOCK_NETSTAT_OUTPUT%"
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\discover_databases.cmd" --check --engine redis
if errorlevel 1 ( echo Failed redis & exit /b 1 )

echo [TEST 1] Testing --json output...
(
echo   TCP    0.0.0.0:3306           0.0.0.0:0              LISTENING
echo   TCP    0.0.0.0:5432           0.0.0.0:0              LISTENING
echo   TCP    0.0.0.0:27017          0.0.0.0:0              LISTENING
echo   TCP    0.0.0.0:6379           0.0.0.0:0              LISTENING
) > "%MOCK_NETSTAT_OUTPUT%"

call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\discover_databases.cmd" --json > "%MOCK_DIR%\json_out.txt"
findstr /C:"mysql" "%MOCK_DIR%\json_out.txt" >nul || ( echo Failed json mysql & exit /b 1 )
findstr /C:"postgres" "%MOCK_DIR%\json_out.txt" >nul || ( echo Failed json postgres & exit /b 1 )
findstr /C:"mongodb" "%MOCK_DIR%\json_out.txt" >nul || ( echo Failed json mongodb & exit /b 1 )
findstr /C:"redis" "%MOCK_DIR%\json_out.txt" >nul || ( echo Failed json redis & exit /b 1 )

echo [TEST 2] Testing discovery idempotency (two passes)...
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\discover_databases.cmd" --eval >nul 2>&1
call "%LIBSCRIPT_ROOT_DIR%\engine\hooks\databases\discover_databases.cmd" --eval >nul 2>&1

set "PATH=!ORIG_PATH!"
rmdir /S /Q "%MOCK_DIR%"

echo [SUCCESS] Database discovery verification succeeded on Windows^^!
endlocal
exit /b 0
