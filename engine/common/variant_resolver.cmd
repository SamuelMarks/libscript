@echo off
:: # variant_resolver.cmd
::
:: ## Overview
:: Tier 0 (T0) unified variant resolver engine on Windows evaluating the 8-level deterministic
:: precedence chain, resolving OS-specific official distro package specs, probing candidate versions,
:: enforcing exact/major/distro-default version policies (exit 65 on strict mismatch), and returning FHS paths.
::
:: ## Usage
:: call "%LIBSCRIPT_ROOT_DIR%\engine\common\variant_resolver.cmd" :libscript_resolve_variant <component> [version] [context]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
set "LIBSCRIPT_VARIANT_CATALOG=!LIBSCRIPT_ROOT_DIR!\engine\catalog\official_variants.json"

if "%~1"=="" (
    echo Usage: variant_resolver.cmd ^<:libscript_resolve_variant^|:libscript_resolve_distro_pkg_spec^|:libscript_probe_distro_candidate_version^|:libscript_check_version_policy^|:libscript_resolve_distro_paths^> [args...] 1>&2
    exit /b 1
)
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help

call %1 "%~2" "%~3" "%~4" "%~5" "%~6" "%~7" "%~8"
set "_VR_RC=!ERRORLEVEL!"
endlocal & (
    set "LIBSCRIPT_WINNING_POLICY=%LIBSCRIPT_WINNING_POLICY%"
    set "LIBSCRIPT_WINNING_VARIANT=%LIBSCRIPT_WINNING_VARIANT%"
    set "LIBSCRIPT_WINNING_PROVENANCE=%LIBSCRIPT_WINNING_PROVENANCE%"
    set "RESOLVED_DISTRO_PKGS=%RESOLVED_DISTRO_PKGS%"
    set "RESOLVED_DNF_MODULE_STREAM=%RESOLVED_DNF_MODULE_STREAM%"
    set "RESOLVED_IPS_MEDIATOR=%RESOLVED_IPS_MEDIATOR%"
    set "RESOLVED_REQUIRES_EPEL=%RESOLVED_REQUIRES_EPEL%"
    set "RESOLVED_REQUIRES_EXTRA_PUB=%RESOLVED_REQUIRES_EXTRA_PUB%"
    set "RESOLVED_CHANNEL=%RESOLVED_CHANNEL%"
    set "PROBED_CANDIDATE_VERSION=%PROBED_CANDIDATE_VERSION%"
    set "DISTRO_BIN_DIR=%DISTRO_BIN_DIR%"
    set "DISTRO_CONF_DIR=%DISTRO_CONF_DIR%"
    set "DISTRO_DATA_DIR=%DISTRO_DATA_DIR%"
    set "DISTRO_LOG_DIR=%DISTRO_LOG_DIR%"
    set "DISTRO_SERVICE_UNIT=%DISTRO_SERVICE_UNIT%"
    set "DISTRO_SERVICE_RCVAR=%DISTRO_SERVICE_RCVAR%"
    set "DISTRO_INITDB_CMD=%DISTRO_INITDB_CMD%"
    set "FHS_BIN_DIR=%DISTRO_BIN_DIR%"
    set "FHS_CONF_DIR=%DISTRO_CONF_DIR%"
    set "FHS_DATA_DIR=%DISTRO_DATA_DIR%"
    set "FHS_LOG_DIR=%DISTRO_LOG_DIR%"
    set "SERVICE_UNIT=%DISTRO_SERVICE_UNIT%"
    set "RECEIPT_PATH=%RECEIPT_PATH%"
    set "RECEIPT_FIELD_VALUE=%RECEIPT_FIELD_VALUE%"
    exit /b %_VR_RC%
)
:: wincheck disable=CMD3005

:: ## show_help
:: Displays CLI usage help for variant_resolver.cmd.
:show_help
echo Usage: variant_resolver.cmd ^<:subroutine^> [args...]
exit /b 0

:: ## ensure_jq
:: Ensures jq.exe is available on PATH, loading _lib\utilities\jq\env.cmd if needed.
:ensure_jq
where jq >nul 2>&1
if not errorlevel 1 exit /b 0
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
)
where jq >nul 2>&1
exit /b !ERRORLEVEL!

:: ## canonical_comp
:: Maps component aliases into canonical catalog identifiers.
:canonical_comp
set "_CC_OUT=%~1"
if /i "!_CC_OUT!"=="postgresql" set "_CC_OUT=postgres"
if /i "!_CC_OUT!"=="node" set "_CC_OUT=nodejs"
if /i "!_CC_OUT!"=="python3" set "_CC_OUT=python"
if /i "!_CC_OUT!"=="golang" set "_CC_OUT=go"
if /i "!_CC_OUT!"=="rustc" set "_CC_OUT=rust"
if /i "!_CC_OUT!"=="cargo" set "_CC_OUT=rust"
if /i "!_CC_OUT!"=="openjdk" set "_CC_OUT=java"
if /i "!_CC_OUT!"=="jdk" set "_CC_OUT=java"
if /i "!_CC_OUT!"=="csharp" set "_CC_OUT=dotnet"
if /i "!_CC_OUT!"=="sqlite3" set "_CC_OUT=sqlite"
if /i "!_CC_OUT!"=="bao" set "_CC_OUT=openbao"
if /i "!_CC_OUT!"=="apache" set "_CC_OUT=httpd"
if /i "!_CC_OUT!"=="apache2" set "_CC_OUT=httpd"
exit /b 0

:: ## comp_to_upper
:: Converts component name into uppercase variable prefix.
:comp_to_upper
set "_CU_TMP=%~1"
set "_CU_TMP=!_CU_TMP:-=_!"
set "_CU_TMP=!_CU_TMP:.=_!"
for %%L in (A B C D E F G H I J K L M N O P Q R S T U V W X Y Z) do set "_CU_TMP=!_CU_TMP:%%L=%%L!"
if /i "!_CU_TMP!"=="7ZIP" set "_CU_TMP=SEVENZIP"
set "_CU_OUT=!_CU_TMP!"
exit /b 0

