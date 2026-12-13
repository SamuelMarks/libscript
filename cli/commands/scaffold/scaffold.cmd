@echo off
REM # scaffold.cmd
REM ## Overview
REM Interactive prompter and non-interactive JSON generator for creating new Tier 1 LibScript component-package-managers under `_lib\<category>\<component>\` on Windows.
REM ## Usage
REM .\libscript.cmd scaffold [--interactive | --from-json=<file>] [--export-json=<file>] [--force] [--dry-run]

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

set "SCAF_MODE=interactive"
set "SCAF_FROM_JSON="
set "SCAF_EXPORT_JSON="
set "SCAF_FORCE=0"
set "SCAF_DRY_RUN=0"

set "SCAF_NAME="
set "SCAF_TIER=T1"
set "SCAF_TITLE="
set "SCAF_CATEGORY="
set "SCAF_DESCRIPTION="
set "SCAF_PROVIDES="
set "SCAF_CONFLICTS="
set "SCAF_BINARY_NAME="
set "SCAF_INSTALL_METHOD=libscript_native"
set "SCAF_VERSION_SCHEME=github-release"
set "SCAF_DEFAULT_VERSION=latest"
set "SCAF_VERSION_ALIASES=latest,lts"
set "SCAF_REPOSITORY="
set "SCAF_GITHUB_REPO="
set "SCAF_TAG_PREFIX=v"
set "SCAF_URL_UNIX="
set "SCAF_URL_WINDOWS="
set "SCAF_RELEASES_URL="
set "SCAF_ARCHIVE_UNIX=auto"
set "SCAF_ARCHIVE_WINDOWS=auto"
set "SCAF_STRIP_COMPONENTS=1"
set "SCAF_SRC_LANG=c"
set "SCAF_SRC_BUILD_SYS=autotools"
set "SCAF_SRC_FALLBACK_VER=1.0.0"
set "SCAF_SRC_URL_TPL="
set "SCAF_OS_WHITELIST=all"
set "SCAF_OS_BLACKLIST="
set "SCAF_ARCH_WHITELIST=all"
set "SCAF_ARCH_BLACKLIST="
set "SCAF_OS_SCRIPTS="
set "SCAF_CAPABILITIES="
set "SCAF_IS_SERVICE=false"
set "SCAF_PORTS="
set "SCAF_ENABLE_HOOKS=false"
set "SCAF_MULTITENANT=false"
set "SCAF_TEST_CMD="
set "SCAF_PKG_RAPPS="
set "_SCAF_HELP=0"
call :parse_args %*
if "!_SCAF_HELP!"=="1" (
    call :show_scaffold_help
    exit /b !errorlevel!
)
goto :args_done

REM ## parse_args
REM Parses CLI flags for the Windows component scaffolder.
:parse_args
if "%~1"=="" exit /b 0
set "arg=%~1"
if /i "!arg!"=="--help" set "_SCAF_HELP=1"
if /i "!arg!"=="-h" set "_SCAF_HELP=1"
if /i "!arg!"=="/?" set "_SCAF_HELP=1"
if /i "!arg!"=="-?" set "_SCAF_HELP=1"
if "!_SCAF_HELP!"=="1" exit /b 0
set "_SC_SH=1"
if /i "!arg!"=="scaffold" (
    set "_SC_SH=1"
) else if /i "!arg!"=="new-component" (
    set "_SC_SH=1"
) else if /i "!arg!"=="--interactive" (
    set "SCAF_MODE=interactive"
) else if /i "!arg!"=="-i" (
    set "SCAF_MODE=interactive"
) else if /i "!arg!"=="--non-interactive" (
    set "SCAF_MODE=non-interactive"
) else if /i "!arg!"=="--force" (
    set "SCAF_FORCE=1"
) else if /i "!arg!"=="-f" (
    set "SCAF_FORCE=1"
) else if /i "!arg!"=="--dry-run" (
    set "SCAF_DRY_RUN=1"
) else if /i "!arg!"=="-n" (
    set "SCAF_DRY_RUN=1"
) else if /i "!arg!"=="--service" (
    set "SCAF_IS_SERVICE=true"
) else if /i "!arg!"=="--hooks" (
    set "SCAF_ENABLE_HOOKS=true"
) else if /i "!arg!"=="--multitenant" (
    set "SCAF_MULTITENANT=true"
) else if /i "!arg:~0,12!"=="--from-json=" (
    set "SCAF_FROM_JSON=!arg:~12!"
    set "SCAF_MODE=json"
) else if /i "!arg!"=="--from-json" (
    set "SCAF_FROM_JSON=%~2"
    set "SCAF_MODE=json"
    set "_SC_SH=2"
) else if /i "!arg:~0,14!"=="--export-json=" (
    set "SCAF_EXPORT_JSON=!arg:~14!"
) else if /i "!arg!"=="--export-json" (
    set "SCAF_EXPORT_JSON=%~2"
    set "_SC_SH=2"
) else if /i "!arg:~0,7!"=="--name=" (
    set "SCAF_NAME=!arg:~7!"
) else if /i "!arg:~0,7!"=="--tier=" (
    set "SCAF_TIER=!arg:~7!"
) else if /i "!arg:~0,8!"=="--title=" (
    set "SCAF_TITLE=!arg:~8!"
) else if /i "!arg:~0,11!"=="--category=" (
    set "SCAF_CATEGORY=!arg:~11!"
) else if /i "!arg:~0,14!"=="--description=" (
    set "SCAF_DESCRIPTION=!arg:~14!"
) else if /i "!arg:~0,11!"=="--provides=" (
    set "SCAF_PROVIDES=!arg:~11!"
) else if /i "!arg:~0,12!"=="--conflicts=" (
    set "SCAF_CONFLICTS=!arg:~12!"
) else if /i "!arg:~0,14!"=="--binary-name=" (
    set "SCAF_BINARY_NAME=!arg:~14!"
) else if /i "!arg:~0,17!"=="--install-method=" (
    set "SCAF_INSTALL_METHOD=!arg:~17!"
) else if /i "!arg:~0,17!"=="--version-scheme=" (
    set "SCAF_VERSION_SCHEME=!arg:~17!"
) else if /i "!arg:~0,18!"=="--version-aliases=" (
    set "SCAF_VERSION_ALIASES=!arg:~18!"
) else if /i "!arg:~0,14!"=="--github-repo=" (
    set "SCAF_GITHUB_REPO=!arg:~14!"
) else if /i "!arg:~0,13!"=="--tag-prefix=" (
    set "SCAF_TAG_PREFIX=!arg:~13!"
) else if /i "!arg:~0,6!"=="--url=" (
    set "SCAF_URL_UNIX=!arg:~6!"
) else if /i "!arg:~0,10!"=="--win-url=" (
    set "SCAF_URL_WINDOWS=!arg:~10!"
) else if /i "!arg:~0,15!"=="--releases-url=" (
    set "SCAF_RELEASES_URL=!arg:~15!"
) else if /i "!arg:~0,15!"=="--capabilities=" (
    set "SCAF_CAPABILITIES=!arg:~15!"
    set "_SC_CAP_PAD=,!SCAF_CAPABILITIES!,"
    if defined _SC_CAP_PAD if not "!_SC_CAP_PAD:,service-daemon,=!"=="!_SC_CAP_PAD!" set "SCAF_IS_SERVICE=true"
) else if /i "!arg:~0,10!"=="--service=" (
    set "SCAF_IS_SERVICE=!arg:~10!"
) else if /i "!arg:~0,9!"=="--binary=" (
    set "SCAF_BINARY_NAME=!arg:~9!"
) else if /i "!arg:~0,18!"=="--default-version=" (
    set "SCAF_DEFAULT_VERSION=!arg:~18!"
) else if /i "!arg:~0,15!"=="--default-port=" (
    set "SCAF_PORTS=!arg:~15!"
) else if /i "!arg:~0,5!"=="--os=" (
    set "SCAF_OS_WHITELIST=!arg:~5!"
) else if /i "!arg:~0,15!"=="--os-blacklist=" (
    set "SCAF_OS_BLACKLIST=!arg:~15!"
) else if /i "!arg:~0,7!"=="--arch=" (
    set "SCAF_ARCH_WHITELIST=!arg:~7!"
) else if /i "!arg:~0,17!"=="--arch-blacklist=" (
    set "SCAF_ARCH_BLACKLIST=!arg:~17!"
) else if /i "!arg:~0,13!"=="--os-scripts=" (
    set "SCAF_OS_SCRIPTS=!arg:~13!"
) else if /i "!arg:~0,8!"=="--ports=" (
    set "SCAF_PORTS=!arg:~8!"
) else if /i "!arg:~0,11!"=="--test-cmd=" (
    set "SCAF_TEST_CMD=!arg:~11!"
)
shift
if "!_SC_SH!"=="2" shift
goto :parse_args

REM ## args_done
REM Continues execution after CLI flags are parsed.
:args_done
if /i "!SCAF_MODE!"=="json" (
    call :parse_json_spec "!SCAF_FROM_JSON!"
    if errorlevel 1 exit /b 1
)
if /i "!SCAF_MODE!"=="interactive" (
    call :run_interactive_prompter
    if errorlevel 1 exit /b 1
)

if "!SCAF_NAME!"=="" (
    echo [ERROR] Component name is required. >&2
    exit /b 1
)
if "!SCAF_TIER!"=="" set "SCAF_TIER=T1"
if "!SCAF_CATEGORY!"=="" set "SCAF_CATEGORY=utilities"
if "!SCAF_TITLE!"=="" set "SCAF_TITLE=!SCAF_NAME!"
if "!SCAF_DESCRIPTION!"=="" set "SCAF_DESCRIPTION=Installs and manages !SCAF_TITLE! across supported platforms."
if "!SCAF_PROVIDES!"=="" set "SCAF_PROVIDES=!SCAF_NAME!"
if "!SCAF_BINARY_NAME!"=="" set "SCAF_BINARY_NAME=!SCAF_NAME!"
if /i "!SCAF_INSTALL_METHOD!"=="prebuilt-archive" set "SCAF_INSTALL_METHOD=libscript_native"
if /i "!SCAF_INSTALL_METHOD!"=="system-package-manager" set "SCAF_INSTALL_METHOD=system"
if "!SCAF_CAPABILITIES!"=="" (
    if /i "!SCAF_TIER!"=="T2" (
        set "SCAF_CAPABILITIES=sysroot-package"
    ) else (
        set "SCAF_CAPABILITIES=userland-package"
    )
)
set "_SC_CAP_PAD=,!SCAF_CAPABILITIES!,"
if defined _SC_CAP_PAD if not "!_SC_CAP_PAD:,service-daemon,=!"=="!_SC_CAP_PAD!" set "SCAF_IS_SERVICE=true"
if /i "!SCAF_IS_SERVICE!"=="true" (
    if defined _SC_CAP_PAD if "!_SC_CAP_PAD:,service-daemon,=!"=="!_SC_CAP_PAD!" set "SCAF_CAPABILITIES=!SCAF_CAPABILITIES!,service-daemon"
)
if not "!SCAF_GITHUB_REPO!"=="" (
    if "!SCAF_REPOSITORY!"=="" set "SCAF_REPOSITORY=https://github.com/!SCAF_GITHUB_REPO!"
    if "!SCAF_RELEASES_URL!"=="" set "SCAF_RELEASES_URL=https://api.github.com/repos/!SCAF_GITHUB_REPO!/releases/latest"
    if "!SCAF_URL_UNIX!"=="" set "SCAF_URL_UNIX=https://github.com/!SCAF_GITHUB_REPO!/releases/download/!SCAF_TAG_PREFIX!{VERSION}/!SCAF_NAME!-{VERSION}.tar.gz"
    if "!SCAF_URL_WINDOWS!"=="" set "SCAF_URL_WINDOWS=https://github.com/!SCAF_GITHUB_REPO!/releases/download/!SCAF_TAG_PREFIX!{VERSION}/!SCAF_NAME!-{VERSION}-windows.zip"
)
if "!SCAF_URL_UNIX!"=="" set "SCAF_URL_UNIX=https://example.com/releases/!SCAF_NAME!-{VERSION}.tar.gz"
if "!SCAF_URL_WINDOWS!"=="" set "SCAF_URL_WINDOWS=https://example.com/releases/!SCAF_NAME!-{VERSION}-windows.zip"
if "!SCAF_RELEASES_URL!"=="" set "SCAF_RELEASES_URL=https://example.com/releases"
if "!SCAF_TEST_CMD!"=="" set "SCAF_TEST_CMD=!SCAF_BINARY_NAME! --version"

if not "!SCAF_EXPORT_JSON!"=="" (
    call :export_spec_to_json "!SCAF_EXPORT_JSON!"
)

set "COMP_TARGET_DIR=!LIBSCRIPT_ROOT_DIR!\_lib\!SCAF_CATEGORY!\!SCAF_NAME!"
if "!SCAF_DRY_RUN!"=="1" (
    echo [DRY-RUN] Would scaffold component at !COMP_TARGET_DIR!
    exit /b 0
)
if not exist "!COMP_TARGET_DIR!" mkdir "!COMP_TARGET_DIR!"
call :synthesize_component_batch "!COMP_TARGET_DIR!"
echo [SUCCESS] Component !SCAF_CATEGORY!/!SCAF_NAME! scaffolded at !COMP_TARGET_DIR!
goto :_scaf_exit_ok

REM ## parse_json_spec
REM Parses a JSON specification file using native jq first, falling back to PowerShell ConvertFrom-Json.
:parse_json_spec
set "_SPEC_FILE=%~1"
if not exist "!_SPEC_FILE!" (
    echo [ERROR] JSON specification file not found: !_SPEC_FILE! >&2
    exit /b 1
)
where jq >nul 2>&1
if errorlevel 1 (
    set "_SCAF_LS_HOME=%LIBSCRIPT_HOME%"
    if "!_SCAF_LS_HOME!"=="" set "_SCAF_LS_HOME=%USERPROFILE%\.libscript"
    if exist "!_SCAF_LS_HOME!\bin\jq.exe" call :scaf_prepend_path "!_SCAF_LS_HOME!\bin"
)
where jq >nul 2>&1
if errorlevel 1 (
    if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
        call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    )
)
where jq >nul 2>&1
if not errorlevel 1 (
    jq empty "!_SPEC_FILE!" >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Invalid JSON syntax in specification file: !_SPEC_FILE! >&2
        exit /b 1
    )
    for /f "usebackq delims=" %%V in (`jq -r ".name // empty" "!_SPEC_FILE!"`) do set "SCAF_NAME=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".tier // empty" "!_SPEC_FILE!"`) do set "SCAF_TIER=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".title // empty" "!_SPEC_FILE!"`) do set "SCAF_TITLE=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".category // empty" "!_SPEC_FILE!"`) do set "SCAF_CATEGORY=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".description // empty" "!_SPEC_FILE!"`) do set "SCAF_DESCRIPTION=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.provides | type) == $arr then (.provides | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_PROVIDES=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.conflicts | type) == $arr then (.conflicts | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_CONFLICTS=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".binary_name // empty" "!_SPEC_FILE!"`) do set "SCAF_BINARY_NAME=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".default_install_method // empty" "!_SPEC_FILE!"`) do set "SCAF_INSTALL_METHOD=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".version_scheme // .versioning_scheme // empty" "!_SPEC_FILE!"`) do set "SCAF_VERSION_SCHEME=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".default_version // empty" "!_SPEC_FILE!"`) do set "SCAF_DEFAULT_VERSION=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.version_aliases | type) == $arr then (.version_aliases | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_VERSION_ALIASES=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".repository // empty" "!_SPEC_FILE!"`) do set "SCAF_REPOSITORY=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".github_repo // empty" "!_SPEC_FILE!"`) do set "SCAF_GITHUB_REPO=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg tp "tag_prefix" --arg rtp "release_tag_prefix" "if has($tp) and .tag_prefix != null then (.tag_prefix | tostring) elif has($rtp) and .release_tag_prefix != null then (.release_tag_prefix | tostring) else empty end" "!_SPEC_FILE!"`) do set "SCAF_TAG_PREFIX=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".download_url_template_unix // empty" "!_SPEC_FILE!"`) do set "SCAF_URL_UNIX=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".download_url_template_windows // empty" "!_SPEC_FILE!"`) do set "SCAF_URL_WINDOWS=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".releases_url // empty" "!_SPEC_FILE!"`) do set "SCAF_RELEASES_URL=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".archive_format_unix // empty" "!_SPEC_FILE!"`) do set "SCAF_ARCHIVE_UNIX=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".archive_format_windows // empty" "!_SPEC_FILE!"`) do set "SCAF_ARCHIVE_WINDOWS=%%V"
    for /f "usebackq delims=" %%V in (`jq -r "if .strip_components != null then (.strip_components | tostring) else empty end" "!_SPEC_FILE!"`) do set "SCAF_STRIP_COMPONENTS=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.os_whitelist | type) == $arr then (.os_whitelist | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_OS_WHITELIST=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.os_blacklist | type) == $arr then (.os_blacklist | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_OS_BLACKLIST=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.arch_whitelist | type) == $arr then (.arch_whitelist | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_ARCH_WHITELIST=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.arch_blacklist | type) == $arr then (.arch_blacklist | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_ARCH_BLACKLIST=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.os_specific_scripts | type) == $arr then (.os_specific_scripts | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_OS_SCRIPTS=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.capabilities | type) == $arr then (.capabilities | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_CAPABILITIES=%%V"
    for /f "usebackq delims=" %%V in (`jq -r "if .is_service != null then (.is_service | tostring) elif .ProvidesService != null then (.ProvidesService | tostring) else empty end" "!_SPEC_FILE!"`) do set "SCAF_IS_SERVICE=%%V"
    for /f "usebackq delims=" %%V in (`jq -r --arg arr "array" --arg sep "," "if (.ports | type) == $arr then (.ports | map(tostring) | join($sep)) else empty end" "!_SPEC_FILE!"`) do set "SCAF_PORTS=%%V"
    for /f "usebackq delims=" %%V in (`jq -r "if .enable_hooks != null then (.enable_hooks | tostring) else empty end" "!_SPEC_FILE!"`) do set "SCAF_ENABLE_HOOKS=%%V"
    for /f "usebackq delims=" %%V in (`jq -r "if .multitenant != null then (.multitenant | tostring) else empty end" "!_SPEC_FILE!"`) do set "SCAF_MULTITENANT=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".test_command // empty" "!_SPEC_FILE!"`) do set "SCAF_TEST_CMD=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".source_build.language // empty" "!_SPEC_FILE!"`) do set "SCAF_SRC_LANG=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".source_build.build_system // empty" "!_SPEC_FILE!"`) do set "SCAF_SRC_BUILD_SYS=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".source_build.fallback_version // empty" "!_SPEC_FILE!"`) do set "SCAF_SRC_FALLBACK_VER=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".source_build.source_url_template // empty" "!_SPEC_FILE!"`) do set "SCAF_SRC_URL_TPL=%%V"
    for /f "usebackq delims=" %%V in (`jq -r ".pkg_mappings.rapps // empty" "!_SPEC_FILE!"`) do set "SCAF_PKG_RAPPS=%%V"
    exit /b 0
)
for /f "usebackq tokens=1,* delims==" %%K in (`powershell -NoProfile -Command "$j = Get-Content -Raw '!_SPEC_FILE!' | ConvertFrom-Json; if ($j.name) { 'SCAF_NAME=' + $j.name }; if ($j.tier) { 'SCAF_TIER=' + $j.tier }; if ($j.title) { 'SCAF_TITLE=' + $j.title }; if ($j.category) { 'SCAF_CATEGORY=' + $j.category }; if ($j.description) { 'SCAF_DESCRIPTION=' + $j.description }; if ($j.provides) { 'SCAF_PROVIDES=' + ($j.provides -join ',') }; if ($j.binary_name) { 'SCAF_BINARY_NAME=' + $j.binary_name }; if ($j.default_install_method) { 'SCAF_INSTALL_METHOD=' + $j.default_install_method }; if ($j.version_scheme) { 'SCAF_VERSION_SCHEME=' + $j.version_scheme }; if ($j.default_version) { 'SCAF_DEFAULT_VERSION=' + $j.default_version }; if ($j.version_aliases) { 'SCAF_VERSION_ALIASES=' + ($j.version_aliases -join ',') }; if ($j.repository) { 'SCAF_REPOSITORY=' + $j.repository }; if ($j.github_repo) { 'SCAF_GITHUB_REPO=' + $j.github_repo }; if ($null -ne $j.tag_prefix) { 'SCAF_TAG_PREFIX=' + $j.tag_prefix }; if ($j.download_url_template_unix) { 'SCAF_URL_UNIX=' + $j.download_url_template_unix }; if ($j.download_url_template_windows) { 'SCAF_URL_WINDOWS=' + $j.download_url_template_windows }; if ($j.releases_url) { 'SCAF_RELEASES_URL=' + $j.releases_url }; if ($j.os_whitelist) { 'SCAF_OS_WHITELIST=' + ($j.os_whitelist -join ',') }; if ($j.os_blacklist) { 'SCAF_OS_BLACKLIST=' + ($j.os_blacklist -join ',') }; if ($j.os_specific_scripts) { 'SCAF_OS_SCRIPTS=' + ($j.os_specific_scripts -join ',') }; if ($j.capabilities) { 'SCAF_CAPABILITIES=' + ($j.capabilities -join ',') }; if ($null -ne $j.is_service) { 'SCAF_IS_SERVICE=' + ([string]$j.is_service).ToLower() }; if ($j.ports) { 'SCAF_PORTS=' + ($j.ports -join ',') }; if ($null -ne $j.enable_hooks) { 'SCAF_ENABLE_HOOKS=' + ([string]$j.enable_hooks).ToLower() }; if ($null -ne $j.multitenant) { 'SCAF_MULTITENANT=' + ([string]$j.multitenant).ToLower() }; if ($j.test_command) { 'SCAF_TEST_CMD=' + $j.test_command }; if ($j.pkg_mappings -and $j.pkg_mappings.rapps) { 'SCAF_PKG_RAPPS=' + $j.pkg_mappings.rapps }"`) do (
    REM wincheck disable=CMD2013
    set "%%K=%%L"
)
exit /b 0

