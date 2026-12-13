@echo off
REM # run_hooks.cmd
REM ## Overview
REM Executes defined lifecycle hooks from an install manifest on Windows. Supports both .hooks and .lifecycle_hooks (including under .infrastructure), working_dir, OS filtering, cmd_windows, and conditions.
REM ## Usage
REM Run `run_hooks.cmd <json_file> <hook_type>` (e.g. pre_install, post_install, build, db_migrate, seed, pre_start, post_start, pre_stop, post_stop, health).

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
if "!SERVICE_EXTRA_PATH!"=="" set "SERVICE_EXTRA_PATH="
if "!FORCE_REINSTALL!"=="" set "FORCE_REINSTALL="
if "!LIBSCRIPT_FORCE_SEED!"=="" set "LIBSCRIPT_FORCE_SEED="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_LS_TMP!" mkdir "!_LS_TMP!" >nul 2>&1

if /i "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /i "%~1"=="-?" (call :show_help & exit /b !errorlevel!)
goto :args_ready

REM ## show_help
REM Displays usage and supported lifecycle hook types.
:show_help
echo Usage: run_hooks.cmd ^<json_file^> ^<hook_type^>
echo Supported hook types: pre_install, post_install, build, db_migrate, seed, pre_start, post_start, pre_stop, post_stop, health
exit /b 0

REM ## args_ready
REM Continues hook execution after CLI flag checks.
:args_ready

set "json_file=%~1"
set "hook_type=%~2"

if "!json_file!"=="" exit /b 0
if "!hook_type!"=="" exit /b 0
if not exist "!json_file!" exit /b 0

for %%P in ("!json_file!") do set "MANIFEST_DIR=%%~dpP"
if defined MANIFEST_DIR (
    if "!MANIFEST_DIR:~-1!"=="\" set "MANIFEST_DIR=!MANIFEST_DIR:~0,-1!"
)

if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" (
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\env_printer.cmd" --hydrate "!json_file!"
)
for %%E in ("!MANIFEST_DIR!\.env" "!MANIFEST_DIR!\.env.secrets" "!MANIFEST_DIR!\.env.libscript") do (
    if exist "%%~fE" (
        for /f "usebackq tokens=1* delims==" %%A in ("%%~fE") do (
            set "_env_k=%%A"
            if defined _env_k if not "!_env_k:~0,1!"=="#" (
                REM wincheck disable=CMD2013
                set "%%A=%%~B"
            )
        )
    )
)
if defined SERVICE_PATH set "PATH=!SERVICE_PATH!;!PATH!"
if not "!SERVICE_EXTRA_PATH!"=="" set "PATH=!SERVICE_EXTRA_PATH!;!PATH!"
call :dedup_hook_path

set "_JQ_HOOK_FILE=!_LS_TMP!\libscript_rh_merge_!RANDOM!_!RANDOM!.jq"
set "_JQ_OS_FILE=!_LS_TMP!\libscript_rh_os_!RANDOM!_!RANDOM!.jq"
call :_write_jq_helpers "!_JQ_HOOK_FILE!" "!_JQ_OS_FILE!"

set "HAS_HOOKS=0"
for /f "usebackq delims=" %%i in (`jq -c --arg ht "!hook_type!" -f "!_JQ_HOOK_FILE!" "!json_file!" 2^>nul`) do (
    set "HAS_HOOKS=1"
)
if "!HAS_HOOKS!"=="0" (
    del /f /q "!_JQ_HOOK_FILE!" "!_JQ_OS_FILE!" >nul 2>&1
    exit /b 0
)

echo [INFO] [HOOKS:!hook_type!] Running !hook_type! lifecycle hooks from !json_file!...

set "HOOK_FAILED=0"
for /f "usebackq delims=" %%i in (`jq -c --arg ht "!hook_type!" -f "!_JQ_HOOK_FILE!" "!json_file!" 2^>nul`) do (
    if "!HOOK_FAILED!"=="0" (
        set "hook=%%i"
        call :exec_single_hook
        if errorlevel 1 set "HOOK_FAILED=1"
    )
)
del /f /q "!_JQ_HOOK_FILE!" "!_JQ_OS_FILE!" >nul 2>&1
if "!HOOK_FAILED!"=="1" exit /b 1
exit /b 0