:: ## normalize_variant
:: Normalizes variant aliases into canonical taxonomy identifiers.
:normalize_variant
set "_NV_IN=%~1"
set "_NV_OUT="
if /i "!_NV_IN!"=="libscript" set "_NV_OUT=libscript"
if /i "!_NV_IN!"=="libscript-variant" set "_NV_OUT=libscript"
if /i "!_NV_IN!"=="libscript_native" set "_NV_OUT=libscript"
if /i "!_NV_IN!"=="custom" set "_NV_OUT=libscript"
if /i "!_NV_IN!"=="all-custom" set "_NV_OUT=libscript"
if /i "!_NV_IN!"=="none" set "_NV_OUT=libscript"
if /i "!_NV_IN!"=="distro" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="distro-variant" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="distro-pkg" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="official" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="official-all" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="system" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="os-native" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="winget" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="choco" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="scoop" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="brew" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="port" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="apk" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="apt-get" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="dnf" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="yum" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="apt" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="pkg" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="pkgin" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="pkg-ips" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="pkg-freebsd" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="nix" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="guix" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="spack" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="vcpkg" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="conan" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="zypper" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="pacman" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="xbps" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="xbps-install" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="emerge" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="rapps" set "_NV_OUT=distro"
if /i "!_NV_IN!"=="distro-backing" set "_NV_OUT=distro-backing"
if /i "!_NV_IN!"=="official-backing" set "_NV_OUT=distro-backing"
if /i "!_NV_IN!"=="distro-runtimes" set "_NV_OUT=distro-runtimes"
if /i "!_NV_IN!"=="official-runtimes" set "_NV_OUT=distro-runtimes"
if /i "!_NV_IN!"=="vendor-repo" set "_NV_OUT=vendor-repo"
if /i "!_NV_IN!"=="upstream-repo" set "_NV_OUT=vendor-repo"
if /i "!_NV_IN!"=="from-source" set "_NV_OUT=from-source"
if /i "!_NV_IN!"=="source" set "_NV_OUT=from-source"
if /i "!_NV_IN:~0,8!"=="pkg_mgr:" set "_NV_OUT=distro"
exit /b 0

:: ## resolve_target_platform
:: Maps target OS identifier to canonical catalog platform key.
:resolve_target_platform
set "_RTP_IN=%~1"
if "!_RTP_IN!"=="" set "_RTP_IN=!LIBSCRIPT_TARGET_DISTRO!"
if "!_RTP_IN!"=="" set "_RTP_IN=!LIBSCRIPT_TARGET_OS!"
if "!_RTP_IN!"=="" set "_RTP_IN=!TARGET_OS!"
if "!_RTP_IN!"=="" set "_RTP_IN=windows"
set "_RTP_OUT=windows"
if /i "!_RTP_IN!"=="macos" set "_RTP_OUT=macos"
if /i "!_RTP_IN!"=="darwin" set "_RTP_OUT=macos"
if /i "!_RTP_IN!"=="windows" set "_RTP_OUT=windows"
if /i "!_RTP_IN!"=="alpine" set "_RTP_OUT=alpine"
if /i "!_RTP_IN!"=="debian" set "_RTP_OUT=debian"
if /i "!_RTP_IN!"=="bookworm" set "_RTP_OUT=debian"
if /i "!_RTP_IN!"=="trixie" set "_RTP_OUT=debian"
if /i "!_RTP_IN!"=="ubuntu" set "_RTP_OUT=ubuntu"
if /i "!_RTP_IN!"=="noble" set "_RTP_OUT=ubuntu"
if /i "!_RTP_IN!"=="jammy" set "_RTP_OUT=ubuntu"
if /i "!_RTP_IN!"=="rocky" set "_RTP_OUT=rocky"
if /i "!_RTP_IN!"=="rockylinux" set "_RTP_OUT=rocky"
if /i "!_RTP_IN!"=="rhel" set "_RTP_OUT=rocky"
if /i "!_RTP_IN!"=="omnios" set "_RTP_OUT=omnios"
if /i "!_RTP_IN!"=="sunos" set "_RTP_OUT=omnios"
if /i "!_RTP_IN!"=="illumos" set "_RTP_OUT=omnios"
if /i "!_RTP_IN!"=="freebsd" set "_RTP_OUT=freebsd"
exit /b 0

