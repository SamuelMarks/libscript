@echo off
REM # test_standards_remediation.cmd
REM
REM ## Overview
REM Windows Batch regression suite verifying URL parser parity, catalog.cmd JSON/clean-base output,
REM partitionary.cmd 2x image layout idempotency, and preload_assets.cmd component staging.
REM
REM ## Usage
REM tests\test_standards_remediation.cmd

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

set "TEST_TMP=!_LS_TMP!\ls_remediation_%RANDOM%"
if not exist "!TEST_TMP!" mkdir "!TEST_TMP!"

echo ==^> [1/3] Testing url_parser.cmd...
set "STACK="
set "repo="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\url_parser.cmd" :git_args_from_url "https://github.com/SamuelMarks/libscript.git" "master" >nul
if not "!repo!"=="https://github.com/SamuelMarks/libscript.git" (
    echo [FAIL] url_parser.cmd repo mismatch: !repo! >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)

echo ==^> [2/3] Testing catalog.cmd --clean-base...
set "STACK="
for /f "delims=" %%O in ('call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\preloader\catalog.cmd" --clean-base') do set "_CB=%%O"
if not "!_CB!"=="[]" (
    echo [FAIL] catalog.cmd --clean-base mismatch: !_CB! >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)

echo ==^> [3/3] Testing partitionary.cmd and preload_assets.cmd 2x idempotency...
> "!TEST_TMP!\disk.img" echo mock-disk-image
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\synthesis\disk\partitionary.cmd" layout "!TEST_TMP!\disk.img" --scheme gpt --mode single >nul || exit /b 1
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\synthesis\disk\partitionary.cmd" layout "!TEST_TMP!\disk.img" --scheme gpt --mode single >nul || exit /b 1
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\preloader\preload_assets.cmd" "!TEST_TMP!\sysroot" jq >nul || exit /b 1
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\msi-rs\preloader\preload_assets.cmd" "!TEST_TMP!\sysroot" jq >nul || exit /b 1

echo ==^> [4/6] Testing audit_stacks.cmd --strict...
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\audit_stacks.cmd" --strict >nul || exit /b 1

echo ==^> [5/6] Testing paths.cmd, context.cmd, conf_no_all.env.cmd endlocal tunneling and environ.cmd 2x idempotency...
set "STACK="
set "DOWNLOAD_DIR="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\paths.cmd" >nul || exit /b 1
if "!DOWNLOAD_DIR!"=="" (
    echo [FAIL] paths.cmd failed to tunnel DOWNLOAD_DIR across endlocal >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)
set "STACK="
set "LIBSCRIPT_STAMP_DIR="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\context.cmd" >nul || exit /b 1
if "!LIBSCRIPT_STAMP_DIR!"=="" (
    echo [FAIL] context.cmd failed to tunnel LIBSCRIPT_STAMP_DIR across endlocal >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)
