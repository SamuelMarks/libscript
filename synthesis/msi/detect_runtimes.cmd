@echo off
REM # detect_runtimes.cmd
REM ## Overview
REM Detects pre-existing Windows installations of Python, Node.js, PostgreSQL, MySQL/MariaDB, and Redis across WinGet, Chocolatey, Scoop, Program Files, and PATH.
REM ## Usage
REM call "%~dp0detect_runtimes.cmd" [--json]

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
set "EMIT_JSON=0"
if /I "%~1"=="--json" set "EMIT_JSON=1"

set "FOUND_PY="
set "FOUND_NODE="
set "FOUND_PG="
set "FOUND_MYSQL="

for %%P in ("%LOCALAPPDATA%\Programs\Python\Python313\python.exe" "%LOCALAPPDATA%\Programs\Python\Python312\python.exe" "%ProgramFiles%\Python312\python.exe" "%USERPROFILE%\scoop\apps\python\current\python.exe") do (
    if "!FOUND_PY!"=="" if exist "%%~P" set "FOUND_PY=%%~P"
)
if "!FOUND_PY!"=="" (
    for /f "tokens=*" %%I in ('where python.exe 2^>nul') do if "!FOUND_PY!"=="" set "FOUND_PY=%%I"
)

for %%N in ("%ProgramFiles%\nodejs\node.exe" "%USERPROFILE%\scoop\apps\nodejs-lts\current\node.exe" "%USERPROFILE%\scoop\apps\nodejs\current\node.exe") do (
    if "!FOUND_NODE!"=="" if exist "%%~N" set "FOUND_NODE=%%~N"
)
if "!FOUND_NODE!"=="" (
    for /f "tokens=*" %%I in ('where node.exe 2^>nul') do if "!FOUND_NODE!"=="" set "FOUND_NODE=%%I"
)

for %%G in ("%ProgramFiles%\PostgreSQL\17\bin\psql.exe" "%ProgramFiles%\PostgreSQL\16\bin\psql.exe" "%USERPROFILE%\scoop\apps\postgresql\current\bin\psql.exe") do (
    if "!FOUND_PG!"=="" if exist "%%~G" set "FOUND_PG=%%~G"
)
if "!FOUND_PG!"=="" (
    for /f "tokens=*" %%I in ('where psql.exe 2^>nul') do if "!FOUND_PG!"=="" set "FOUND_PG=%%I"
)

for %%M in ("%ProgramFiles%\MySQL\MySQL Server 8.4\bin\mysql.exe" "%ProgramFiles%\MySQL\MySQL Server 8.0\bin\mysql.exe" "%ProgramFiles%\MariaDB 11.4\bin\mysql.exe") do (
    if "!FOUND_MYSQL!"=="" if exist "%%~M" set "FOUND_MYSQL=%%~M"
)
if "!FOUND_MYSQL!"=="" (
    for /f "tokens=*" %%I in ('where mysql.exe 2^>nul') do if "!FOUND_MYSQL!"=="" set "FOUND_MYSQL=%%I"
)

if "!EMIT_JSON!"=="1" (
    set "_JSON_PY="
    if defined FOUND_PY set "_JSON_PY=!FOUND_PY:\=\\!"
    set "_JSON_NODE="
    if defined FOUND_NODE set "_JSON_NODE=!FOUND_NODE:\=\\!"
    set "_JSON_PG="
    if defined FOUND_PG set "_JSON_PG=!FOUND_PG:\=\\!"
    set "_JSON_MYSQL="
    if defined FOUND_MYSQL set "_JSON_MYSQL=!FOUND_MYSQL:\=\\!"
    echo {"python":"!_JSON_PY!","nodejs":"!_JSON_NODE!","postgres":"!_JSON_PG!","mysql":"!_JSON_MYSQL!"}
) else (
    if defined FOUND_PY echo Detected Python: !FOUND_PY!
    if defined FOUND_NODE echo Detected Node.js: !FOUND_NODE!
    if defined FOUND_PG echo Detected PostgreSQL: !FOUND_PG!
    if defined FOUND_MYSQL echo Detected MySQL: !FOUND_MYSQL!
)

endlocal & (
    REM wincheck disable=CMD2013
    if not "%FOUND_PY%"=="" set "FOUND_PYTHON_EXE=%FOUND_PY%"
    REM wincheck disable=CMD2013
    if not "%FOUND_NODE%"=="" set "FOUND_NODE_EXE=%FOUND_NODE%"
    REM wincheck disable=CMD2013
    if not "%FOUND_PG%"=="" set "FOUND_POSTGRES_EXE=%FOUND_PG%"
    REM wincheck disable=CMD2013
    if not "%FOUND_MYSQL%"=="" set "FOUND_MYSQL_EXE=%FOUND_MYSQL%"
)
exit /b 0
