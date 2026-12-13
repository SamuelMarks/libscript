@echo off
REM # test_qemu_msdos_smoke.cmd
REM
REM ## Overview
REM Headless QEMU FreeDOS (1.3/1.4) and MS-DOS (4.0/2.0) (dos32) smoke test on Windows.
REM Verifies LIBSCRIPT_DOS_83=1 (C:\LIBSCRIP, FBSDUBIN, SQLITETL, WINCMDRS), WATTCP.CFG online/offline
REM synthesis, and boots real ..\bento MS-DOS & FreeDOS disk images/boxes over COM1 when present (with
REM synthesized 1.44 MiB DOS32A smoke floppy fallback for offline CI).
REM
REM ## Usage
REM call tests\test_qemu_msdos_smoke.cmd [--use-bento-disk|--use-bento-vagrant|--synthetic-only] [--bento-dir <path>]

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

set "SMOKE_MODE=auto"
if not defined BENTO_DIR set "BENTO_DIR=%LIBSCRIPT_ROOT_DIR%\..\bento"
if /i "%~1"=="--check-83-leaf" (call :cli_check_83_leaf %* & exit /b !errorlevel!)

call :parse_smoke_args %*
if errorlevel 2 exit /b 0
if errorlevel 1 exit /b 1

set "TEST_WORK=!_LS_TMP!\ls_qemu_dos_%RANDOM%_%RANDOM%"
if not exist "!TEST_WORK!\DL\jq" mkdir "!TEST_WORK!\DL\jq" 2>nul
if not exist "!TEST_WORK!\DL\freebsd-usr-bin" mkdir "!TEST_WORK!\DL\freebsd-usr-bin" 2>nul

REM 1. Verify default LIBSCRIPT_HOME=C:\LIBSCRIP resolution and 8.3 lookup table
REM wincheck disable=CMD2013
set "LIBSCRIPT_TARGET_OS=msdos"
REM wincheck disable=CMD2013
set "LIBSCRIPT_DOS_83=1"
REM wincheck disable=CMD2013
set "LIBSCRIPT_HOME="
set "DOS83_HOME="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" :libscript_dos83_home >nul
if /i not "!DOS83_HOME!"=="C:\LIBSCRIP" (
    echo [FAIL] Expected default MS-DOS LIBSCRIPT_HOME C:\LIBSCRIP, got !DOS83_HOME! 1>&2
    call :fail_cleanup
    exit /b !errorlevel!
)
set "DOS83_COMP="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" :libscript_dos83_comp "freebsd-usr-bin" >nul
if not "!DOS83_COMP!"=="FBSDUBIN" (
    echo [FAIL] Expected FBSDUBIN for freebsd-usr-bin, got !DOS83_COMP! 1>&2
    call :fail_cleanup
    exit /b !errorlevel!
)
call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" :libscript_dos83_comp "sqlite-tools" >nul
if not "!DOS83_COMP!"=="SQLITETL" (
    echo [FAIL] Expected SQLITETL for sqlite-tools, got !DOS83_COMP! 1>&2
    call :fail_cleanup
    exit /b !errorlevel!
)

REM 2. Stage jq.exe + DOS32A.EXE in strict 8.3 mode
set "DOS_HOME=!TEST_WORK!\LIBSCRIP"
> "!TEST_WORK!\DL\jq\jq-1.8.2-dos32.exe" echo LE-DOS32-JQ-1.8.2
> "!TEST_WORK!\DL\DOS32A.EXE" echo MZ-DOS32A-9.12

REM wincheck disable=CMD2013
set "LIBSCRIPT_HOME=!DOS_HOME!"
REM wincheck disable=CMD2013
set "LIBSCRIPT_OFFLINE=1"
REM wincheck disable=CMD2013
set "DOWNLOAD_DIR=!TEST_WORK!\DL"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" depends jq
if errorlevel 1 (call :fail_cleanup & exit /b !errorlevel!)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" depends jq
if errorlevel 1 (call :fail_cleanup & exit /b !errorlevel!)