REM ## run_interactive_prompter
REM Prompts the user interactively on the Windows console for component metadata.
:run_interactive_prompter
echo.
echo +--------------------------------------------------------------------+
echo ^|       LibScript Component-Package-Manager Interactive Wizard       ^|
echo +--------------------------------------------------------------------+
echo.
set /p "SCAF_NAME=1. Component name (lowercase, e.g., fd, zoxide, ripgrep) [!SCAF_NAME!]: "
if "!SCAF_CATEGORY!"=="" set "SCAF_CATEGORY=utilities"
set /p "SCAF_CATEGORY=2. Component category [!SCAF_CATEGORY!]: "
if "!SCAF_TITLE!"=="" set "SCAF_TITLE=!SCAF_NAME!"
set /p "SCAF_TITLE=3. Human-readable title [!SCAF_TITLE!]: "
if "!SCAF_DESCRIPTION!"=="" set "SCAF_DESCRIPTION=Installs and manages !SCAF_TITLE! across supported platforms."
set /p "SCAF_DESCRIPTION=4. Concise description [!SCAF_DESCRIPTION!]: "
set /p "SCAF_INSTALL_METHOD=5. Default install method (libscript_native/system/from-source) [!SCAF_INSTALL_METHOD!]: "
set /p "SCAF_VERSION_SCHEME=6. Version scheme (github-release/semver/custom-url) [!SCAF_VERSION_SCHEME!]: "
if /i "!SCAF_VERSION_SCHEME!"=="github-release" (
    set /p "SCAF_GITHUB_REPO=   GitHub owner/repo (e.g., BurntSushi/ripgrep) [!SCAF_GITHUB_REPO!]: "
    set /p "SCAF_TAG_PREFIX=   Release tag prefix [!SCAF_TAG_PREFIX!]: "
)
set /p "SCAF_URL_UNIX=7. Default Unix download URL template [!SCAF_URL_UNIX!]: "
set /p "SCAF_URL_WINDOWS=8. Default Windows download URL template [!SCAF_URL_WINDOWS!]: "
set /p "SCAF_RELEASES_URL=9. Upstream releases URL [!SCAF_RELEASES_URL!]: "
if "!SCAF_BINARY_NAME!"=="" set "SCAF_BINARY_NAME=!SCAF_NAME!"
set /p "SCAF_BINARY_NAME=10. Primary binary executable name [!SCAF_BINARY_NAME!]: "
set /p "SCAF_OS_WHITELIST=11. OS whitelist (comma-separated) [!SCAF_OS_WHITELIST!]: "
if "!SCAF_EXPORT_JSON!"=="" (
    set /p "SCAF_EXPORT_JSON=12. Optional path to export answers as JSON spec (or ENTER to skip): "
)
exit /b 0