:: ## default_pkg_mgr
:: Resolves default package manager key for platform (%1) and optional override (%2).
:default_pkg_mgr
set "_DPM_PLAT=%~1"
set "_DPM_OVR=%~2"
if "!_DPM_OVR!"=="" set "_DPM_OVR=!LIBSCRIPT_PKG_MGR!"
if "!_DPM_OVR!"=="" if "!_DPM_PLAT!"=="windows" if defined LIBSCRIPT_WINDOWS_PKG_MGR (
    if /i not "!LIBSCRIPT_WINDOWS_PKG_MGR!"=="libscript" set "_DPM_OVR=!LIBSCRIPT_WINDOWS_PKG_MGR!"
)
set "_DPM_OUT=winget"
if "!_DPM_PLAT!"=="macos" set "_DPM_OUT=brew"
if "!_DPM_PLAT!"=="windows" set "_DPM_OUT=winget"
if "!_DPM_PLAT!"=="alpine" set "_DPM_OUT=apk"
if "!_DPM_PLAT!"=="debian" set "_DPM_OUT=apt-get"
if "!_DPM_PLAT!"=="ubuntu" set "_DPM_OUT=apt-get"
if "!_DPM_PLAT!"=="rocky" set "_DPM_OUT=dnf"
if "!_DPM_PLAT!"=="omnios" set "_DPM_OUT=pkg-ips"
if "!_DPM_PLAT!"=="freebsd" set "_DPM_OUT=pkg-freebsd"
if not "!_DPM_OVR!"=="" (
    if /i "!_DPM_OVR!"=="apt" set "_DPM_OUT=apt-get"
    if /i "!_DPM_OVR!"=="apt-get" set "_DPM_OUT=apt-get"
    if /i "!_DPM_OVR!"=="brew" set "_DPM_OUT=brew"
    if /i "!_DPM_OVR!"=="port" set "_DPM_OUT=port"
    if /i "!_DPM_OVR!"=="winget" set "_DPM_OUT=winget"
    if /i "!_DPM_OVR!"=="choco" set "_DPM_OUT=choco"
    if /i "!_DPM_OVR!"=="scoop" set "_DPM_OUT=scoop"
    if /i "!_DPM_OVR!"=="apk" set "_DPM_OUT=apk"
    if /i "!_DPM_OVR!"=="dnf" set "_DPM_OUT=dnf"
    if /i "!_DPM_OVR!"=="pkgin" set "_DPM_OUT=pkgin"
    if /i "!_DPM_OVR!"=="pkg-ips" set "_DPM_OUT=pkg-ips"
    if /i "!_DPM_OVR!"=="pkg-freebsd" set "_DPM_OUT=pkg-freebsd"
    if /i "!_DPM_OVR!"=="yum" set "_DPM_OUT=dnf"
    if /i "!_DPM_OVR!"=="nix" set "_DPM_OUT=nix"
    if /i "!_DPM_OVR!"=="guix" set "_DPM_OUT=guix"
    if /i "!_DPM_OVR!"=="spack" set "_DPM_OUT=spack"
    if /i "!_DPM_OVR!"=="vcpkg" set "_DPM_OUT=vcpkg"
    if /i "!_DPM_OVR!"=="conan" set "_DPM_OUT=conan"
    if /i "!_DPM_OVR!"=="zypper" set "_DPM_OUT=zypper"
    if /i "!_DPM_OVR!"=="pacman" set "_DPM_OUT=pacman"
    if /i "!_DPM_OVR!"=="xbps" set "_DPM_OUT=xbps"
    if /i "!_DPM_OVR!"=="xbps-install" set "_DPM_OUT=xbps-install"
    if /i "!_DPM_OVR!"=="emerge" set "_DPM_OUT=emerge"
    if /i "!_DPM_OVR!"=="rapps" set "_DPM_OUT=rapps"
    if /i "!_DPM_OVR!"=="pkg" (
        if "!_DPM_PLAT!"=="omnios" ( set "_DPM_OUT=pkg-ips" ) else ( set "_DPM_OUT=pkg-freebsd" )
    )
)
exit /b 0

:: ## expand_hybrid
:: Expands distro-backing and distro-runtimes into concrete distro or libscript for component (%2).
:expand_hybrid
set "_EH_POL=%~1"
set "_EH_CMP=%~2"
set "_EH_OUT=!_EH_POL!"
if /i "!_EH_POL!"=="distro-backing" (
    set "_EH_OUT=libscript"
    for %%B in (postgres mysql mariadb sqlite redis valkey mongodb meilisearch rabbitmq memcached etcd minio openbao clickhouse opensearch cassandra cockroachdb influxdb couchdb nats) do (
        if /i "!_EH_CMP!"=="%%B" set "_EH_OUT=distro"
    )
)
if /i "!_EH_POL!"=="distro-runtimes" (
    set "_EH_OUT=libscript"
    for %%R in (nodejs python go rust ruby java php dotnet bun deno cmake ninja git jq curl) do (
        if /i "!_EH_CMP!"=="%%R" set "_EH_OUT=distro"
    )
)
exit /b 0

:: ## libscript_resolve_variant
:: Evaluates the 8-level deterministic variant precedence chain on Windows.
:libscript_resolve_variant
set "_VRV_RAW=%~1"
set "_VRV_VER=%~2"
set "_VRV_CTX=%~3"
if "!_VRV_VER!"=="" set "_VRV_VER=latest"
if "!_VRV_CTX!"=="" set "_VRV_CTX=cli"
call :canonical_comp "!_VRV_RAW!"
set "_VRV_CMP=!_CC_OUT!"
call :comp_to_upper "!_VRV_CMP!"
set "_VRV_UP=!_CU_OUT!"
call :resolve_target_platform ""
set "_VRV_PLAT=!_RTP_OUT!"
set "_VRV_PLAT_LOOK=!_VRV_PLAT!"
if /i "!_VRV_CTX!"=="docker" set "_VRV_PLAT_LOOK=docker"
if /i "!_VRV_CTX!"=="docker-compose" set "_VRV_PLAT_LOOK=docker"
if /i "!_VRV_CTX!"=="compose" set "_VRV_PLAT_LOOK=docker"

set "_WIN_RAW="
set "_PROV="

:: Level 1: Per-component CLI override
if defined LIBSCRIPT_CLI_COMPONENT_VARIANT_!_VRV_UP! (
    call :normalize_variant "!LIBSCRIPT_CLI_COMPONENT_VARIANT_%_VRV_UP%!"
    set "_WIN_RAW=!_NV_OUT!"
    set "_PROV=1:cli-component-flag"
)
if "!_WIN_RAW!"=="" if defined LIBSCRIPT_DISTRO_COMPONENTS (
    echo ,!LIBSCRIPT_DISTRO_COMPONENTS!, | findstr /I /C:",!_VRV_RAW!," /C:",!_VRV_CMP!," >nul 2>&1
    if not errorlevel 1 (
        set "_WIN_RAW=distro"
        set "_PROV=1:cli-distro-components"
    )
)
if "!_WIN_RAW!"=="" if defined LIBSCRIPT_LIBSCRIPT_COMPONENTS (
    echo ,!LIBSCRIPT_LIBSCRIPT_COMPONENTS!, | findstr /I /C:",!_VRV_RAW!," /C:",!_VRV_CMP!," >nul 2>&1
    if not errorlevel 1 (
        set "_WIN_RAW=libscript"
        set "_PROV=1:cli-libscript-components"
    )
)