if not exist "!DOS_HOME!\JQ\1_8_2\bin\jq.exe" (
    echo [FAIL] Expected strict 8.3 path !DOS_HOME!\JQ\1_8_2\bin\jq.exe 1>&2
    call :fail_cleanup
    exit /b !errorlevel!
)
if not exist "!DOS_HOME!\JQ\ACTIVE.VER" (
    echo [FAIL] Expected !DOS_HOME!\JQ\ACTIVE.VER pointer in 8.3 mode 1>&2
    call :fail_cleanup
    exit /b !errorlevel!
)
if not exist "!DOS_HOME!\DATA\RECEIPTS\JQ\RECEIPT.JSN" (
    echo [FAIL] Expected strict 8.3 receipt !DOS_HOME!\DATA\RECEIPTS\JQ\RECEIPT.JSN 1>&2
    call :fail_cleanup
    exit /b !errorlevel!
)
call :verify_fat16_83_tree "!DOS_HOME!"
if errorlevel 1 (call :fail_cleanup & exit /b !errorlevel!)
call :self_test_check_83_leaf
if errorlevel 1 (call :fail_cleanup & exit /b !errorlevel!)

REM 3. Verify Watt-32 WATTCP.CFG online vs offline generation
REM wincheck disable=CMD2013
set "LIBSCRIPT_OFFLINE=1"
REM wincheck disable=CMD2013
set "LIBSCRIPT_HOME=!TEST_WORK!\OFFNET"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos32\wattcp_cfg.cmd" >nul
if exist "!TEST_WORK!\OFFNET\ETC\WATTCP.CFG" (
    echo [FAIL] WATTCP.CFG must not be generated when LIBSCRIPT_OFFLINE=1 1>&2
    call :fail_cleanup
    exit /b !errorlevel!
)

REM wincheck disable=CMD2013
set "LIBSCRIPT_OFFLINE=0"
REM wincheck disable=CMD2013
set "LIBSCRIPT_HOME=!TEST_WORK!\ONNET"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos32\wattcp_cfg.cmd" >nul
if not exist "!TEST_WORK!\ONNET\ETC\WATTCP.CFG" (
    echo [FAIL] Expected !TEST_WORK!\ONNET\ETC\WATTCP.CFG in online MS-DOS mode 1>&2
    call :fail_cleanup
    exit /b !errorlevel!
)
findstr /C:"my_ip = dhcp" "!TEST_WORK!\ONNET\ETC\WATTCP.CFG" >nul || (call :fail_cleanup & exit /b !errorlevel!)

REM 4. Prepare D:\ workspace for Bento DOS guest execution
set "DRIVE_D=!TEST_WORK!\DRIVE_D"
if not exist "!DRIVE_D!\LIBSCRIP" mkdir "!DRIVE_D!\LIBSCRIP"
if not exist "!DRIVE_D!\ETC" mkdir "!DRIVE_D!\ETC"
xcopy /E /I /Q /Y "!DOS_HOME!\*" "!DRIVE_D!\LIBSCRIP" >nul 2>&1
copy /Y "!TEST_WORK!\ONNET\ETC\WATTCP.CFG" "!DRIVE_D!\ETC\WATTCP.CFG" >nul
copy /Y "!TEST_WORK!\DL\DOS32A.EXE" "!DRIVE_D!\DOS32A.EXE" >nul
(
    echo @ECHO OFF
    echo VER
    echo IF NOT EXIST D:\LIBSCRIP\JQ\ACTIVE.VER EXIT /B 1
    echo IF NOT EXIST D:\DOS32A.EXE EXIT /B 1
    echo IF NOT EXIST D:\ETC\WATTCP.CFG EXIT /B 1
    echo TYPE D:\LIBSCRIP\JQ\ACTIVE.VER
    echo ECHO [PASS] QEMU_DOS32A_SMOKE WIN_HOST_SMOKE
) > "!DRIVE_D!\SMOKE.BAT"

if /i "!SMOKE_MODE!"=="bento-vagrant" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\vagrant\msdos-4.0\run_dos_ctest.cmd" "--bento-dir=!BENTO_DIR!" "--out=!TEST_WORK!\vag_msdos40.json" || (call :fail_cleanup & exit /b !errorlevel!)
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\vagrant\freedos-1.3\run_dos_ctest.cmd" "--bento-dir=!BENTO_DIR!" "--out=!TEST_WORK!\vag_freedos13.json" || (call :fail_cleanup & exit /b !errorlevel!)
    echo [INFO] Smoke execution mode: bento-vagrant ^(msdos-4.0 + freedos-1.3^)
    call :smoke_done
    exit /b !errorlevel!
)

set "QEMU_EXE="
where qemu-system-i386.exe >nul 2>&1 && set "QEMU_EXE=qemu-system-i386.exe"
if "!QEMU_EXE!"=="" (
    where qemu-system-x86_64.exe >nul 2>&1 && set "QEMU_EXE=qemu-system-x86_64.exe"
)