REM ## csv_to_json_str_array
REM Converts a comma-separated string in %~1 into a JSON string array in _CSV_JSON.
:csv_to_json_str_array
set "_CSV_REM=%~1"
set "_CSV_JSON=["
set "_CSV_FIRST=1"
set _CSV_PAIR=""
set "_CSV_DQ=!_CSV_PAIR:~0,1!"
goto :csv_str_loop

REM ## csv_str_loop
REM Iterates through comma-delimited tokens in _CSV_REM to assemble _CSV_JSON.
:csv_str_loop
if "!_CSV_REM!"=="" (
    set "_CSV_JSON=!_CSV_JSON!]"
    exit /b 0
)
set "_CSV_HEAD="
set "_CSV_TAIL="
for /f "tokens=1* delims=," %%A in ("!_CSV_REM!") do (
    set "_CSV_HEAD=%%A"
    set "_CSV_TAIL=%%B"
)
set "_CSV_REM=!_CSV_TAIL!"
for /f "tokens=* delims= " %%T in ("!_CSV_HEAD!") do set "_CSV_HEAD=%%T"
if not "!_CSV_HEAD!"=="" (
    if "!_CSV_FIRST!"=="1" (
        set "_CSV_JSON=!_CSV_JSON!!_CSV_DQ!!_CSV_HEAD!!_CSV_DQ!"
        set "_CSV_FIRST=0"
    ) else (
        set "_CSV_JSON=!_CSV_JSON!, !_CSV_DQ!!_CSV_HEAD!!_CSV_DQ!"
    )
)
goto :csv_str_loop

