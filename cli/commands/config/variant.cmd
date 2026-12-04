@echo off
:: # variant.cmd
::
:: ## Overview
:: Persistent user/host variant preference manager and provenance inspector on Windows (`libscript.cmd config variant`).
::
:: ## Usage
:: libscript.cmd config variant <get|set|pin|unpin|reset|explain|tui> [args...]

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
goto :strip_leading

:: ## strip_leading
:: Shifts past any leading config or variant routing tokens.
:strip_leading
if /i "%~1"=="config" ( shift & goto :strip_leading )
if /i "%~1"=="variant" ( shift & goto :strip_leading )

set "V_ACT=%~1"
if "!V_ACT!"=="" set "V_ACT=tui"
if /i "!V_ACT!"=="--help" goto :show_help
if /i "!V_ACT!"=="-h" goto :show_help
if /i "!V_ACT!"=="/?" goto :show_help
if /i "!V_ACT!"=="help" goto :show_help

call :resolve_preferences_path

if /i "!V_ACT!"=="get" goto :do_get
if /i "!V_ACT!"=="show" goto :do_get
if /i "!V_ACT!"=="set" goto :do_set
if /i "!V_ACT!"=="pin" goto :do_pin
if /i "!V_ACT!"=="unpin" goto :do_unpin
if /i "!V_ACT!"=="reset" goto :do_reset
if /i "!V_ACT!"=="explain" goto :do_explain
if /i "!V_ACT!"=="tui" goto :do_tui

echo Error: Unknown 'config variant' subcommand '!V_ACT!'. 1>&2
goto :show_help_err

:: ## show_help
:: Prints usage instructions and exits 0.
:show_help
call :print_help_body
exit /b 0

:: ## show_help_err
:: Prints usage instructions and exits 1.
:show_help_err
call :print_help_body 1>&2
exit /b 1

:: ## print_help_body
:: Renders CLI subcommand summary for libscript config variant.
:print_help_body
echo Usage: libscript.cmd config variant ^<get^|set^|pin^|unpin^|reset^|explain^|tui^> [args...]
echo   get                         Print active persistent preferences.json
echo   set ^<variant^>               Persist global default_variant
echo   pin ^<component^> ^<variant^>   Persist per-component variant pin
echo   unpin ^<component^>           Remove per-component variant pin
echo   reset                       Reset preferences.json to defaults
echo   explain ^<comp^> [version]    Inspect winning provenance rule, distro package, Docker Hub tag, and FHS paths
echo   tui                         Interactive TUI menu for variant selection
exit /b 0

:: ## resolve_preferences_path
:: Resolves %APPDATA%\libscript\preferences.json or LIBSCRIPT_CONFIG_DIR override.
:resolve_preferences_path
set "PREFERENCES_FILE=!LIBSCRIPT_PREFERENCES_FILE!"
if "!PREFERENCES_FILE!"=="" if defined LIBSCRIPT_CONFIG_DIR set "PREFERENCES_FILE=!LIBSCRIPT_CONFIG_DIR!\preferences.json"
if "!PREFERENCES_FILE!"=="" if defined APPDATA set "PREFERENCES_FILE=!APPDATA!\libscript\preferences.json"
if "!PREFERENCES_FILE!"=="" set "PREFERENCES_FILE=%USERPROFILE%\.config\libscript\preferences.json"
for %%P in ("!PREFERENCES_FILE!") do set "PREFERENCES_DIR=%%~dpP"
if "!PREFERENCES_DIR:~-1!"=="\" set "PREFERENCES_DIR=!PREFERENCES_DIR:~0,-1!"
exit /b 0

:: ## ensure_jq
:: Ensures jq.exe is available on PATH.
:ensure_jq
where jq >nul 2>&1
if not errorlevel 1 exit /b 0
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
where jq >nul 2>&1
exit /b !ERRORLEVEL!

:: ## write_atomic
:: Writes staged file (%1) to destination (%2) only when binary contents differ.
:write_atomic
set "_WA_SRC=%~1"
set "_WA_DST=%~2"
if not exist "!PREFERENCES_DIR!" mkdir "!PREFERENCES_DIR!"
if exist "!_WA_DST!" (
    fc /b "!_WA_SRC!" "!_WA_DST!" >nul 2>&1
    if not errorlevel 1 (
        del /f /q "!_WA_SRC!" >nul 2>&1
        exit /b 0
    )
)
copy /y "!_WA_SRC!" "!_WA_DST!" >nul
del /f /q "!_WA_SRC!" >nul 2>&1
exit /b 0

