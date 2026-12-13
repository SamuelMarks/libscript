@echo off
REM # hydrate_offline_cache.cmd
REM ## Overview
REM Hydrates and verifies the macOS (darwin-arm64 / darwin-x64) offline air-gapped artifact cache on Windows hosts using native Batch and jq without PowerShell.
REM ## Usage
REM call synthesis\macos\hydrate_offline_cache.cmd [--manifest <path>] [--cache-dir <dir>] [--platform <darwin-arm64|darwin-x64>] [--verify-only]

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
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
if "!LIBSCRIPT_CACHE_DIR!"=="" set "LIBSCRIPT_CACHE_DIR="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
set "_DELEGATE_DISTRO=0"
call :prescan_distro %*
if "!_DELEGATE_DISTRO!"=="1" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\synthesis\common\hydrate_distro_cache.cmd" --platform macos %*
    exit /b !ERRORLEVEL!
)

set "TARGET_PLATFORM=darwin-arm64"
set "_ARCH_SHORT=arm64"
set "MANIFEST_PATH=!LIBSCRIPT_ROOT_DIR!\workloads\apps\openedx\offline_bundle.macos.json"
set "CACHE_DIR="
set "VERIFY_ONLY=0"
set "HYDRATE_WHEELS=0"
set "HYDRATE_CODEBASE=0"
set "TARGET_COMPONENT="
set "_HELP=0"
call :parse_args %*
if errorlevel 1 exit /b 1
if "!_HELP!"=="1" (
    call :show_help
    exit /b 0
)
goto :run_hydration