set "STACK="
set "RUST_INSTALL="
call "!LIBSCRIPT_ROOT_DIR!\docker\conf_no_all.env.cmd" >nul || exit /b 1
if not "!RUST_INSTALL!"=="0" (
    echo [FAIL] conf_no_all.env.cmd failed to tunnel RUST_INSTALL=0 across endlocal >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\environ.cmd" :save_environment "!TEST_TMP!\env_snap.txt" || exit /b 1
copy /y "!TEST_TMP!\env_snap.txt" "!TEST_TMP!\env_snap_1.txt" >nul
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\environ.cmd" :save_environment "!TEST_TMP!\env_snap.txt" || exit /b 1
for %%Z in ("!TEST_TMP!\env_snap_1.txt") do set "_SZ1=%%~zZ"
for %%Z in ("!TEST_TMP!\env_snap.txt") do set "_SZ2=%%~zZ"
if not "!_SZ1!"=="!_SZ2!" (
    echo [FAIL] environ.cmd :save_environment is not 2x idempotent ^(!_SZ1! vs !_SZ2!^) >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)

echo ==^> [6/7] Testing docker\create_docker_builder.cmd 2x idempotency...
if not exist "!TEST_TMP!\dk\docker" mkdir "!TEST_TMP!\dk\docker"
copy /y "!LIBSCRIPT_ROOT_DIR!\docker\base.alpine.Dockerfile" "!TEST_TMP!\dk\docker\base.alpine.Dockerfile" >nul
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\docker\create_docker_builder.cmd" -i "!TEST_TMP!\dk" >nul || exit /b 1
for %%Z in ("!TEST_TMP!\dk\docker_builder.cmd") do set "_DK1=%%~zZ"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\docker\create_docker_builder.cmd" -i "!TEST_TMP!\dk" >nul || exit /b 1
for %%Z in ("!TEST_TMP!\dk\docker_builder.cmd") do set "_DK2=%%~zZ"
if not "!_DK1!"=="!_DK2!" (
    echo [FAIL] create_docker_builder.cmd is not 2x idempotent >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)

echo ==^> [7/8] Testing package-as format shift in synthesis\cli.cmd...
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as linux-distro --help >nul || (
    echo [FAIL] libscript.cmd package-as linux-distro --help failed >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)

echo ==^> [8/8] Testing audit_tiers.cmd .jq and tests\ legacy path detection and nginx test_merge.cmd...
set "_LEG_SEG=orchestration"
if not exist "!TEST_TMP!\tier_jq\engine\solver" mkdir "!TEST_TMP!\tier_jq\engine\solver"
> "!TEST_TMP!\tier_jq\engine\solver\bad.jq" echo "_lib/!_LEG_SEG!/mirage"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\audit_tiers.cmd" --root "!TEST_TMP!\tier_jq" >nul 2>&1
if not errorlevel 1 (
    echo [FAIL] audit_tiers.cmd failed to reject stale legacy !_LEG_SEG! path in .jq file >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)
del /f /q "!TEST_TMP!\tier_jq\engine\solver\bad.jq" >nul 2>&1
if not exist "!TEST_TMP!\tier_jq\tests" mkdir "!TEST_TMP!\tier_jq\tests"
> "!TEST_TMP!\tier_jq\tests\bad_test.cmd" echo @echo "_lib/!_LEG_SEG!/packagers"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\audit_tiers.cmd" --root "!TEST_TMP!\tier_jq" >nul 2>&1
if not errorlevel 1 (
    echo [FAIL] audit_tiers.cmd failed to reject stale legacy !_LEG_SEG! path under tests\ >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\_lib\web-servers\nginx\test_merge.cmd" >nul || (
    echo [FAIL] nginx test_merge.cmd failed >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)

set "STACK="
REM wincheck disable=CMD2013
set "PHP_FPM_LISTEN=unix:/run/php/php-fpm.sock"
call "!LIBSCRIPT_ROOT_DIR!\_lib\web-servers\httpd\create_server_block.cmd" > "!TEST_TMP!\httpd_vhost.conf" || (
    echo [FAIL] httpd create_server_block.cmd failed >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)
REM wincheck disable=CMD2013
set "PHP_FPM_LISTEN="
findstr /C:"proxy:unix:/run/php/php-fpm.sock|fcgi://localhost" "!TEST_TMP!\httpd_vhost.conf" >nul 2>&1 || (
    echo [FAIL] httpd create_server_block.cmd missing unix socket SetHandler >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)

echo ==^> [9/9] Testing audit_schema_vars.cmd Windows CRLF jq handling and audit_standards.cmd ln -s detection...
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\audit_schema_vars.cmd" "!LIBSCRIPT_ROOT_DIR!\_lib\app-servers\jetstream" "!LIBSCRIPT_ROOT_DIR!\_lib\web-servers\caddy" "!LIBSCRIPT_ROOT_DIR!\_lib\app-servers\gunicorn" >nul || (
    echo [FAIL] audit_schema_vars.cmd failed on jetstream/caddy/gunicorn >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)
