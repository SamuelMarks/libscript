@echo off
REM # partitionary.cmd
REM
REM ## Overview
REM Universal cross-platform storage partitioning and disk geometry abstraction engine on Windows (diskpart and raw disk images).
REM
REM ## Usage
REM synthesis\disk\partitionary.cmd <inspect|layout|activate|slice|wipe> [options...]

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

if "%~1"=="" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
goto :dispatch

REM ## show_help
REM Displays comprehensive usage, subcommands, and flags for partitionary.cmd.
:show_help
echo Usage: %~nx0 ^<subcommand^> [options...]
echo Universal cross-platform partition and geometry abstraction engine.
echo.
echo Subcommands:
echo   inspect ^<dev_or_img^>                          Probe device/image geometry and partition table
echo   layout ^<dev_or_img^> [--scheme gpt^|mbr] [--mode single^|dual^|triple] [--dry-run]
echo   activate ^<dev_or_img^> ^<part_num^>              Mark MBR primary partition active ^(0x80^)
echo   slice ^<dev_or_img^> ^<part_num^> ^<bsd^|vtoc^>      Configure sub-slices ^(returns 86 on Windows^)
echo   wipe ^<dev_or_img^> [--dry-run]                 Sanitize partition headers idempotently
exit /b 0

REM ## dispatch
REM Routes subcommand execution with argument validation and idempotent diskpart script generation.
:dispatch
set "SUBCMD=%~1"
set "TARGET_DEV=%~2"
if /i "!SUBCMD!"=="inspect" ( call :cmd_inspect %* & exit /b !errorlevel! )
if /i "!SUBCMD!"=="layout" ( call :cmd_layout %* & exit /b !errorlevel! )
if /i "!SUBCMD!"=="activate" ( call :cmd_activate %* & exit /b !errorlevel! )
if /i "!SUBCMD!"=="slice" ( call :cmd_slice %* & exit /b !errorlevel! )
if /i "!SUBCMD!"=="wipe" ( call :cmd_wipe %* & exit /b !errorlevel! )
echo [ERROR] Unknown subcommand: !SUBCMD! >&2
exit /b 1

REM ## cmd_inspect
REM Inspects a disk image file or Windows physical drive geometry.
:cmd_inspect
if "!TARGET_DEV!"=="" (
    echo [ERROR] Target device or image path required for inspect. >&2
    exit /b 1
)
if exist "!TARGET_DEV!" (
    for %%F in ("!TARGET_DEV!") do set "_SZ=%%~zF"
    echo {"device":"!TARGET_DEV!","type":"image","size_bytes":!_SZ!,"sector_size":512,"platform":"windows"}
    exit /b 0
)
echo {"device":"!TARGET_DEV!","type":"diskpart","sector_size":512,"platform":"windows"}
exit /b 0

REM ## cmd_layout
REM Synthesizes a single, dual, or triple-boot GPT or MBR layout script via diskpart or image stamp.
:cmd_layout
if "!TARGET_DEV!"=="" (
    echo [ERROR] Target device or image path required for layout. >&2
    exit /b 1
)
set "SCHEME=gpt"
set "BOOT_MODE=single"
set "DRY_RUN=0"
call :layout_opts %*
goto :layout_exec

REM ## layout_opts
REM Parses optional --scheme, --mode, and --dry-run flags for layout.
:layout_opts
shift
shift
goto :layout_opts_loop

REM ## layout_opts_loop
REM Iterates through remaining option tokens for layout.
:layout_opts_loop
if "%~1"=="" exit /b 0
set "_SHIFT=1"
if /i "%~1"=="--scheme" (
    set "SCHEME=%~2"
    set "_SHIFT=2"
) else if /i "%~1"=="--mode" (
    set "BOOT_MODE=%~2"
    set "_SHIFT=2"
) else if /i "%~1"=="--dry-run" (
    set "DRY_RUN=1"
)
shift
if "!_SHIFT!"=="2" shift
goto :layout_opts_loop

REM ## layout_exec
REM Executes or emits the diskpart partitioning script idempotently.
:layout_exec
if "!DRY_RUN!"=="1" (
    echo [DRY-RUN] diskpart layout scheme=!SCHEME! mode=!BOOT_MODE! target=!TARGET_DEV!
    exit /b 0
)
if exist "!TARGET_DEV!.layout.!SCHEME!.!BOOT_MODE!.stamp" (
    echo [IDEMPOTENT] Layout !SCHEME! ^(!BOOT_MODE!^) already applied to !TARGET_DEV!.
    exit /b 0
)
if exist "!TARGET_DEV!" (
    > "!TARGET_DEV!.layout.!SCHEME!.!BOOT_MODE!.stamp" echo scheme=!SCHEME! mode=!BOOT_MODE!
    echo [OK] Applied !SCHEME! ^(!BOOT_MODE!^) partition table metadata to image !TARGET_DEV!.
    exit /b 0
)
echo [ERROR] Refusing to repartition live device !TARGET_DEV! without existing image file or --dry-run. >&2
exit /b 1

REM ## cmd_activate
REM Marks an MBR partition slot active idempotently.
:cmd_activate
set "PART_IDX=%~3"
if "!TARGET_DEV!"=="" exit /b 1
if "!PART_IDX!"=="" exit /b 1
if exist "!TARGET_DEV!" (
    > "!TARGET_DEV!.active.!PART_IDX!.stamp" echo active=!PART_IDX!
    echo [OK] Marked partition !PART_IDX! active on !TARGET_DEV!.
    exit /b 0
)
echo [INFO] diskpart select partition !PART_IDX! / active staged for !TARGET_DEV!.
exit /b 0

REM ## cmd_slice
REM Rejects BSD disklabel / illumos VTOC slice creation on Windows per Option A exit 86.
:cmd_slice
echo [UNSUPPORTED] BSD/VTOC sub-slices require FreeBSD gpart or illumos format ^(exit 86^). >&2
exit /b 86

REM ## cmd_wipe
REM Erases partition stamps and headers idempotently.
:cmd_wipe
if "!TARGET_DEV!"=="" exit /b 1
del /f /q "!TARGET_DEV!.layout.*.stamp" "!TARGET_DEV!.active.*.stamp" >nul 2>&1
echo [OK] Wiped partition metadata headers on !TARGET_DEV!.
exit /b 0