REM ## export_spec_to_json
REM Writes the collected specification to a JSON file.
:export_spec_to_json
set "_OUT_JSON=%~1"
call :csv_to_json_str_array "!SCAF_PROVIDES!"
set "_EXP_PROV=!_CSV_JSON!"
call :csv_to_json_str_array "!SCAF_OS_WHITELIST!"
set "_EXP_OSW=!_CSV_JSON!"
call :csv_to_json_str_array "!SCAF_OS_BLACKLIST!"
set "_EXP_OSB=!_CSV_JSON!"
call :csv_to_json_str_array "!SCAF_VERSION_ALIASES!"
set "_EXP_ALIASES=!_CSV_JSON!"
(
    echo {
    echo   "$schema": "./component-scaffold.schema.json",
    echo   "name": "!SCAF_NAME!",
    echo   "tier": "!SCAF_TIER!",
    echo   "title": "!SCAF_TITLE!",
    echo   "category": "!SCAF_CATEGORY!",
    echo   "description": "!SCAF_DESCRIPTION!",
    echo   "provides": !_EXP_PROV!,
    echo   "binary_name": "!SCAF_BINARY_NAME!",
    echo   "default_install_method": "!SCAF_INSTALL_METHOD!",
    echo   "version_scheme": "!SCAF_VERSION_SCHEME!",
    echo   "default_version": "!SCAF_DEFAULT_VERSION!",
    echo   "version_aliases": !_EXP_ALIASES!,
    echo   "github_repo": "!SCAF_GITHUB_REPO!",
    echo   "tag_prefix": "!SCAF_TAG_PREFIX!",
    echo   "download_url_template_unix": "!SCAF_URL_UNIX!",
    echo   "download_url_template_windows": "!SCAF_URL_WINDOWS!",
    echo   "releases_url": "!SCAF_RELEASES_URL!",
    echo   "os_whitelist": !_EXP_OSW!,
    echo   "os_blacklist": !_EXP_OSB!
    echo }
) > "!_OUT_JSON!"
echo [OK] Exported component scaffold JSON spec to !_OUT_JSON!
exit /b 0