:: ## validate_variant
:: Normalizes and validates variant token (%1) into VALID_VAR.
:validate_variant
set "_VV_IN=%~1"
set "VALID_VAR="
if /i "!_VV_IN!"=="libscript" set "VALID_VAR=libscript"
if /i "!_VV_IN!"=="libscript-variant" set "VALID_VAR=libscript"
if /i "!_VV_IN!"=="libscript_native" set "VALID_VAR=libscript"
if /i "!_VV_IN!"=="distro" set "VALID_VAR=distro"
if /i "!_VV_IN!"=="distro-variant" set "VALID_VAR=distro"
if /i "!_VV_IN!"=="official" set "VALID_VAR=distro"
if /i "!_VV_IN!"=="system" set "VALID_VAR=distro"
if /i "!_VV_IN!"=="distro-backing" set "VALID_VAR=distro-backing"
if /i "!_VV_IN!"=="official-backing" set "VALID_VAR=distro-backing"
if /i "!_VV_IN!"=="distro-runtimes" set "VALID_VAR=distro-runtimes"
if /i "!_VV_IN!"=="official-runtimes" set "VALID_VAR=distro-runtimes"
if /i "!_VV_IN!"=="vendor-repo" set "VALID_VAR=vendor-repo"
if /i "!_VV_IN!"=="from-source" set "VALID_VAR=from-source"
if "!VALID_VAR!"=="" (
    echo Error: Invalid variant '!_VV_IN!'. 1>&2
    exit /b 1
)
exit /b 0

:: ## do_get
:: Prints active preferences.json or default JSON representation.
:do_get
if exist "!PREFERENCES_FILE!" (
    type "!PREFERENCES_FILE!"
) else (
    echo {"default_variant":"libscript","pins":{}}
)
exit /b 0

:: ## do_set
:: Persists global default_variant into preferences.json.
:do_set
call :validate_variant "%~2"
if errorlevel 1 exit /b 1
set "_TMP_P=!PREFERENCES_FILE!.tmp.!RANDOM!"
if not exist "!PREFERENCES_DIR!" mkdir "!PREFERENCES_DIR!"
set "_USE_JQ_MERGE=0"
call :ensure_jq
if not errorlevel 1 (
    if exist "!PREFERENCES_FILE!" set "_USE_JQ_MERGE=1"
)
if "!_USE_JQ_MERGE!"=="1" (
    jq --arg v "!VALID_VAR!" ".default_variant = $v | .pins = (.pins // {})" "!PREFERENCES_FILE!" > "!_TMP_P!"
) else (
    > "!_TMP_P!" echo {"default_variant":"!VALID_VAR!","pins":{}}
)
call :write_atomic "!_TMP_P!" "!PREFERENCES_FILE!"
echo [OK] Persistent default variant set to "!VALID_VAR!" ^(!PREFERENCES_FILE!^)
exit /b 0

:: ## do_pin
:: Persists per-component variant pin into preferences.json.
:do_pin
set "_PIN_CMP=%~2"
if "!_PIN_CMP!"=="" ( echo Error: component required for pin. 1>&2 & exit /b 1 )
call :validate_variant "%~3"
if errorlevel 1 exit /b 1
call :ensure_jq
if errorlevel 1 ( echo Error: jq is required for pin. 1>&2 & exit /b 1 )
set "_TMP_P=!PREFERENCES_FILE!.tmp.!RANDOM!"
if not exist "!PREFERENCES_DIR!" mkdir "!PREFERENCES_DIR!"
if exist "!PREFERENCES_FILE!" (
    jq --arg c "!_PIN_CMP!" --arg v "!VALID_VAR!" ".pins = ((.pins // {}) + {($c): $v})" "!PREFERENCES_FILE!" > "!_TMP_P!"
) else (
    jq -n --arg c "!_PIN_CMP!" --arg v "!VALID_VAR!" "{default_variant: \"libscript\", pins: {($c): $v}}" > "!_TMP_P!"
)
call :write_atomic "!_TMP_P!" "!PREFERENCES_FILE!"
echo [OK] Pinned component "!_PIN_CMP!" to variant "!VALID_VAR!" ^(!PREFERENCES_FILE!^)
exit /b 0