REM ## parse_args
REM Parses CLI flags for macOS offline cache hydration and verification.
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
) else if /i "!_A!"=="--manifest" (
    set "MANIFEST_PATH=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--manifest=" (
    set "MANIFEST_PATH=!_A:~11!"
) else if /i "!_A!"=="--cache-dir" (
    set "CACHE_DIR=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,12!"=="--cache-dir=" (
    set "CACHE_DIR=!_A:~12!"
) else if /i "!_A!"=="--platform" (
    set "TARGET_PLATFORM=%~2"
    if /i "!TARGET_PLATFORM!"=="darwin-x64" set "_ARCH_SHORT=x64"
    if /i "!TARGET_PLATFORM!"=="x64" (
        set "TARGET_PLATFORM=darwin-x64"
        set "_ARCH_SHORT=x64"
    )
    set "_SHIFT=2"
) else if /i "!_A:~0,11!"=="--platform=" (
    set "TARGET_PLATFORM=!_A:~11!"
    if /i "!TARGET_PLATFORM!"=="darwin-x64" set "_ARCH_SHORT=x64"
    if /i "!TARGET_PLATFORM!"=="x64" (
        set "TARGET_PLATFORM=darwin-x64"
        set "_ARCH_SHORT=x64"
    )
) else if /i "!_A!"=="--arch" (
    if /i "%~2"=="x64" (
        set "TARGET_PLATFORM=darwin-x64"
        set "_ARCH_SHORT=x64"
    ) else (
        set "TARGET_PLATFORM=darwin-arm64"
        set "_ARCH_SHORT=arm64"
    )
    set "_SHIFT=2"
) else if /i "!_A:~0,7!"=="--arch=" (
    if /i "!_A:~7!"=="x64" (
        set "TARGET_PLATFORM=darwin-x64"
        set "_ARCH_SHORT=x64"
    ) else (
        set "TARGET_PLATFORM=darwin-arm64"
        set "_ARCH_SHORT=arm64"
    )
) else if /i "!_A!"=="--component" (
    set "TARGET_COMPONENT=%~2"
    set "_SHIFT=2"
) else if /i "!_A:~0,12!"=="--component=" (
    set "TARGET_COMPONENT=!_A:~12!"
) else if /i "!_A!"=="--verify-only" (
    set "VERIFY_ONLY=1"
) else if /i "!_A!"=="--wheels" (
    set "HYDRATE_WHEELS=1"
) else if /i "!_A!"=="--codebase" (
    set "HYDRATE_CODEBASE=1"
) else (
    echo [ERROR] Unknown option: !_A! 1>&2
    exit /b 1
)
shift
if "!_SHIFT!"=="2" shift
goto :parse_args

REM ## show_help
REM Displays command-line usage instructions and available options.
:show_help
echo Usage: %~nx0 [OPTIONS]
echo.
echo Options:
echo   --manifest ^<path^>    Path to offline_bundle.macos.json manifest
echo   --cache-dir ^<dir^>    Target cache staging directory ^(default: cache\macos-^<arch^>^)
echo   --platform ^<plat^>    Target macOS platform ^(darwin-arm64 or darwin-x64^)
echo   --arch ^<arch^>        Target architecture alias ^(arm64 or x64^)
echo   --component ^<name^>   Filter by component ^(mysql, redis, mongodb, python, nodejs, meilisearch, caddy, codebase, wheels, all^)
echo   --verify-only        Validate SHA-256 hashes of cached files without downloading
echo   --wheels             Include Python wheels hydration
echo   --codebase           Include codebase archives hydration
echo   --help, -h           Show this help text
exit /b 0

REM ## run_hydration
REM Resolves jq, flattens the target artifact list for TARGET_PLATFORM, and verifies or downloads each entry.
:run_hydration
if "!CACHE_DIR!"=="" (
    if not "!LIBSCRIPT_CACHE_DIR!"=="" (
        set "CACHE_DIR=!LIBSCRIPT_CACHE_DIR!"
    ) else (
        set "CACHE_DIR=!LIBSCRIPT_ROOT_DIR!\cache\macos-!_ARCH_SHORT!"
    )
)
if not exist "!MANIFEST_PATH!" (
    echo [ERROR] Manifest file not found at: !MANIFEST_PATH! 1>&2
    exit /b 1
)
call :resolve_jq
if "!JQ_BIN!"=="" (
    echo [ERROR] jq is required for hydrate_offline_cache.cmd ^(run: libscript.cmd install jq latest^) 1>&2
    exit /b 1
)

for %%S in (runtimes databases webservers applications wheels npm codebase) do (
    if not exist "!CACHE_DIR!\%%S" mkdir "!CACHE_DIR!\%%S" 2>nul
)

set "TMP_WORK=!_LS_TMP!\ls_mac_hydrate_%RANDOM%"
if not exist "!TMP_WORK!" mkdir "!TMP_WORK!"
set "JQ_LIST=!TMP_WORK!\list.jq"
(
    echo def res^($sec; $k; $f^): ^(.platforms[$plat][$sec][$k][$f]^) // ^(.[$sec][$k].platforms[$plat][$f]^) // ^(.[$sec][$k][$f]^) // "";
    echo [
    echo   ^(^(.runtimes // {} ^| keys[]^) as $k ^| {sub: "runtimes", comp: $k, fn: res^("runtimes"; $k; "filename"^), url: res^("runtimes"; $k; "url"^), sha: res^("runtimes"; $k; "sha256"^)}^),
    echo   ^(^(.databases // {} ^| keys[]^) as $k ^| {sub: "databases", comp: $k, fn: res^("databases"; $k; "filename"^), url: res^("databases"; $k; "url"^), sha: res^("databases"; $k; "sha256"^)}^),
    echo   ^(^(.webservers // {} ^| keys[]^) as $k ^| {sub: "webservers", comp: $k, fn: res^("webservers"; $k; "filename"^), url: res^("webservers"; $k; "url"^), sha: res^("webservers"; $k; "sha256"^)}^),
    echo   ^(^(.applications // {} ^| keys[]^) as $k ^| {sub: "applications", comp: $k, fn: res^("applications"; $k; "filename"^), url: res^("applications"; $k; "url"^), sha: res^("applications"; $k; "sha256"^)}^),
    echo   ^(^(.wheels.packages // [] ^| .[]^) ^| {sub: "wheels", comp: "wheels", fn: .filename, url: .url, sha: .sha256}^),
    echo   ^(if .codebase.archive_filename then {sub: "codebase", comp: "codebase", fn: .codebase.archive_filename, url: .codebase.archive_url, sha: .codebase.archive_sha256} else empty end^),
    echo   ^(^(.codebase.demo_content // [] ^| .[]^) ^| {sub: "codebase", comp: "codebase", fn: .filename, url: .url, sha: .sha256}^)
    echo ] ^| map^(select^(.fn ^^!= "" and ^($comp == "" or $comp == "all" or .comp == $comp or ^(.comp == "wheels" and $hw == "1"^) or ^(.comp == "codebase" and $hc == "1"^)^)^)^) ^| .[] ^| "\(.sub)|\(.fn)|\(.url)|\(.sha)"
) > "!JQ_LIST!"

set "ITEMS_TXT=!TMP_WORK!\items.txt"
"!JQ_BIN!" -r --arg plat "!TARGET_PLATFORM!" --arg comp "!TARGET_COMPONENT!" --arg hw "!HYDRATE_WHEELS!" --arg hc "!HYDRATE_CODEBASE!" -f "!JQ_LIST!" "!MANIFEST_PATH!" > "!ITEMS_TXT!"

set "TOTAL_ERRORS=0"
for /f "usebackq tokens=1,2,3,4 delims=|" %%A in ("!ITEMS_TXT!") do (
    call :process_entry "%%A" "%%B" "%%C" "%%D"
)

copy /y "!MANIFEST_PATH!" "!CACHE_DIR!\manifest.json" >nul
set "SUMS_FILE=!CACHE_DIR!\checksums.sha256"
type nul > "!SUMS_FILE!"
for %%S in (runtimes databases webservers applications wheels codebase) do (
    for %%F in ("!CACHE_DIR!\%%S\*") do (
        if exist "%%~fF" if /i not "%%~xF"==".pruned" (
            call :compute_sha256 "%%~fF"
            if not "!FILE_SHA!"=="" (
                echo(!FILE_SHA!  %%~nxF>>"!SUMS_FILE!"
            )
        )
    )
)

rmdir /s /q "!TMP_WORK!" >nul 2>&1
if not "!TOTAL_ERRORS!"=="0" (
    echo [ERROR] macOS offline cache hydration completed with !TOTAL_ERRORS! failure^(s^). 1>&2
    exit /b 1
)
echo [INFO] macOS offline cache ^(!TARGET_PLATFORM!^) hydrated and verified successfully at !CACHE_DIR!
exit /b 0

REM ## process_entry
REM Verifies or downloads a single offline cache item and validates its SHA-256 hash.
:process_entry
set "_SUB=%~1"
set "_FN=%~2"
set "_URL=%~3"
set "_EXP=%~4"
set "_DST=!CACHE_DIR!\!_SUB!\!_FN!"

if exist "!_DST!" (
    if exist "!_DST!.pruned" (
        echo [INFO]  [VALID] [!_SUB!] !_FN! ^(pruned macOS archive verified^)
        exit /b 0
    )
    call :compute_sha256 "!_DST!"
    if /i "!FILE_SHA!"=="!_EXP!" (
        echo [INFO]  [VALID] [!_SUB!] !_FN! matches SHA-256
        exit /b 0
    )
    echo [WARN]  [CORRUPT] [!_SUB!] !_FN! hash mismatch 1>&2
    if "!VERIFY_ONLY!"=="1" (
        set /a TOTAL_ERRORS+=1
        exit /b 1
    )
    del /f /q "!_DST!" 2>nul
)

if "!VERIFY_ONLY!"=="1" (
    echo [ERROR] [MISSING] [!_SUB!] !_FN! is absent from cache. 1>&2
    set /a TOTAL_ERRORS+=1
    exit /b 1
)

echo [INFO]  [FETCHING] [!_SUB!] !_FN! ^(!TARGET_PLATFORM!^) from !_URL!...
REM wincheck disable=CMD2013
set "LIBSCRIPT_DISABLE_CHECKSUM_TXT_UPDATE=1"
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_download "!_URL!" "!_DST!" "SKIP"
if errorlevel 1 (
    echo [ERROR] Failed to download !_URL! 1>&2
    set /a TOTAL_ERRORS+=1
    exit /b 1
)
call :compute_sha256 "!_DST!"
if /i not "!FILE_SHA!"=="!_EXP!" (
    echo [ERROR] [FAIL] Checksum mismatch on !_FN! ^(got !FILE_SHA!, expected !_EXP!^) 1>&2
    del /f /q "!_DST!" 2>nul
    set /a TOTAL_ERRORS+=1
    exit /b 1
)
echo [INFO]  [STORED] [!_SUB!] !_FN! verified and cached.
exit /b 0

REM ## compute_sha256
REM Computes lowercase 64-char SHA-256 digest of %1 into FILE_SHA using sha256sum or certutil.
:compute_sha256
set "FILE_SHA="
where sha256sum >nul 2>&1
if not errorlevel 1 (
    for /f "tokens=1" %%H in ('sha256sum "%~1"') do set "FILE_SHA=%%H"
    exit /b 0
)
for /f "skip=1 tokens=1" %%H in ('certutil -hashfile "%~1" SHA256 2^>nul') do (
    if "!FILE_SHA!"=="" set "FILE_SHA=%%H"
)
exit /b 0

REM ## resolve_jq
REM Locates or bootstraps jq.exe via LibScript component isolation.
:resolve_jq
set "JQ_BIN="
for /f "delims=" %%P in ('where jq.exe 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if "!JQ_BIN!"=="" for /f "delims=" %%P in ('where jq 2^>nul') do if "!JQ_BIN!"=="" set "JQ_BIN=%%P"
if not "!JQ_BIN!"=="" exit /b 0
set "_LS_H=%LIBSCRIPT_HOME%"
if "!_LS_H!"=="" set "_LS_H=%USERPROFILE%\.libscript"
if exist "!_LS_H!\jq\default\bin\jq.exe" (
    set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
    exit /b 0
)
if exist "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" install jq latest >nul 2>&1
    if exist "!_LS_H!\jq\default\bin\jq.exe" set "JQ_BIN=!_LS_H!\jq\default\bin\jq.exe"
)
exit /b 0

REM ## prescan_distro
REM Pre-scans CLI arguments for distro-variant or OCI hydration flags.
:prescan_distro
if "%~1"=="" if "%1"=="" exit /b 0
set "_PA=%~1"
if /i "!_PA:~0,16!"=="--variant=distro" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
if /i "!_PA!"=="--variant" (
    set "_PA2=%~2"
    if /i "!_PA2:~0,6!"=="distro" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
)
if /i "!_PA!"=="--prefer-distro" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
if /i "!_PA!"=="--include-oci" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
if /i "!_PA!"=="--oci" ( set "_DELEGATE_DISTRO=1" & exit /b 0 )
shift
goto :prescan_distro