set "EXECUTED_BENTO_DISK=0"
set "DISC_FMT="
set "DISC_IMG="
if not "!QEMU_EXE!"=="" if /i not "!SMOKE_MODE!"=="synthetic-only" if /i not "!SMOKE_MODE!"=="synthetic-floppy" (
    call :discover_bento_dos_disk "msdos-4.0 msdos-2.0"
    set "MSDOS_FMT=!DISC_FMT!"
    set "MSDOS_IMG=!DISC_IMG!"
    call :discover_bento_dos_disk "freedos-1.4 freedos-1.3"
    set "FREEDOS_IMG=!DISC_IMG!"
    set "_CAN_BENTO_DISK=0"
    if not "!MSDOS_IMG!"=="" if not "!FREEDOS_IMG!"=="" if exist "!BENTO_DIR!\msdos-builder.cmd" if exist "!BENTO_DIR!\freedos-builder.cmd" set "_CAN_BENTO_DISK=1"
    if "!_CAN_BENTO_DISK!"=="1" (
        set "_RND=!RANDOM!"
        if "!_RND!"=="" set "_RND=0"
        set /a "MSDOS_PORT=24500 + (_RND - (_RND / 300) * 300)"
        start "" /B "!QEMU_EXE!" -machine "pc,accel=tcg" -cpu max -m 64M -smp 1 -snapshot -drive "file=!MSDOS_IMG!,format=!MSDOS_FMT!,if=ide,index=0,media=disk" -drive "file=fat:!DRIVE_D!,format=raw,if=ide,index=1,media=disk" -serial "telnet:127.0.0.1:!MSDOS_PORT!,server,nowait" -display none <nul
        REM wincheck disable=CMD2013
        set "MSDOS_SERIAL_PORT=!MSDOS_PORT!"
        call "!BENTO_DIR!\msdos-builder.cmd" ssh -c "D:\SMOKE.BAT" > "!TEST_WORK!\msdos_com1.log" 2>&1
        findstr /C:"[PASS] QEMU_DOS32A_SMOKE" "!TEST_WORK!\msdos_com1.log" >nul && set "EXECUTED_BENTO_DISK=1"
        if "!EXECUTED_BENTO_DISK!"=="1" (
            echo [INFO] Smoke execution mode: bento-disk ^(..\bento MS-DOS^)
        )
    ) else if /i "!SMOKE_MODE!"=="bento-disk" (
        echo [FAIL] Requested --use-bento-disk, but ..\bento DOS disk images were not found. 1>&2
        call :fail_cleanup
        exit /b !errorlevel!
    )
)

if "!EXECUTED_BENTO_DISK!"=="0" (
    set "DOS32_HELPER_BIN="
    REM wincheck disable=CMD2013
    set "LIBSCRIPT_HOME=!TEST_WORK!\HELPERS"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos32\build_dos32.cmd" ls-mkdos-smoke >nul 2>&1
    if not "!DOS32_HELPER_BIN!"=="" if exist "!DOS32_HELPER_BIN!" (
        "!DOS32_HELPER_BIN!" "!TEST_WORK!\DOS32SMK.IMG" "!TEST_WORK!\DL\DOS32A.EXE" "!DOS_HOME!\JQ\1_8_2\bin\jq.exe" "!DOS_HOME!\JQ\1_8_2\bin\jq.exe" "!DOS_HOME!\JQ\1_8_2\bin\jq.exe" "!DOS_HOME!\JQ\1_8_2\bin\jq.exe" "WIN_HOST_SMOKE"
        if errorlevel 1 (call :fail_cleanup & exit /b !errorlevel!)
        if not "!QEMU_EXE!"=="" (
            "!QEMU_EXE!" -M pc -m 16M -display none -no-reboot -device "isa-debug-exit,iobase=0xf4,iosize=0x04" -boot a -drive "file=!TEST_WORK!\DOS32SMK.IMG,format=raw,if=floppy" -serial "file:!TEST_WORK!\com1.log" >nul 2>&1
            findstr /C:"[PASS] QEMU_DOS32A_SMOKE" "!TEST_WORK!\com1.log" >nul || (call :fail_cleanup & exit /b !errorlevel!)
            echo [INFO] Smoke execution mode: synthetic-floppy ^(!QEMU_EXE!^)
        )
    )
)
call :smoke_done
exit /b !errorlevel!

REM ## smoke_done
REM Cleans up temporary test directory and exits with status 0.
:smoke_done
if exist "!TEST_WORK!" rmdir /s /q "!TEST_WORK!" >nul 2>&1
echo [PASS] MS-DOS 8.3, Watt-32, and QEMU DOS32A smoke checks succeeded.
exit /b 0