:: ## do_unpin
:: Removes per-component variant pin from preferences.json.
:do_unpin
set "_UP_CMP=%~2"
if "!_UP_CMP!"=="" ( echo Error: component required for unpin. 1>&2 & exit /b 1 )
if not exist "!PREFERENCES_FILE!" (
    echo [OK] Component "!_UP_CMP!" already unpinned.
    exit /b 0
)
call :ensure_jq
if errorlevel 1 ( echo Error: jq is required for unpin. 1>&2 & exit /b 1 )
set "_TMP_P=!PREFERENCES_FILE!.tmp.!RANDOM!"
jq --arg c "!_UP_CMP!" "if .pins then .pins |= del(.[$c]) else . end" "!PREFERENCES_FILE!" > "!_TMP_P!"
call :write_atomic "!_TMP_P!" "!PREFERENCES_FILE!"
echo [OK] Unpinned component "!_UP_CMP!" ^(!PREFERENCES_FILE!^)
exit /b 0

:: ## do_reset
:: Resets preferences.json to clean built-in defaults.
:do_reset
set "_TMP_P=!PREFERENCES_FILE!.tmp.!RANDOM!"
if not exist "!PREFERENCES_DIR!" mkdir "!PREFERENCES_DIR!"
> "!_TMP_P!" echo {"default_variant":"libscript","pins":{}}
call :write_atomic "!_TMP_P!" "!PREFERENCES_FILE!"
echo [OK] Reset variant preferences to defaults ^(!PREFERENCES_FILE!^)
exit /b 0

:: ## do_explain
:: Prints winning variant, provenance rule, OS package spec, Docker Hub tag, candidate version, and FHS paths.
:do_explain
set "_EX_CMP=%~2"
set "_EX_VER=%~3"
if "!_EX_CMP!"=="" ( echo Error: component required for explain. 1>&2 & exit /b 1 )
if "!_EX_VER!"=="" set "_EX_VER=latest"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_variant "!_EX_CMP!" "!_EX_VER!" "explain" >nul
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_distro_pkg_spec "!_EX_CMP!" "!_EX_VER!" "" "" >nul 2>&1
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_probe_distro_candidate_version "!_EX_CMP!" "winget" "!RESOLVED_DISTRO_PKGS!" >nul 2>&1
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\variant_resolver.cmd" :libscript_resolve_distro_paths "!_EX_CMP!" "" "" "!_EX_VER!" >nul 2>&1
set "_EX_CAND=!PROBED_CANDIDATE_VERSION!"
if "!_EX_CAND!"=="" set "_EX_CAND=(not-probed/offline)"
set "_EX_PKGS=!RESOLVED_DISTRO_PKGS!"
if "!_EX_PKGS!"=="" set "_EX_PKGS=(unsupported)"
set "_EX_DH=(none)"
call :ensure_jq
if not errorlevel 1 (
    for /f "usebackq delims=" %%D in (`jq -r --arg c "!_EX_CMP!" "(.components[$c].docker_hub) as $d | if $d == null then \"(none)\" else ($d.image_repo + \":\" + $d.default_tag) end" "!LIBSCRIPT_ROOT_DIR!\engine\catalog\official_variants.json" 2^>nul`) do set "_EX_DH=%%D"
)
echo component:          !_EX_CMP!
echo requested_version:  !_EX_VER!
echo winning_variant:    !LIBSCRIPT_WINNING_VARIANT! ^(policy: !LIBSCRIPT_WINNING_POLICY!^)
echo provenance_rule:    !LIBSCRIPT_WINNING_PROVENANCE!
echo distro_packages:    !_EX_PKGS!
echo docker_hub_image:   !_EX_DH!
echo candidate_version:  !_EX_CAND!
echo fhs_bin_dir:        !DISTRO_BIN_DIR!
echo fhs_conf_dir:       !DISTRO_CONF_DIR!
echo fhs_data_dir:       !DISTRO_DATA_DIR!
echo fhs_log_dir:        !DISTRO_LOG_DIR!
echo service_unit:       !DISTRO_SERVICE_UNIT!
exit /b 0

:: ## do_tui
:: Interactive console menu selecting persistent default_variant via tui_engine.cmd.
:do_tui
set "_TUI_SEL="
for /f "usebackq delims=" %%S in (`call "!LIBSCRIPT_ROOT_DIR!\cli\commands\config\tui_engine.cmd" :tui_menu "LibScript Variant Policy" "Select persistent default variant policy:" "1" "libscript" "2" "distro" "3" "distro-backing" "4" "distro-runtimes" "5" "vendor-repo" "6" "from-source"`) do set "_TUI_SEL=%%S"
if "!_TUI_SEL!"=="1" call :do_set set libscript
if "!_TUI_SEL!"=="2" call :do_set set distro
if "!_TUI_SEL!"=="3" call :do_set set distro-backing
if "!_TUI_SEL!"=="4" call :do_set set distro-runtimes
if "!_TUI_SEL!"=="5" call :do_set set vendor-repo
if "!_TUI_SEL!"=="6" call :do_set set from-source
exit /b 0
