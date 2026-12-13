@echo off
REM # guest_capture_agent.cmd
REM ## Overview
REM Guest-side native screen, desktop icon, and browser CDP authentication capture wrapper on Windows (`Steps 3-5`).
REM ## Usage
REM guest_capture_agent.cmd <screen|desktop|browser> [args...]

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
if exist "!d!\libscript.cmd" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
if exist "!d!\ROOT" ( set "LIBSCRIPT_ROOT_DIR=!d!" & exit /b 0 )
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" (
    set "LIBSCRIPT_ROOT_DIR=!SCRIPT_DIR!"
    exit /b 0
)
goto :find_root

REM ## root_found
REM Handles help, desktop icon audits, and Session 1 capture dispatch.
:root_found
if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
if "%~1"=="" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="desktop" (call :capture_desktop_icons %* & exit /b !errorlevel!)
goto :dispatch_gui

REM ## show_help
REM Displays command-line usage instructions for guest_capture_agent.cmd.
:show_help
echo Usage: %~nx0 ^<screen^|desktop^|browser^> [args...]
echo Guest-side native screen, desktop icon, and browser CDP authentication capture agent.
exit /b 0

REM ## capture_desktop_icons
REM Audits desktop shortcut presence natively in Batch without requiring PowerShell when --out-json is requested.
:capture_desktop_icons
set "_GCA_OUT=%~2"
if not "!_GCA_OUT!"=="" if "!_GCA_OUT:~0,2!" NEQ "--" (
    set "_PUB_DESK=%PUBLIC%\Desktop"
    set "_USR_DESK=%USERPROFILE%\Desktop"
    set /a "_ICO_CNT=0"
    if exist "!_PUB_DESK!\*.lnk" for %%L in ("!_PUB_DESK!\*.lnk") do set /a "_ICO_CNT+=1"
    if exist "!_USR_DESK!\*.lnk" for %%L in ("!_USR_DESK!\*.lnk") do set /a "_ICO_CNT+=1"
    > "!_GCA_OUT!" echo {"status":"ok","agent":"cmd","desktop_shortcut_count":!_ICO_CNT!}
    if "%~3"=="" exit /b 0
)
goto :dispatch_gui

REM ## dispatch_gui
REM Delegates GUI framebuffer and CDP session capture to Session 1 helper when available.
:dispatch_gui
where powershell.exe >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Session 1 GUI capture requires powershell.exe or native Win32 capture helper. 1>&2
    exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "!SCRIPT_DIR!\guest_capture_agent.ps1" %*
exit /b !errorlevel!