:: Level 2: Per-component environment variable
if "!_WIN_RAW!"=="" if defined !_VRV_UP!_VARIANT (
    for %%V in ("!%_VRV_UP%_VARIANT!") do call :normalize_variant "%%~V"
    set "_WIN_RAW=!_NV_OUT!"
    set "_PROV=2:env:!_VRV_UP!_VARIANT"
)
if "!_WIN_RAW!"=="" if defined !_VRV_UP!_INSTALL_METHOD (
    for %%V in ("!%_VRV_UP%_INSTALL_METHOD!") do call :normalize_variant "%%~V"
    set "_WIN_RAW=!_NV_OUT!"
    set "_PROV=2:env:!_VRV_UP!_INSTALL_METHOD"
)
if "!_WIN_RAW!"=="" if defined !_VRV_UP!_PKG_MGR (
    for %%V in ("!%_VRV_UP%_PKG_MGR!") do call :normalize_variant "%%~V"
    set "_WIN_RAW=!_NV_OUT!"
    set "_PROV=2:env:!_VRV_UP!_PKG_MGR"
)

set "_MF=!LIBSCRIPT_MANIFEST_FILE!"
if "!_MF!"=="" if exist "libscript.json" (
    for %%X in (manifest install-deps package docker docker-compose compose deploy explain) do (
        if /i "!_VRV_CTX!"=="%%X" set "_MF=libscript.json"
    )
)

:: Level 3: Per-dependency manifest field
if "!_WIN_RAW!"=="" if not "!_MF!"=="" if exist "!_MF!" (
    call :ensure_jq
    if not errorlevel 1 (
        for /f "usebackq delims=" %%M in (`jq -r --arg r "!_VRV_RAW!" --arg c "!_VRV_CMP!" "if ((.deps[$r] | type) == \"object\" and (.deps[$r].variant // \"\") != \"\") then .deps[$r].variant elif ((.deps[$c] | type) == \"object\" and (.deps[$c].variant // \"\") != \"\") then .deps[$c].variant elif ((.deps[$r] | type) == \"object\" and .deps[$r].build_custom == true) then \"libscript\" elif ((.deps[$c] | type) == \"object\" and .deps[$c].build_custom == true) then \"libscript\" else \"\" end" "!_MF!" 2^>nul`) do (
            if not "%%M"=="" (
                call :normalize_variant "%%M"
                set "_WIN_RAW=!_NV_OUT!"
                set "_PROV=3:manifest-dep:!_MF!"
            )
        )
    )
)

:: Level 4: Global CLI flag
if "!_WIN_RAW!"=="" if defined LIBSCRIPT_CLI_VARIANT (
    call :normalize_variant "!LIBSCRIPT_CLI_VARIANT!"
    set "_WIN_RAW=!_NV_OUT!"
    set "_PROV=4:cli-global-flag"
)

:: Level 5: Stack/profile manifest default
if "!_WIN_RAW!"=="" if not "!_MF!"=="" if exist "!_MF!" (
    call :ensure_jq
    if not errorlevel 1 (
        for /f "usebackq delims=" %%P in (`jq -r --arg p "!_VRV_PLAT_LOOK!" --arg p2 "!_VRV_PLAT!" "if (.variant_policy.per_platform[$p] // \"\") != \"\" then .variant_policy.per_platform[$p] elif (.variant_policy.per_platform[$p2] // \"\") != \"\" then .variant_policy.per_platform[$p2] elif (.variant_policy.default_variant // \"\") != \"\" then .variant_policy.default_variant else \"\" end" "!_MF!" 2^>nul`) do (
            if not "%%P"=="" (
                call :normalize_variant "%%P"
                set "_WIN_RAW=!_NV_OUT!"
                set "_PROV=5:manifest-policy:!_MF!"
            )
        )
    )
)

:: Level 6: Global environment variable
if "!_WIN_RAW!"=="" if defined LIBSCRIPT_VARIANT (
    call :normalize_variant "!LIBSCRIPT_VARIANT!"
    set "_WIN_RAW=!_NV_OUT!"
    set "_PROV=6:env:LIBSCRIPT_VARIANT"
)
if "!_WIN_RAW!"=="" if defined LIBSCRIPT_DEFAULT_INSTALL_METHOD (
    call :normalize_variant "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"
    set "_WIN_RAW=!_NV_OUT!"
    set "_PROV=6:env:LIBSCRIPT_DEFAULT_INSTALL_METHOD"
)

:: Level 7: Host/user persistent preferences.json
if "!_WIN_RAW!"=="" (
    set "_PREF=!LIBSCRIPT_PREFERENCES_FILE!"
    if "!_PREF!"=="" if defined LIBSCRIPT_CONFIG_DIR set "_PREF=!LIBSCRIPT_CONFIG_DIR!\preferences.json"
    if "!_PREF!"=="" if defined APPDATA set "_PREF=!APPDATA!\libscript\preferences.json"
    if not "!_PREF!"=="" if exist "!_PREF!" (
        call :ensure_jq
        if not errorlevel 1 (
            for /f "usebackq delims=" %%U in (`jq -r --arg r "!_VRV_RAW!" --arg c "!_VRV_CMP!" --arg p "!_VRV_PLAT!" "if (.pins[$r] // \"\") != \"\" then .pins[$r] elif (.pins[$c] // \"\") != \"\" then .pins[$c] elif (.per_platform[$p] // \"\") != \"\" then .per_platform[$p] elif (.default_variant // \"\") != \"\" then .default_variant else \"\" end" "!_PREF!" 2^>nul`) do (
                if not "%%U"=="" (
                    call :normalize_variant "%%U"
                    set "_WIN_RAW=!_NV_OUT!"
                    set "_PROV=7:preferences:!_PREF!"
                )
            )
        )
    )
)