REM ## compute_comp_prefix
REM Converts component name to uppercase and maps leading digits 0-9 to ZERO..NINE in pure Batch.
:compute_comp_prefix
set "_CP_IN=%~1"
set "COMP_PREFIX="
goto :cp_loop

REM ## cp_loop
REM Iterates character-by-character through _CP_IN to synthesize COMP_PREFIX.
:cp_loop
if "!_CP_IN!"=="" (
    if defined COMP_PREFIX (
        if "!COMP_PREFIX:~0,1!"=="0" set "COMP_PREFIX=ZERO!COMP_PREFIX:~1!"
        if "!COMP_PREFIX:~0,1!"=="1" set "COMP_PREFIX=ONE!COMP_PREFIX:~1!"
        if "!COMP_PREFIX:~0,1!"=="2" set "COMP_PREFIX=TWO!COMP_PREFIX:~1!"
        if "!COMP_PREFIX:~0,1!"=="3" set "COMP_PREFIX=THREE!COMP_PREFIX:~1!"
        if "!COMP_PREFIX:~0,1!"=="4" set "COMP_PREFIX=FOUR!COMP_PREFIX:~1!"
        if "!COMP_PREFIX:~0,1!"=="5" set "COMP_PREFIX=FIVE!COMP_PREFIX:~1!"
        if "!COMP_PREFIX:~0,1!"=="6" set "COMP_PREFIX=SIX!COMP_PREFIX:~1!"
        if "!COMP_PREFIX:~0,1!"=="7" set "COMP_PREFIX=SEVEN!COMP_PREFIX:~1!"
        if "!COMP_PREFIX:~0,1!"=="8" set "COMP_PREFIX=EIGHT!COMP_PREFIX:~1!"
        if "!COMP_PREFIX:~0,1!"=="9" set "COMP_PREFIX=NINE!COMP_PREFIX:~1!"
    )
    exit /b 0
)
set "_CP_CH=!_CP_IN:~0,1!"
set "_CP_IN=!_CP_IN:~1!"
set "_CP_OUT=_"
for %%C in (A B C D E F G H I J K L M N O P Q R S T U V W X Y Z 0 1 2 3 4 5 6 7 8 9) do (
    if /i "!_CP_CH!"=="%%C" set "_CP_OUT=%%C"
)
set "COMP_PREFIX=!COMP_PREFIX!!_CP_OUT!"
goto :cp_loop

