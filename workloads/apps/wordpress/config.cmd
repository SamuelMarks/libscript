@echo off
REM # config.cmd
REM ## Overview
REM Configuration tool for WordPress 7.1.2 on Windows. Inspects and mutates wp-config.php settings.
REM ## Usage
REM call config.cmd <get|set|dump> [key] [value]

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

if "%WORDPRESS_WWWROOT%"=="" (
    if defined ProgramFiles set "WORDPRESS_WWWROOT=%ProgramFiles%\WordPress\www"
    if not defined ProgramFiles set "WORDPRESS_WWWROOT=C:\WordPress\www"
)
set "WP_CONFIG=%WORDPRESS_WWWROOT%\wp-config.php"

if not exist "%WP_CONFIG%" (
    echo [ERROR] wp-config.php not found at %WP_CONFIG% >&2
    exit /b 1
)

set "CMD=%~1"
if "!CMD!"=="" (call :do_dump & exit /b !errorlevel!)
if /I "!CMD!"=="dump" (call :do_dump & exit /b !errorlevel!)
if /I "!CMD!"=="get" (call :do_get "%~2" & exit /b !errorlevel!)
if /I "!CMD!"=="set" (call :do_set "%~2" "%~3" & exit /b !errorlevel!)
if /I "!CMD!"=="help" (call :show_help & exit /b !errorlevel!)
call :do_get "%~1"
exit /b !errorlevel!

REM ## do_get
REM Retrieves a specific WordPress configuration option value.
:do_get
set "KEY=%~1"
if "!KEY!"=="" (
    echo [ERROR] Usage: config.cmd get ^<KEY^> >&2
    exit /b 1
)
for /f "tokens=2 delims='" %%a in ('findstr /i /c:"'!KEY!'" "!WP_CONFIG!"') do (
    echo %%a
    exit /b 0
)
REM wincheck disable=CMD3006
exit /b 1

REM ## do_set
REM Updates a WordPress configuration option to the specified value.
:do_set
set "KEY=%~1"
set "VAL=%~2"
if "!KEY!"=="" (
    echo [ERROR] Usage: config.cmd set ^<KEY^> ^<VALUE^> >&2
    exit /b 1
)
findstr /i /c:"'!KEY!'" "!WP_CONFIG!" >nul 2>&1
if not errorlevel 1 (
    powershell -NoProfile -Command "(Get-Content '!WP_CONFIG!') -replace 'define\(\s*''!KEY!''.*', 'define( ''!KEY!'', ''!VAL!'' );' | Set-Content '!WP_CONFIG!'"
) else (
    powershell -NoProfile -Command "$c = Get-Content '!WP_CONFIG!'; $idx = [array]::FindIndex($c, [Predicate[string]]{ param($l) $l -match 'wp-settings.php' }); if ($idx -ge 0) { $c = $c[0..($idx-1)] + 'define( ''!KEY!'', ''!VAL!'' );' + $c[$idx..($c.Length-1)] } else { $c += 'define( ''!KEY!'', ''!VAL!'' );' }; $c | Set-Content '!WP_CONFIG!'"
)
echo [OK] Config key !KEY! updated.
exit /b 0

REM ## do_dump
REM Dumps all configured WordPress options and settings.
:do_dump
echo === WordPress 7.1.2 Configuration Constants ===
findstr /i /c:"define" "%WP_CONFIG%" | findstr /v /c:"KEY" /c:"SALT"
exit /b 0

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo WordPress Configuration Management on Windows
echo.
echo Usage:
echo   call config.cmd get ^<KEY^>
echo   call config.cmd set ^<KEY^> ^<VALUE^>
echo   call config.cmd dump
exit /b 0