REM ## _write_jq_helpers
REM Writes temporary jq filters for lifecycle hook deduplication and OS matching.
:_write_jq_helpers
> "%~1" echo ((.hooks[$ht] // []) + (.infrastructure.hooks[$ht] // []) + (.lifecycle_hooks[$ht] // []) + (.infrastructure.lifecycle_hooks[$ht] // [])) ^| reduce .[] as $item ({seen: {}, list: []}; (($item ^| if type == "object" then (.name // "") else "" end)) as $k ^| if (($k ^| length ^> 0) and (.seen[$k] // false)) then . else .list += [$item] ^| if ($k ^| length ^> 0) then .seen[$k] = true else . end end) ^| .list[]?
> "%~2" echo (.os // .platform) as $p ^| if $p == null then "1" elif ($p ^| type) == "string" then (if ($p ^| ascii_downcase) == "windows" or ($p ^| ascii_downcase) == "all" then "1" else "0" end) elif ($p ^| type) == "array" then (if ([ $p[] ^| ascii_downcase ] ^| any(. == "windows" or . == "all")) then "1" else "0" end) else "1" end
exit /b 0

REM ## dedup_hook_path
REM Deduplicates semicolon-separated entries in PATH and updates SERVICE_PATH.
:dedup_hook_path
set "_DHP_OUT="
set "_DHP_TMP=!_LS_TMP!\libscript_dhp_!RANDOM!_!RANDOM!.txt"
if defined PATH (
    for %%P in ("!PATH:;=" "!") do (
        set "_DHP_SEG=%%~P"
        if not "!_DHP_SEG!"=="" (
            > "!_DHP_TMP!" echo.;!_DHP_OUT!;
            findstr /I /C:";!_DHP_SEG!;" "!_DHP_TMP!" >nul 2>&1
            if errorlevel 1 (
                if defined _DHP_OUT (
                    set "_DHP_OUT=!_DHP_OUT!;!_DHP_SEG!"
                ) else (
                    set "_DHP_OUT=!_DHP_SEG!"
                )
            )
        )
    )
)
if exist "!_DHP_TMP!" del /f /q "!_DHP_TMP!" >nul 2>&1
if defined _DHP_OUT (
    set "PATH=!_DHP_OUT!"
    set "SERVICE_PATH=!_DHP_OUT!"
)
exit /b 0

REM ## exec_single_hook
REM Evaluates and executes an individual hook item.
:exec_single_hook
set "first_char="
if defined hook set "first_char=!hook:~0,1!"
if not "!first_char!"=="{" (
    set "raw_cmd="
    if defined hook set "raw_cmd=!hook:~1,-1!"
    if not "!raw_cmd!"=="" (
        set "_PATH_CHK_TMP=!_LS_TMP!\libscript_rh_p_chk_!RANDOM!_!RANDOM!.txt"
        for %%B in ("!MANIFEST_DIR!\.venv\Scripts" "!MANIFEST_DIR!\node_modules\.bin") do (
            if exist "%%~fB" (
                > "!_PATH_CHK_TMP!" echo.;!PATH!;
                findstr /I /C:";%%~fB;" "!_PATH_CHK_TMP!" >nul 2>&1
                if errorlevel 1 set "PATH=%%~fB;!PATH!"
            )
        )
        if exist "!_PATH_CHK_TMP!" del /f /q "!_PATH_CHK_TMP!" >nul 2>&1
        echo [INFO] [HOOK:!hook_type!] ^(inline^) working_dir=!MANIFEST_DIR!: Executing hook...
        pushd "!MANIFEST_DIR!"
        cmd.exe /c "!raw_cmd!"
        set "rc=!errorlevel!"
        popd
        if not "!rc!"=="0" (
            echo [ERROR] [HOOK:!hook_type!] ^(inline^) failed with non-zero exit status: !raw_cmd! >&2
            exit /b !rc!
        )
        echo [INFO] [HOOK:!hook_type!] ^(inline^) completed
    )
    exit /b 0
)

set "name=unnamed_hook"
set "cmd="
set "cond="
set "raw_wd=."
set "os_match=1"
set "_HOOK_ENT_TMP=!_LS_TMP!\libscript_rh_ent_!RANDOM!_!RANDOM!.json"
> "!_HOOK_ENT_TMP!" echo.!hook!

for /f "usebackq delims=" %%n in (`jq -r --arg d "unnamed_hook" ".name // $d" "!_HOOK_ENT_TMP!" 2^>nul`) do set "name=%%n"
for /f "usebackq delims=" %%c in (`jq -r ".cmd_windows // .command_windows // .command // empty" "!_HOOK_ENT_TMP!" 2^>nul`) do set "cmd=%%c"
for /f "usebackq delims=" %%d in (`jq -r ".condition // empty" "!_HOOK_ENT_TMP!" 2^>nul`) do set "cond=%%d"
for /f "usebackq delims=" %%w in (`jq -r --arg d "." ".working_dir // .cwd // $d" "!_HOOK_ENT_TMP!" 2^>nul`) do set "raw_wd=%%w"
for /f "usebackq delims=" %%o in (`jq -r -f "!_JQ_OS_FILE!" "!_HOOK_ENT_TMP!" 2^>nul`) do set "os_match=%%o"
del /f /q "!_HOOK_ENT_TMP!" >nul 2>&1

if "!os_match!"=="0" (
    echo [INFO] [HOOK:!hook_type!] Skipping hook '!name!': OS filter does not match windows
    exit /b 0
)

set "hook_wd=!MANIFEST_DIR!"
if defined raw_wd if not "!raw_wd!"=="." (
    if "!raw_wd:~1,1!"==":" (
        set "hook_wd=!raw_wd!"
    ) else (
        set "hook_wd=!MANIFEST_DIR!\!raw_wd:/=\!"
    )
)

set "skip=0"
if defined cond if not "!cond!"=="" (
    set "_COND_TMP=!_LS_TMP!\libscript_rh_cond_!RANDOM!_!RANDOM!.txt"
    > "!_COND_TMP!" echo.!cond!
    findstr /b /c:"unless_exists " "!_COND_TMP!" >nul 2>&1
    if not errorlevel 1 (
        set "file=!cond:unless_exists =!"
        set "file_win="
        if defined file set "file_win=!file:/=\!"
        if defined file_win (
            if exist "!hook_wd!\!file_win!" set "skip=1"
            if exist "!file_win!" set "skip=1"
        )
        if "!skip!"=="1" echo [INFO] [HOOK:!hook_type!] Skipping hook '!name!': !file! exists
    )
    findstr /b /c:"if_exists " "!_COND_TMP!" >nul 2>&1
    if not errorlevel 1 (
        set "file=!cond:if_exists =!"
        set "file_win="
        if defined file set "file_win=!file:/=\!"
        set "exists_flag=0"
        if defined file_win (
            if exist "!hook_wd!\!file_win!" set "exists_flag=1"
            if exist "!file_win!" set "exists_flag=1"
        )
        if "!exists_flag!"=="0" (
            echo [INFO] [HOOK:!hook_type!] Skipping hook '!name!': !file! does not exist
            set "skip=1"
        )
    )
    findstr /b /c:"unless_command " "!_COND_TMP!" >nul 2>&1
    if not errorlevel 1 (
        set "chk_cmd=!cond:unless_command =!"
        where "!chk_cmd!" >nul 2>nul
        if not errorlevel 1 (
            echo [INFO] [HOOK:!hook_type!] Skipping hook '!name!': command !chk_cmd! already in PATH
            set "skip=1"
        )
    )
    findstr /b /c:"unless_env " "!_COND_TMP!" >nul 2>&1
    if not errorlevel 1 (
        set "_u_expr=!cond:unless_env =!"
        for /f "tokens=1,2 delims==" %%K in ("!_u_expr!") do (
            set "_u_key=%%K"
            set "_u_val=%%L"
            set "_u_cur="
            if not "!_u_key!"=="" call set "_u_cur=%%!_u_key!%%"
            if "!_u_cur!"=="!_u_val!" if not "!FORCE_REINSTALL!"=="1" if not "!LIBSCRIPT_FORCE_SEED!"=="1" (
                echo [INFO] [HOOK:!hook_type!] Skipping hook '!name!': !_u_key!=!_u_val! already satisfied
                set "skip=1"
            )
        )
    )
    del /f /q "!_COND_TMP!" >nul 2>&1
)

if "!skip!"=="1" exit /b 0
if "!cmd!"=="" exit /b 0

set "_PATH_CHK_TMP=!_LS_TMP!\libscript_rh_p_chk_!RANDOM!_!RANDOM!.txt"
for %%B in ("!hook_wd!\.venv\Scripts" "!hook_wd!\node_modules\.bin" "!MANIFEST_DIR!\.venv\Scripts" "!MANIFEST_DIR!\node_modules\.bin") do (
    if exist "%%~fB" (
        > "!_PATH_CHK_TMP!" echo.;!PATH!;
        findstr /I /C:";%%~fB;" "!_PATH_CHK_TMP!" >nul 2>&1
        if errorlevel 1 set "PATH=%%~fB;!PATH!"
    )
)
if exist "!_PATH_CHK_TMP!" del /f /q "!_PATH_CHK_TMP!" >nul 2>&1

echo [INFO] [HOOK:!hook_type!] ^(!name!^) working_dir=!hook_wd!: Executing hook...
pushd "!hook_wd!"
cmd.exe /c "!cmd!"
set "rc=!errorlevel!"
popd
if not "!rc!"=="0" (
    echo [ERROR] [HOOK:!hook_type!] ^(!name!^) failed with non-zero exit status: !cmd! >&2
    exit /b !rc!
)
echo [INFO] [HOOK:!hook_type!] ^(!name!^) completed
exit /b 0