REM ## resolve_scaffold_awk
REM Resolves native gawk or awk from PATH or _lib\utilities\gawk without PowerShell.
:resolve_scaffold_awk
set "_SCAF_AWK="
where gawk >nul 2>&1
if not errorlevel 1 (
    set "_SCAF_AWK=gawk"
    exit /b 0
)
where awk >nul 2>&1
if not errorlevel 1 (
    set "_SCAF_AWK=awk"
    exit /b 0
)
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\gawk\env.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\gawk\env.cmd" >nul 2>&1
)
where gawk >nul 2>&1
if not errorlevel 1 (
    set "_SCAF_AWK=gawk"
    exit /b 0
)
if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :depends gawk >nul 2>&1
)
where gawk >nul 2>&1
if not errorlevel 1 (
    set "_SCAF_AWK=gawk"
    exit /b 0
)
where awk >nul 2>&1
if not errorlevel 1 (
    set "_SCAF_AWK=awk"
    exit /b 0
)
exit /b 1

REM ## synthesize_component_batch
REM Generates the full Version Manager Contract component files using native Batch and gawk emit_templates.awk.
:synthesize_component_batch
set "_CDIR=%~1"
call :compute_comp_prefix "!SCAF_NAME!"
call :csv_to_json_str_array "!SCAF_PROVIDES!"
set "_PROV_JSON=!_CSV_JSON!"
call :csv_to_json_str_array "!SCAF_CAPABILITIES!"
set "_CAPS_JSON=!_CSV_JSON!"
call :csv_to_json_str_array "!SCAF_OS_WHITELIST!"
set "_OSW_JSON=!_CSV_JSON!"
call :csv_to_json_str_array "!SCAF_VERSION_ALIASES!"
set "_ALIASES_JSON=!_CSV_JSON!"
set "_OSB_JSON="
if not "!SCAF_OS_BLACKLIST!"=="" (
    call :csv_to_json_str_array "!SCAF_OS_BLACKLIST!"
    set "_OSB_JSON=!_CSV_JSON!"
)