(
    echo #^^!/bin/sh
    echo # ## Overview
    echo # Synthetic fixture verifying unguarded ln -s detection.
    echo # ## Usage
    echo # ./bad_ln.sh
    echo set -feu
    echo if [ "${SCRIPT_NAME-}" ]; then THIS_FILE="${SCRIPT_NAME}"; elif [ "${ZSH_VERSION-}" ]; then
    echo   # shellcheck disable=SC2296
    echo   THIS_FILE="${(%):-%x}"
    echo else THIS_FILE="${0}"; fi
    echo case "${STACK+x}" in *':'"${THIS_FILE}"':'*^) exit 0 ;; esac
    echo export STACK="${STACK:-}${THIS_FILE}"':'
    echo SCRIPT_DIR=$^(cd -- "$(dirname -- "${THIS_FILE}")" ^&^& pwd^)
    echo : "${LIBSCRIPT_ROOT_DIR:=${SCRIPT_DIR}}"
    echo printf 'cat ^<^< GEN_H ^> out.sh\n' ^>/dev/null
    echo ln -s src dst
) > "!TEST_TMP!\bad_ln.sh"
> "!TEST_TMP!\bad_ln.cmd" echo @echo off
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\audit_standards.cmd" "!TEST_TMP!\bad_ln.sh" >nul 2>&1
if not errorlevel 1 (
    echo [FAIL] audit_standards.cmd failed to reject unguarded ln -s >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)

echo ==^> [10/10] Testing BATCH_ESCAPED_PIPE, DISALLOWED_VERSION_MANAGER, and list.cmd discovery...
> "!TEST_TMP!\bad_pipe.cmd" echo @echo off
>> "!TEST_TMP!\bad_pipe.cmd" echo REM # bad_pipe.cmd
>> "!TEST_TMP!\bad_pipe.cmd" echo REM ## Overview
>> "!TEST_TMP!\bad_pipe.cmd" echo REM Synthetic fixture verifying BATCH_ESCAPED_PIPE and DISALLOWED_VERSION_MANAGER.
>> "!TEST_TMP!\bad_pipe.cmd" echo REM ## Usage
>> "!TEST_TMP!\bad_pipe.cmd" echo REM bad_pipe.cmd
>> "!TEST_TMP!\bad_pipe.cmd" echo setlocal EnableDelayedExpansion
>> "!TEST_TMP!\bad_pipe.cmd" echo set "THIS_FILE=%%~f0"
>> "!TEST_TMP!\bad_pipe.cmd" echo if defined STACK echo "%%STACK%%" ^| findstr /I /C:":%%THIS_FILE%%:" ^>nul 2^>^&1
>> "!TEST_TMP!\bad_pipe.cmd" echo set "LIBSCRIPT_ROOT_DIR=."
>> "!TEST_TMP!\bad_pipe.cmd" echo git ls-remote --tags "https://example.invalid/repo" 2^^^>nul ^^^| findstr /R "[0-9]"
>> "!TEST_TMP!\bad_pipe.cmd" echo exit /b 0
> "!TEST_TMP!\bad_pipe.sh" echo #^^!/bin/sh
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\devtools\audit\audit_standards.cmd" "!TEST_TMP!\bad_pipe.cmd" >nul 2>&1
if not errorlevel 1 (
    echo [FAIL] audit_standards.cmd failed to reject unparenthesized 2^^>nul ^^| batch pipeline >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" list > "!TEST_TMP!\list_out.txt" 2>nul
findstr /I /C:"jq" "!TEST_TMP!\list_out.txt" >nul 2>&1 || (
    echo [FAIL] libscript.cmd list failed to discover jq component >&2
    rmdir /s /q "!TEST_TMP!" >nul 2>&1
    exit /b 1
)

rmdir /s /q "!TEST_TMP!" >nul 2>&1
echo [PASS] All Windows standards remediation checks passed.
exit /b 0