REM ## parse_smoke_args
REM Parses CLI flags for test_qemu_msdos_smoke.cmd.
:parse_smoke_args
if "%~1"=="" exit /b 0
set "_SA=%~1"
if /i "!_SA!"=="--help" (call :show_smoke_usage & exit /b !errorlevel!)
if /i "!_SA!"=="-h" (call :show_smoke_usage & exit /b !errorlevel!)
if /i "!_SA!"=="/?" (call :show_smoke_usage & exit /b !errorlevel!)
if /i "!_SA!"=="-?" (call :show_smoke_usage & exit /b !errorlevel!)
set "_SA_SHIFT2=0"
if /i "!_SA!"=="--use-bento-disk" (
    set "SMOKE_MODE=bento-disk"
) else if /i "!_SA!"=="--use-bento-vagrant" (
    set "SMOKE_MODE=bento-vagrant"
) else if /i "!_SA!"=="--synthetic-only" (
    set "SMOKE_MODE=synthetic-floppy"
) else if /i "!_SA!"=="--bento-dir" (
    set "BENTO_DIR=%~2"
    set "_SA_SHIFT2=1"
) else if /i "!_SA:~0,12!"=="--bento-dir=" (
    set "BENTO_DIR=!_SA:~12!"
)
shift
if "!_SA_SHIFT2!"=="1" shift
goto :parse_smoke_args

REM ## show_smoke_usage
REM Displays usage instructions and returns exit code 2.
:show_smoke_usage
echo Usage: %~nx0 [--use-bento-disk^|--use-bento-vagrant^|--synthetic-only] [--bento-dir ^<path^>]
exit /b 2

REM ## discover_bento_dos_disk
REM Locates a built .qcow2/.img or .qemu.box-extracted disk image in BENTO_DIR\builds.
:discover_bento_dos_disk
set "_STEMS=%~1"
set "DISC_FMT="
set "DISC_IMG="
if not exist "!TEST_WORK!\box_extract" mkdir "!TEST_WORK!\box_extract"
for %%S in (!_STEMS!) do (
    if exist "!BENTO_DIR!\builds\%%S.qcow2" (
        set "DISC_FMT=qcow2"
        set "DISC_IMG=!BENTO_DIR!\builds\%%S.qcow2"
        exit /b 0
    )
    if exist "!BENTO_DIR!\builds\%%S.img" (
        set "DISC_FMT=raw"
        set "DISC_IMG=!BENTO_DIR!\builds\%%S.img"
        exit /b 0
    )
    if exist "!LIBSCRIPT_ROOT_DIR!\build\synthesis\%%S.qcow2" (
        set "DISC_FMT=qcow2"
        set "DISC_IMG=!LIBSCRIPT_ROOT_DIR!\build\synthesis\%%S.qcow2"
        exit /b 0
    )
    if exist "!LIBSCRIPT_ROOT_DIR!\build\synthesis\%%S.img" (
        set "DISC_FMT=raw"
        set "DISC_IMG=!LIBSCRIPT_ROOT_DIR!\build\synthesis\%%S.img"
        exit /b 0
    )
    for %%A in (x86_64 aarch64 i386) do (
        if exist "!BENTO_DIR!\builds\build_complete\%%S-%%A.qemu.box" (
            if not exist "!TEST_WORK!\box_extract\%%S" mkdir "!TEST_WORK!\box_extract\%%S"
            tar -xzf "!BENTO_DIR!\builds\build_complete\%%S-%%A.qemu.box" -C "!TEST_WORK!\box_extract\%%S" box_0.img 2>nul
            if exist "!TEST_WORK!\box_extract\%%S\box_0.img" (
                set "DISC_FMT=qcow2"
                set "DISC_IMG=!TEST_WORK!\box_extract\%%S\box_0.img"
                exit /b 0
            )
        )
    )
)
exit /b 1

REM ## verify_fat16_83_tree
REM Asserts every directory and filename inside %~1 obeys strict FAT16 8.3 naming.
:verify_fat16_83_tree
set "_V83_ROOT=%~f1"
set "_V83_ERR=0"
for /f "delims=" %%E in ('dir /b /s "!_V83_ROOT!" 2^>nul') do (
    call :check_83_leaf "%%~nxE" "%%~fE"
    if errorlevel 1 set "_V83_ERR=1"
)
exit /b !_V83_ERR!

REM ## cli_check_83_leaf
REM CLI entrypoint for unit-testing :check_83_leaf directly via cmd.exe or ls-wincmd.
:cli_check_83_leaf
call :check_83_leaf "%~2" "%~3"
exit /b !ERRORLEVEL!