:: Level 8: Built-in default
if "!_WIN_RAW!"=="" (
    if /i "!_VRV_CTX!"=="docker-compose" (
        set "_WIN_RAW=distro-backing"
        set "_PROV=8:default:compose-official-backing"
    ) else if /i "!_VRV_CTX!"=="compose" (
        set "_WIN_RAW=distro-backing"
        set "_PROV=8:default:compose-official-backing"
    ) else (
        set "_WIN_RAW=libscript"
        set "_PROV=8:default:libscript"
    )
)

set "LIBSCRIPT_WINNING_POLICY=!_WIN_RAW!"
call :expand_hybrid "!_WIN_RAW!" "!_VRV_CMP!"
set "LIBSCRIPT_WINNING_VARIANT=!_EH_OUT!"
set "LIBSCRIPT_WINNING_PROVENANCE=!_PROV!"
echo(!LIBSCRIPT_WINNING_VARIANT!
exit /b 0

:: ## libscript_resolve_distro_pkg_spec
:: Resolves native package names for <component> <version> <target_os> <pkg_mgr>.
:libscript_resolve_distro_pkg_spec
set "_RDS_RAW=%~1"
set "_RDS_VER=%~2"
if "!_RDS_VER!"=="" set "_RDS_VER=latest"
call :canonical_comp "!_RDS_RAW!"
set "_RDS_CMP=!_CC_OUT!"
call :resolve_target_platform "%~3"
set "_RDS_PLAT=!_RTP_OUT!"
call :default_pkg_mgr "!_RDS_PLAT!" "%~4"
set "_RDS_PM=!_DPM_OUT!"

set "RESOLVED_DISTRO_PKGS="
set "RESOLVED_DNF_MODULE_STREAM="
set "RESOLVED_IPS_MEDIATOR="
set "RESOLVED_REQUIRES_EPEL=0"
set "RESOLVED_REQUIRES_EXTRA_PUB=0"
set "RESOLVED_CHANNEL="

call :ensure_jq
if errorlevel 1 (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mapper.cmd" :map_package "!_RDS_CMP!"
    if errorlevel 1 exit /b 1
    set "RESOLVED_DISTRO_PKGS=!MAPPED_PKG!"
    echo.!RESOLVED_DISTRO_PKGS!
    exit /b 0
)

for /f "usebackq tokens=1,2,3,4,5* delims=	" %%A in (`jq -r --arg c "!_RDS_CMP!" --arg v "!_RDS_VER!" --arg p "!_RDS_PLAT!" --arg pm "!_RDS_PM!" "(.components[$c].platforms[$p]) as $pd | if $pd == null then \"__UNSUPPORTED__\" elif ($pd.pkg_mgr != $pm and $pd.alt_pkg_mgrs[$pm] != null) then ($pd + $pd.alt_pkg_mgrs[$pm]) else $pd end | if type == \"string\" then . elif .supported == false then \"__UNSUPPORTED__\" else (($v | sub(\"^v\"; \"\")) as $cv | ($cv | split(\".\")[0]) as $mj | (if ($cv | contains(\".\")) then (($cv | split(\".\")[0]) + \".\" + (($cv | split(\".\")[1]) | split(\"-\")[0])) else $mj end) as $mm | ($mm | gsub(\"\\.\"; \"\")) as $mnd | (if ($cv == \"\" or $cv == \"latest\" or $cv == \"lts\" or $cv == \"stable\" or $cv == \"default\") then (.default_packages | join(\" \")) else ((.versioned_packages[$cv] // .versioned_packages[$mm] // .versioned_packages[$mj] // .versioned_packages.template // (.default_packages | join(\" \"))) | gsub(\"\\{VERSION\\}\"; $cv) | gsub(\"\\{MAJOR\\}\"; $mj) | gsub(\"\\{MAJOR_MINOR\\}\"; $mm) | gsub(\"\\{MAJOR_NODOT\\}\"; $mnd)) end) as $pkgs | [(.channel // \"-\"), (if .requires_epel == true then \"1\" else \"0\" end), (if .requires_extra_publisher == true then \"1\" else \"0\" end), ((.dnf_module_stream // \"-\") | gsub(\"\\{MAJOR\\}\"; $mj)), (.ips_mediator // \"-\"), $pkgs] | join(\"\t\")) end" "!LIBSCRIPT_VARIANT_CATALOG!" 2^>nul`) do (
    if "%%A"=="__UNSUPPORTED__" exit /b 1
    set "RESOLVED_CHANNEL=%%A"
    if "!RESOLVED_CHANNEL!"=="-" set "RESOLVED_CHANNEL="
    set "RESOLVED_REQUIRES_EPEL=%%B"
    set "RESOLVED_REQUIRES_EXTRA_PUB=%%C"
    set "RESOLVED_DNF_MODULE_STREAM=%%D"
    if "!RESOLVED_DNF_MODULE_STREAM!"=="-" set "RESOLVED_DNF_MODULE_STREAM="
    set "RESOLVED_IPS_MEDIATOR=%%E"
    if "!RESOLVED_IPS_MEDIATOR!"=="-" set "RESOLVED_IPS_MEDIATOR="
    set "RESOLVED_DISTRO_PKGS=%%F"
)

if "!RESOLVED_DISTRO_PKGS!"=="" exit /b 1
if "!RESOLVED_DISTRO_PKGS!"=="__UNSUPPORTED__" exit /b 1
echo(!RESOLVED_DISTRO_PKGS!
exit /b 0

:: ## libscript_probe_distro_candidate_version
:: Queries live or mocked Windows/OS package manager metadata for candidate version.
:libscript_probe_distro_candidate_version
call :canonical_comp "%~1"
set "_PDC_CMP=!_CC_OUT!"
call :comp_to_upper "!_PDC_CMP!"
set "_PDC_UP=!_CU_OUT!"
set "_PDC_PM=%~2"
set "_PDC_SPEC=%~3"
set "PROBED_CANDIDATE_VERSION="

if defined LIBSCRIPT_MOCK_CANDIDATE_VERSION_!_PDC_UP! (
    for %%V in ("!LIBSCRIPT_MOCK_CANDIDATE_VERSION_%_PDC_UP%!") do set "PROBED_CANDIDATE_VERSION=%%~V"
    echo.!PROBED_CANDIDATE_VERSION!
    exit /b 0
)
if defined LIBSCRIPT_MOCK_CANDIDATE_VERSION (
    set "PROBED_CANDIDATE_VERSION=!LIBSCRIPT_MOCK_CANDIDATE_VERSION!"
    echo.!PROBED_CANDIDATE_VERSION!
    exit /b 0
)
if "!LIBSCRIPT_FORCE_OFFLINE!"=="1" exit /b 1
if "!LIBSCRIPT_DRY_RUN_PKG_MGR!"=="1" exit /b 1

if "!_PDC_SPEC!"=="" (
    call :libscript_resolve_distro_pkg_spec "!_PDC_CMP!" "latest" "" "!_PDC_PM!" >nul 2>&1
    set "_PDC_SPEC=!RESOLVED_DISTRO_PKGS!"
)
for /f "tokens=1" %%F in ("!_PDC_SPEC!") do set "_PDC_FIRST=%%F"
if "!_PDC_FIRST!"=="" exit /b 1

if /i "!_PDC_PM!"=="winget" (
    where winget >nul 2>&1
    if not errorlevel 1 (
        for /f "tokens=2 delims=:" %%W in ('winget show --exact --id "!_PDC_FIRST!" --accept-source-agreements 2^>nul ^| findstr /B /C:"Version:"') do (
            set "_TMP_W=%%W"
            for /f "tokens=*" %%T in ("!_TMP_W!") do set "PROBED_CANDIDATE_VERSION=%%T"
        )
    )
)
if "!PROBED_CANDIDATE_VERSION!"=="" exit /b 1
echo(!PROBED_CANDIDATE_VERSION!
exit /b 0

:: ## libscript_check_version_policy
:: Verifies requested (%2) vs candidate (%3) version under policy (%4) and fallback (%5).
:libscript_check_version_policy
call :canonical_comp "%~1"
set "_CVP_CMP=!_CC_OUT!"
set "_CVP_REQ=%~2"
set "_CVP_CAND=%~3"
set "_CVP_POL=%~4"
set "_CVP_FB=%~5"
if "!_CVP_FB!"=="" (
    if "!LIBSCRIPT_STRICT_VARIANT!"=="1" ( set "_CVP_FB=error" ) else if defined LIBSCRIPT_CLI_VARIANT_FALLBACK ( set "_CVP_FB=!LIBSCRIPT_CLI_VARIANT_FALLBACK!" ) else if defined LIBSCRIPT_VARIANT_FALLBACK ( set "_CVP_FB=!LIBSCRIPT_VARIANT_FALLBACK!" ) else ( set "_CVP_FB=libscript" )
)
if "!_CVP_CAND!"=="__UNSUPPORTED__" (
    if /i "!_CVP_FB!"=="error" (
        echo [ERROR] Distro variant for '!_CVP_CMP!' is unsupported on this platform ^(exit 65^). 1>&2
        exit /b 65
    )
    echo [WARN] Distro variant for '!_CVP_CMP!' is unsupported; falling back to 'libscript'. 1>&2
    set "LIBSCRIPT_WINNING_VARIANT=libscript"
    exit /b 2
)
for %%L in ("" latest lts stable default system distro) do (
    if /i "!_CVP_REQ!"=="%%~L" exit /b 0
)
if "!_CVP_POL!"=="" (
    if defined LIBSCRIPT_CLI_VERSION_POLICY ( set "_CVP_POL=!LIBSCRIPT_CLI_VERSION_POLICY!" ) else if defined LIBSCRIPT_VERSION_POLICY ( set "_CVP_POL=!LIBSCRIPT_VERSION_POLICY!" ) else ( set "_CVP_POL=major" )
)
if /i "!_CVP_POL!"=="distro-default" exit /b 0
if "!_CVP_CAND!"=="" exit /b 0

set "_NORM_REQ=!_CVP_REQ!"
if /i "!_NORM_REQ:~0,1!"=="v" set "_NORM_REQ=!_NORM_REQ:~1!"
set "_NORM_CAND=!_CVP_CAND!"
if /i "!_NORM_CAND:~0,1!"=="v" set "_NORM_CAND=!_NORM_CAND:~1!"
for /f "tokens=1 delims=-+~" %%C in ("!_NORM_CAND!") do set "_NORM_CAND=%%C"

set "_OK=0"
if /i "!_CVP_POL!"=="exact" (
    if "!_NORM_CAND!"=="!_NORM_REQ!" set "_OK=1"
    for %%R in ("!_NORM_REQ!") do if "!_NORM_CAND:.=!" neq "!_NORM_CAND!" (
        echo.!_NORM_CAND!| findstr /B /C:"%%~R." >nul 2>&1
        if not errorlevel 1 set "_OK=1"
    )
) else (
    for /f "tokens=1,2 delims=." %%M in ("!_NORM_REQ!") do (
        set "_REQ_MAJ=%%M"
        set "_REQ_MIN=%%N"
    )
    for /f "tokens=1,2 delims=." %%M in ("!_NORM_CAND!") do (
        set "_CAND_MAJ=%%M"
        set "_CAND_MIN=%%N"
    )
    if "!_REQ_MAJ!"=="!_CAND_MAJ!" set "_OK=1"
    for %%S in (python ruby php go) do (
        if /i "!_CVP_CMP!"=="%%S" if not "!_REQ_MIN!"=="" (
            if not "!_REQ_MIN!"=="!_CAND_MIN!" set "_OK=0"
        )
    )
)

if "!_OK!"=="1" exit /b 0
if /i "!_CVP_FB!"=="error" (
    echo [ERROR] Version policy '!_CVP_POL!' failed for '!_CVP_CMP!': requested '!_CVP_REQ!', candidate '!_CVP_CAND!' ^(exit 65^). 1>&2
    exit /b 65
)
echo [WARN] Distro candidate '!_CVP_CAND!' for '!_CVP_CMP!' does not satisfy '!_CVP_REQ!'; falling back to 'libscript'. 1>&2
set "LIBSCRIPT_WINNING_VARIANT=libscript"
exit /b 2

:: ## libscript_resolve_distro_paths
:: Resolves FHS BIN_DIR, CONF_DIR, DATA_DIR, LOG_DIR, and SERVICE_UNIT for <component> <target_os> <pkg_mgr> [version].
:libscript_resolve_distro_paths
call :canonical_comp "%~1"
set "_RDP_CMP=!_CC_OUT!"
call :resolve_target_platform "%~2"
set "_RDP_PLAT=!_RTP_OUT!"
call :default_pkg_mgr "!_RDP_PLAT!" "%~3"
set "_RDP_PM=!_DPM_OUT!"
set "_RDP_VER=%~4"
if "!_RDP_VER!"=="" set "_RDP_VER=16"

set "DISTRO_BIN_DIR=C:\Program Files"
set "DISTRO_CONF_DIR=C:\ProgramData"
set "DISTRO_DATA_DIR=C:\ProgramData"
set "DISTRO_LOG_DIR=C:\ProgramData\logs"
set "DISTRO_SERVICE_UNIT="
set "DISTRO_SERVICE_RCVAR="
set "DISTRO_INITDB_CMD="

call :ensure_jq
if errorlevel 1 exit /b 0

for /f "usebackq tokens=1,2,3,4,5,6 delims=	" %%A in (`jq -r --arg c "!_RDP_CMP!" --arg p "!_RDP_PLAT!" --arg pm "!_RDP_PM!" --arg v "!_RDP_VER!" "(.components[$c].platforms[$p]) as $pd | if $pd == null then empty elif ($pd.pkg_mgr != $pm and $pd.alt_pkg_mgrs[$pm] != null) then ($pd + $pd.alt_pkg_mgrs[$pm]) else $pd end | (($v | sub(\"^v\"; \"\") | split(\".\")[0]) as $mj | [(.paths.bin_dir // \"-\"), (.paths.conf_dir // \"-\"), (.paths.data_dir // \"-\"), (.paths.log_dir // \"-\"), (.service.unit // \"-\"), (.service.rcvar // \"-\")] | map(gsub(\"\\{MAJOR\\}\"; $mj) | gsub(\"\\{VERSION\\}\"; $v)) | join(\"\t\"))" "!LIBSCRIPT_VARIANT_CATALOG!" 2^>nul`) do (
    set "DISTRO_BIN_DIR=%%A"
    set "DISTRO_CONF_DIR=%%B"
    set "DISTRO_DATA_DIR=%%C"
    set "DISTRO_LOG_DIR=%%D"
    set "DISTRO_SERVICE_UNIT=%%E"
    set "DISTRO_SERVICE_RCVAR=%%F"
    if "!DISTRO_SERVICE_UNIT!"=="-" set "DISTRO_SERVICE_UNIT="
    if "!DISTRO_SERVICE_RCVAR!"=="-" set "DISTRO_SERVICE_RCVAR="
)
exit /b 0

:: ## libscript_receipt_path
:: Resolves the canonical install_receipt.json path on Windows (or strict FAT16 8.3 DATA\RECEIPTS\<COMP83>\RECEIPT.JSN on MS-DOS) for component (%1).
:libscript_receipt_path
call :canonical_comp "%~1"
set "_LRP_CMP=!_CC_OUT!"
set "_LRP_IS_83=0"
if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" (
    set "_LRP_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" :libscript_dos83_enabled
    if not errorlevel 1 set "_LRP_IS_83=1"
    set "STACK=!_LRP_SAVED_ST!"
)
set "_LRP_DATA=!LIBSCRIPT_DATA_DIR!"
if "!_LRP_IS_83!"=="1" (
    set "DOS83_COMP=!_LRP_CMP!"
    set "_LRP_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" :libscript_dos83_comp "!_LRP_CMP!" >nul 2>&1
    set "STACK=!_LRP_SAVED_ST!"
    if "!_LRP_DATA!"=="" (
        if defined LIBSCRIPT_HOME (
            set "_LRP_DATA=!LIBSCRIPT_HOME!\DATA"
        ) else (
            set "_LRP_DATA=C:\LIBSCRIP\DATA"
        )
    )
    set "RECEIPT_PATH=!_LRP_DATA!\RECEIPTS\!DOS83_COMP!\RECEIPT.JSN"
) else (
    if "!_LRP_DATA!"=="" (
        if defined LIBSCRIPT_HOME (
            set "_LRP_DATA=!LIBSCRIPT_HOME!\data"
        ) else (
            set "_LRP_DATA=%USERPROFILE%\.libscript\data"
        )
    )
    set "RECEIPT_PATH=!_LRP_DATA!\receipts\!_LRP_CMP!\install_receipt.json"
)
echo(!RECEIPT_PATH!
exit /b 0

:: ## libscript_read_receipt_field
:: Reads a top-level field (%2) from install_receipt.json for component (%1) into RECEIPT_FIELD_VALUE.
:libscript_read_receipt_field
call :libscript_receipt_path "%~1" >nul
set "_RRF_KEY=%~2"
set "RECEIPT_FIELD_VALUE="
if not exist "!RECEIPT_PATH!" exit /b 1
call :ensure_jq
if errorlevel 1 exit /b 1
for /f "usebackq delims=" %%R in (`jq -r --arg k "!_RRF_KEY!" "(.[$k]) as $v | if $v == null then \"\" elif ($v | type) == \"array\" then ($v | join(\" \")) else ($v | tostring) end" "!RECEIPT_PATH!" 2^>nul`) do (
    set "RECEIPT_FIELD_VALUE=%%R"
)
if "!RECEIPT_FIELD_VALUE!"=="" exit /b 1
echo(!RECEIPT_FIELD_VALUE!
exit /b 0

:: ## libscript_write_install_receipt
:: Atomically writes install_receipt.json for <comp> <variant> <version> <pkg_mgr> <native_pkgs> <service_unit> <preexisting>.
:libscript_write_install_receipt
call :canonical_comp "%~1"
set "_WIR_CMP=!_CC_OUT!"
if "!_WIR_CMP!"=="" exit /b 0
set "_WIR_VAR=%~2"
if "!_WIR_VAR!"=="" set "_WIR_VAR=libscript"
set "_WIR_VER=%~3"
if "!_WIR_VER!"=="" set "_WIR_VER=latest"
set "_WIR_PM=%~4"
if "!_WIR_PM!"=="" set "_WIR_PM=libscript"
set "_WIR_PKGS=%~5"
set "_WIR_SVC=%~6"
set "_WIR_PRE=%~7"
if "!_WIR_PRE!"=="1" set "_WIR_PRE=true"
if "!_WIR_PRE!"=="0" set "_WIR_PRE=false"
if /i not "!_WIR_PRE!"=="true" set "_WIR_PRE=false"

call :libscript_receipt_path "!_WIR_CMP!" >nul
for %%D in ("!RECEIPT_PATH!") do set "_WIR_DIR=%%~dpD"
if "!_WIR_DIR:~-1!"=="\" set "_WIR_DIR=!_WIR_DIR:~0,-1!"
if not exist "!_WIR_DIR!" mkdir "!_WIR_DIR!"

if exist "!RECEIPT_PATH!" (
    call :libscript_read_receipt_field "!_WIR_CMP!" "variant" >nul 2>&1
    if /i "!RECEIPT_FIELD_VALUE!"=="!_WIR_VAR!" (
        call :libscript_read_receipt_field "!_WIR_CMP!" "preexisting" >nul 2>&1
        if /i "!RECEIPT_FIELD_VALUE!"=="true" set "_WIR_PRE=true"
        if /i "!RECEIPT_FIELD_VALUE!"=="false" set "_WIR_PRE=false"
    )
)

if "!_LRP_IS_83!"=="1" (
    set "_WIR_TMP=!_WIR_DIR!\RECEIPT.TMP"
) else (
    set "_WIR_TMP=!RECEIPT_PATH!.tmp.!RANDOM!"
)
call :ensure_jq
if not errorlevel 1 (
    jq -n --arg comp "!_WIR_CMP!" --arg var "!_WIR_VAR!" --arg ver "!_WIR_VER!" --arg pm "!_WIR_PM!" --arg pkgs "!_WIR_PKGS!" --arg svc "!_WIR_SVC!" --argjson pre "!_WIR_PRE!" "{component:$comp,variant:$var,version:$ver,pkg_mgr:$pm,native_packages:(if $pkgs == \"\" then [] else ($pkgs | split(\" \") | map(select(length > 0))) end),service_unit:$svc,preexisting:$pre}" > "!_WIR_TMP!"
) else (
    > "!_WIR_TMP!" echo {"component":"!_WIR_CMP!","variant":"!_WIR_VAR!","version":"!_WIR_VER!","pkg_mgr":"!_WIR_PM!","native_packages":[],"service_unit":"!_WIR_SVC!","preexisting":!_WIR_PRE!}
)

if exist "!RECEIPT_PATH!" (
    fc /b "!_WIR_TMP!" "!RECEIPT_PATH!" >nul 2>&1
    if not errorlevel 1 (
        del /f /q "!_WIR_TMP!" >nul 2>&1
        exit /b 0
    )
)
move /y "!_WIR_TMP!" "!RECEIPT_PATH!" >nul 2>&1
exit /b 0

:: ## libscript_distro_use
:: Aligns LIBSCRIPT_HOME\bin shims to the installed Windows distro package path or emits a single-version diagnostic.
:libscript_distro_use
call :canonical_comp "%~1"
set "_LDU_CMP=!_CC_OUT!"
set "_LDU_VER=%~2"
if "!_LDU_VER!"=="" set "_LDU_VER=latest"
call :resolve_target_platform ""
set "_LDU_PLAT=!_RTP_OUT!"
call :default_pkg_mgr "!_LDU_PLAT!" ""
set "_LDU_PM=!_DPM_OUT!"
call :libscript_resolve_distro_paths "!_LDU_CMP!" "!_LDU_PLAT!" "!_LDU_PM!" "!_LDU_VER!" >nul 2>&1
echo [INFO] Active distro variant for '!_LDU_CMP!' ^(!_LDU_VER!^) managed via !_LDU_PM! ^(FHS bin: !DISTRO_BIN_DIR!^).
exit /b 0