if /i "!SCAF_ENABLE_HOOKS!"=="true" (
    if not exist "!_CDIR!\hooks" mkdir "!_CDIR!\hooks"
)
if /i "!SCAF_MULTITENANT!"=="true" (
    if not exist "!_CDIR!\hooks" mkdir "!_CDIR!\hooks"
)

set "_WRITE_MANIFEST=0"
if not exist "!_CDIR!\manifest.json" set "_WRITE_MANIFEST=1"
if "!SCAF_FORCE!"=="1" set "_WRITE_MANIFEST=1"
if "!_WRITE_MANIFEST!"=="1" (
    (
        echo {
        echo   "$schema": "../../../engine/schemas/manifest.schema.json",
        echo   "name": "!SCAF_NAME!",
        echo   "tier": "!SCAF_TIER!",
        echo   "title": "!SCAF_TITLE!",
        echo   "description": "!SCAF_DESCRIPTION!",
        echo   "category": "!SCAF_CATEGORY!",
        echo   "provides": !_PROV_JSON!,
        echo   "capabilities": !_CAPS_JSON!,
        if not "!_OSB_JSON!"=="" (
            echo   "os_whitelist": !_OSW_JSON!,
            echo   "os_blacklist": !_OSB_JSON!
        ) else (
            echo   "os_whitelist": !_OSW_JSON!
        )
        echo }
    ) > "!_CDIR!\manifest.json"
)
set "_WRITE_SCHEMA=0"
if not exist "!_CDIR!\vars.schema.json" set "_WRITE_SCHEMA=1"
if "!SCAF_FORCE!"=="1" set "_WRITE_SCHEMA=1"
if "!_WRITE_SCHEMA!"=="1" (
    (
        echo {
        echo   "$schema": "https://json-schema.org/draft/2020-12/schema",
        echo   "$id": "/_lib/!SCAF_CATEGORY!/!SCAF_NAME!/vars.schema.json",
        echo   "title": "!SCAF_NAME! variables",
        echo   "description": "Configuration variables for !SCAF_NAME!",
        echo   "type": "object",
        echo   "properties": {
        echo     "!COMP_PREFIX!_INSTALL_METHOD": {
        echo       "description": "How to install !SCAF_NAME!. 'libscript_native' uses isolated version dirs, 'system' uses OS package manager, and 'from-source' compiles from source.",
        echo       "type": "string",
        echo       "enum": ["libscript_native", "system", "from-source"],
        echo       "default": "!SCAF_INSTALL_METHOD!"
        echo     },
        echo     "!COMP_PREFIX!_VERSION": {
        echo       "description": "Specific version of !SCAF_NAME! to install.",
        echo       "type": "string",
        echo       "default": "!SCAF_DEFAULT_VERSION!",
        echo       "version_aliases": !_ALIASES_JSON!
        echo     },
        echo     "!COMP_PREFIX!_DOWNLOAD_URL": {
        echo       "description": "Override URL for downloading !SCAF_NAME! binary or archive artifacts.",
        echo       "type": "string"
        echo     },
        echo     "!COMP_PREFIX!_RELEASES_URL": {
        echo       "description": "Override URL for querying !SCAF_NAME! available remote releases.",
        echo       "type": "string"
        echo     }
        echo   }
        echo }
    ) > "!_CDIR!\vars.schema.json"
)
if "!SCAF_CONFLICTS!!SCAF_ARCHIVE_UNIX!!SCAF_ARCHIVE_WINDOWS!!SCAF_SRC_URL_TPL!!SCAF_ARCH_WHITELIST!!SCAF_ARCH_BLACKLIST!!SCAF_OS_SCRIPTS!!SCAF_PORTS!!SCAF_PKG_RAPPS!"=="" rem exported to emit_templates.awk
call :resolve_scaffold_awk
if not errorlevel 1 (
    "!_SCAF_AWK!" -f "!SCRIPT_DIR!\emit_templates.awk" "!SCRIPT_DIR!\scaffold.sh"
    exit /b !errorlevel!
)
where powershell >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Neither gawk/awk nor PowerShell is available to emit component templates. 1>&2
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$shFile = '!SCRIPT_DIR!\scaffold.sh'; $cdir = '!_CDIR!'; " ^
    "$content = Get-Content -LiteralPath $shFile -Raw; " ^
    "$map = @{ " ^
    "  '__SCAF_NAME__' = '!SCAF_NAME!'; " ^
    "  '__SCAF_TITLE__' = '!SCAF_TITLE!'; " ^
    "  '__SCAF_CATEGORY__' = '!SCAF_CATEGORY!'; " ^
    "  '__SCAF_DESCRIPTION__' = '!SCAF_DESCRIPTION!'; " ^
    "  '__SCAF_BINARY_NAME__' = '!SCAF_BINARY_NAME!'; " ^
    "  '__SCAF_INSTALL_METHOD__' = '!SCAF_INSTALL_METHOD!'; " ^
    "  '__SCAF_DEFAULT_VERSION__' = if ('!SCAF_DEFAULT_VERSION!') { '!SCAF_DEFAULT_VERSION!' } else { 'latest' }; " ^
    "  '__SCAF_VERSION_ALIASES__' = if ('!SCAF_VERSION_ALIASES!') { '!SCAF_VERSION_ALIASES!' } else { 'latest,lts' }; " ^
    "  '__SCAF_VERSION_SCHEME__' = '!SCAF_VERSION_SCHEME!'; " ^
    "  '__SCAF_GITHUB_REPO__' = '!SCAF_GITHUB_REPO!'; " ^
    "  '__SCAF_TAG_PREFIX__' = '!SCAF_TAG_PREFIX!'; " ^
    "  '__SCAF_URL_UNIX__' = '!SCAF_URL_UNIX!'; " ^
    "  '__SCAF_URL_WINDOWS__' = '!SCAF_URL_WINDOWS!'; " ^
    "  '__SCAF_RELEASES_URL__' = '!SCAF_RELEASES_URL!'; " ^
    "  '__SCAF_STRIP_COMPONENTS__' = '!SCAF_STRIP_COMPONENTS!'; " ^
    "  '__SCAF_SRC_URL__' = '!SCAF_URL_UNIX!'; " ^
    "  '__SCAF_SRC_LANG__' = '!SCAF_SRC_LANG!'; " ^
    "  '__SCAF_SRC_BUILD_SYS__' = '!SCAF_SRC_BUILD_SYS!'; " ^
    "  '__SCAF_SRC_FALLBACK_VER__' = '!SCAF_SRC_FALLBACK_VER!'; " ^
    "  '__SCAF_SMOKE_CMD__' = '!SCAF_TEST_CMD!'; " ^
    "  '__SCAF_TEST_CMD__' = '!SCAF_TEST_CMD!'; " ^
    "  '__COMP_PREFIX__' = '!COMP_PREFIX!' " ^
    "}; " ^
    "$matches = [regex]::Matches($content, 'write_component_file\s+\x22\$\{_comp_dir\}/([^\x22]+)\x22\s+(\d+)\s+(\d+)\s+<<\s+''EOF''\r?\n([\s\S]*?)\r?\nEOF'); " ^
    "foreach ($m in $matches) { " ^
    "  $fname = $m.Groups[1].Value; $isCrlf = ($m.Groups[3].Value -eq '1'); $body = $m.Groups[4].Value; " ^
    "  if (($fname -eq 'service.sh' -or $fname -eq 'service.cmd') -and '!SCAF_IS_SERVICE!' -ne 'true') { continue }; " ^
    "  foreach ($k in $map.Keys) { $body = $body.Replace($k, $map[$k]) }; " ^
    "  $outPath = Join-Path $cdir $fname; " ^
    "  if (-not (Test-Path $outPath) -or '!SCAF_FORCE!' -eq '1') { " ^
    "    $lines = $body -split '\r?\n'; " ^
    "    $sep = if ($isCrlf) { [string][char]13 + [char]10 } else { [string][char]10 }; " ^
    "    [System.IO.File]::WriteAllText($outPath, ($lines -join $sep) + $sep, (New-Object System.Text.UTF8Encoding $false)) " ^
    "  } " ^
    "}"