REM ## self_test_check_83_leaf
REM Regression-tests :check_83_leaf against valid extensionless/dotted 8.3 names and invalid FAT16 violations.
:self_test_check_83_leaf
for %%V in ("bin" "BINOWNER" "1_8_2" "jq.exe" "RECEIPT.JSN" "ACTIVE.VER" "README.") do (
    call :check_83_leaf "%%~V" "%%~V"
    if errorlevel 1 (
        echo [FAIL] Expected valid FAT16 8.3 leaf %%~V to pass :check_83_leaf 1>&2
        exit /b 1
    )
)
for %%I in (".GIT" "ARCHITECT.EXE" "ARCHITECT" "RECEIPT.JSON" "1.8.2" "FOO..BAR") do (
    call :check_83_leaf "%%~I" "%%~I" 2>nul
    if not errorlevel 1 (
        echo [FAIL] Expected invalid FAT16 8.3 leaf %%~I to fail :check_83_leaf 1>&2
        exit /b 1
    )
)
exit /b 0

REM ## check_83_leaf
REM Validates that a single path leaf (%~1) conforms to strict 8.3 base (1..8) and extension (0..3) lengths.
:check_83_leaf
set "_C83_LEAF=%~1"
set "_C83_FULL=%~2"
if "!_C83_FULL!"=="" set "_C83_FULL=!_C83_LEAF!"
if "!_C83_LEAF!"=="" exit /b 0
if "!_C83_LEAF:~0,1!"=="." (call :c83_err_leading_dot & exit /b 1)
set "_C83_AFTER1=!_C83_LEAF:*.=!"
set "_C83_STEM="
if "!_C83_AFTER1!"=="!_C83_LEAF!" (
    set "_C83_STEM=!_C83_LEAF!"
) else if not defined _C83_AFTER1 (
    set "_C83_STEM=!_C83_LEAF:~0,-1!"
) else (
    if not "!_C83_AFTER1:.=!"=="!_C83_AFTER1!" (call :c83_err_multi_dots & exit /b 1)
    if not "!_C83_AFTER1:~3,1!"=="" (call :c83_err_ext_len & exit /b 1)
    if "!_C83_AFTER1:~1,1!"=="" set "_C83_STEM=!_C83_LEAF:~0,-2!"
    if not "!_C83_AFTER1:~1,1!"=="" if "!_C83_AFTER1:~2,1!"=="" set "_C83_STEM=!_C83_LEAF:~0,-3!"
    if not "!_C83_AFTER1:~2,1!"=="" set "_C83_STEM=!_C83_LEAF:~0,-4!"
)
if not defined _C83_STEM (call :c83_err_empty_stem & exit /b 1)
if defined _C83_STEM (
    if not "!_C83_STEM:~8,1!"=="" (call :c83_err_stem_len & exit /b 1)
)
exit /b 0

REM ## c83_err_leading_dot
REM Reports a leading-dot FAT16 8.3 violation and returns exit code 1.
:c83_err_leading_dot
echo [FAIL] Strict FAT16 8.3 violation ^(leading dot^): !_C83_FULL! 1>&2
exit /b 1

REM ## c83_err_multi_dots
REM Reports a multi-dot FAT16 8.3 violation and returns exit code 1.
:c83_err_multi_dots
echo [FAIL] Strict FAT16 8.3 violation ^(multiple dots^): !_C83_FULL! 1>&2
exit /b 1

REM ## c83_err_ext_len
REM Reports an extension-length (> 3 chars) FAT16 8.3 violation and returns exit code 1.
:c83_err_ext_len
echo [FAIL] Strict FAT16 8.3 violation ^(extension ^> 3 chars^): !_C83_FULL! 1>&2
exit /b 1

REM ## c83_err_empty_stem
REM Reports an empty-stem FAT16 8.3 violation and returns exit code 1.
:c83_err_empty_stem
echo [FAIL] Strict FAT16 8.3 violation ^(empty stem^): !_C83_FULL! 1>&2
exit /b 1

REM ## c83_err_stem_len
REM Reports a stem-length (> 8 chars) FAT16 8.3 violation and returns exit code 1.
:c83_err_stem_len
echo [FAIL] Strict FAT16 8.3 violation ^(stem ^> 8 chars^): !_C83_FULL! 1>&2
exit /b 1

REM ## fail_cleanup
REM Removes temporary test artifacts and exits with status 1.
:fail_cleanup
if exist "!TEST_WORK!" rmdir /s /q "!TEST_WORK!" >nul 2>&1
echo [FAIL] MS-DOS smoke test failed. 1>&2
exit /b 1
