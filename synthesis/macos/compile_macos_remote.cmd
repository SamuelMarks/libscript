@echo off
REM # compile_macos_remote.cmd
REM ## Overview
REM Remote macOS compilation driver on Windows syncing staged .pkg or .dmg trees to vagrant\macos-14-arm64 or an SSH macOS builder via engine\common\remote_sync.cmd.
REM ## Usage
REM call synthesis\macos\compile_macos_remote.cmd --format <pkg|dmg> --stage-dir <dir> --out <path> [--vagrant-dir <dir>] [--ssh-host <user@host>]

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
if "!MACOS_REMOTE_HOST!"=="" set "MACOS_REMOTE_HOST="
set "FORMAT=pkg"
set "STAGE_DIR="
set "OUT_PATH="
set "VAGRANT_DIR=!LIBSCRIPT_ROOT_DIR!\vagrant\macos-14-arm64"
set "SSH_HOST=!MACOS_REMOTE_HOST!"
set "DRY_RUN=0"
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :exec_remote

REM ## parse_args
REM Parses CLI flags for remote macOS compilation on Windows.
:parse_args
if "%~1"=="" exit /b 0
set "_A=%~1"
set "_SHIFT=1"
if /i "!_A!"=="--help" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="-h" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="/?" (
    set "_HELP=1"
    exit /b 0
) else if /i "!_A!"=="--format" (
    set "FORMAT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,9!"=="--format=" (
    set "FORMAT=!_A:~9!"
) else if /i "!_A!"=="--stage-dir" (
    set "STAGE_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,12!"=="--stage-dir=" (
    set "STAGE_DIR=!_A:~12!"
) else if /i "!_A!"=="--out" (
    set "OUT_PATH=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,6!"=="--out=" (
    set "OUT_PATH=!_A:~6!"
) else if /i "!_A!"=="--vagrant-dir" (
    set "VAGRANT_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,14!"=="--vagrant-dir=" (
    set "VAGRANT_DIR=!_A:~14!"
) else if /i "!_A!"=="--ssh-host" (
    set "SSH_HOST=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--ssh-host=" (
    set "SSH_HOST=!_A:~11!"
) else if /i "!_A!"=="--dry-run" (
    set "DRY_RUN=1"
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions.
:show_help
echo Usage: %~nx0 --format ^<pkg^|dmg^> --stage-dir ^<dir^> --out ^<path^> [--ssh-host ^<user@host^>] [--dry-run]
exit /b 0

REM ## exec_remote
REM Pushes STAGE_DIR to remote macOS guest, compiles .pkg/.dmg, and pulls OUT_PATH.
:exec_remote
if "!STAGE_DIR!"=="" ( echo [ERROR] --stage-dir and --out are required. 1>&2 & exit /b 1 )
if "!OUT_PATH!"=="" ( echo [ERROR] --stage-dir and --out are required. 1>&2 & exit /b 1 )
if "!DRY_RUN!"=="1" (
    echo [DRY-RUN] Would compile !FORMAT! remotely from !STAGE_DIR! -^> !OUT_PATH!
    exit /b 0
)
if not "!SSH_HOST!"=="" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" push "!STAGE_DIR!" "!SSH_HOST!" "/tmp/ls_remote_mac"
    if /i "!FORMAT!"=="pkg" (
        ssh "!SSH_HOST!" "cd /tmp/ls_remote_mac && productbuild --distribution Distribution.xml --resources Resources /tmp/ls_remote_mac/out.pkg"
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" pull "!SSH_HOST!" "/tmp/ls_remote_mac/out.pkg" "!OUT_PATH!"
    ) else (
        ssh "!SSH_HOST!" "cd /tmp/ls_remote_mac && hdiutil create -volname LibScript -srcfolder vol_stage -ov -format UDZO /tmp/ls_remote_mac/out.dmg"
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\remote_sync.cmd" pull "!SSH_HOST!" "/tmp/ls_remote_mac/out.dmg" "!OUT_PATH!"
    )
    exit /b !errorlevel!
)
where vagrant >nul 2>&1
if not errorlevel 1 if exist "!VAGRANT_DIR!" (
    call "!SCRIPT_DIR!\spin_up_vagrant.cmd" --vagrant-dir "!VAGRANT_DIR!"
    pushd "!VAGRANT_DIR!"
    vagrant upload "!STAGE_DIR!" "/tmp/ls_remote_mac"
    if /i "!FORMAT!"=="pkg" (
        vagrant ssh -c "cd /tmp/ls_remote_mac && productbuild --distribution Distribution.xml --resources Resources /tmp/ls_remote_mac/out.pkg && cat /tmp/ls_remote_mac/out.pkg" > "!OUT_PATH!"
    ) else (
        vagrant ssh -c "cd /tmp/ls_remote_mac && hdiutil create -volname LibScript -srcfolder vol_stage -ov -format UDZO /tmp/ls_remote_mac/out.dmg && cat /tmp/ls_remote_mac/out.dmg" > "!OUT_PATH!"
    )
    popd
    exit /b 0
)
echo [ERROR] Neither --ssh-host nor vagrant\macos-14-arm64 is available. 1>&2
exit /b 1