exit /b 0

REM ## show_scaffold_help
REM Displays usage instructions and CLI options for the Windows component scaffolder.
:show_scaffold_help
echo LibScript Component-Package-Manager Scaffolder
echo ==============================================
echo.
echo Usage:
echo   .\libscript.cmd scaffold [OPTIONS]
echo   .\libscript.cmd new-component [OPTIONS]
echo.
echo Modes:
echo   --interactive, -i          Run interactive prompter to configure component (default)
echo   --from-json=^<file^>         Non-interactively generate component from JSON spec file
echo   --non-interactive          Run non-interactively using CLI flags
echo.
echo Options:
echo   --export-json=^<file^>       Export normalized component specification to a JSON file
echo   --force, -f                Overwrite existing component files (default: idempotent skip)
echo   --dry-run, -n              Print planned files without writing to disk
echo   --name=^<name^>              Component identifier (e.g., ripgrep, fd)
echo   --category=^<category^>      Target category under _lib/ (e.g., utilities, databases)
echo   --description=^<text^>       Concise component description
echo   --help, -h, /?, -?         Show this help message
exit /b 0

REM ## scaf_prepend_path
REM Prepends %~1 to PATH if not already present without delayed expansion in a pipe.
:scaf_prepend_path
if "%~1"=="" exit /b 0
echo ";%PATH%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 set "PATH=%~1;%PATH%"
exit /b 0

REM ## _scaf_exit_ok
REM Closes local environment scope and exits with status 0.
:_scaf_exit_ok
endlocal
exit /b 0
