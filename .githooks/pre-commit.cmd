@echo off
REM # pre-commit.cmd
REM ## Overview
REM Zero-PowerShell Windows Batch Git pre-commit orchestrator executing staged Prettier normalization,
REM concurrent static audits (`cspell`, `audit_standards`, `audit_posix`, `audit_tiers`,
REM `audit_version_manager`, `audit_schema_vars`, `audit_stacks`, `shellcheck`, `wincheck`, `doc_coverage`),
REM and parallel schema/README synchronization via `engine\common\parallel.cmd` (falling back sequentially on MS-DOS).
REM ## Usage
REM .githooks\pre-commit.cmd [--all]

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
if "!LIBSCRIPT_OFFLINE!"=="" set "LIBSCRIPT_OFFLINE="
if "!LIBSCRIPT_FORCE_OFFLINE!"=="" set "LIBSCRIPT_FORCE_OFFLINE="
if "!SHELLCHECK_VERSION!"=="" set "SHELLCHECK_VERSION="
if "!WIN_CMD_RS_VERSION!"=="" set "WIN_CMD_RS_VERSION="
if "!LIBSCRIPT_WINCHECK_SEVERITY!"=="" set "LIBSCRIPT_WINCHECK_SEVERITY="
if "!LIBSCRIPT_WINCHECK_DIALECT!"=="" set "LIBSCRIPT_WINCHECK_DIALECT="
if "!LIBSCRIPT_WINCHECK_EXCLUDE!"=="" set "LIBSCRIPT_WINCHECK_EXCLUDE="

if /I "%~1"=="--sc-worker" (
    call :sc_worker_entry %*
    exit /b !errorlevel!
)
if /I "%~1"=="--wc-worker" (
    call :wc_worker_entry %*
    exit /b !errorlevel!
)
if /I "%~1"=="--cspell-worker" (
    call :cspell_worker_entry %*
    exit /b !errorlevel!
)

set "HOOK_REPO_ROOT=%CD%"
if not exist "!HOOK_REPO_ROOT!\.git" if exist "%LIBSCRIPT_ROOT_DIR%\.git" set "HOOK_REPO_ROOT=%LIBSCRIPT_ROOT_DIR%"
for /f "delims=" %%R in ('git rev-parse --show-toplevel 2^>nul') do (
    if exist "%%~fR" set "HOOK_REPO_ROOT=%%~fR"
)
cd /d "!HOOK_REPO_ROOT!" 2>nul

set "_PC_LS_HOME=%LIBSCRIPT_HOME%"
if "!_PC_LS_HOME!"=="" set "_PC_LS_HOME=%USERPROFILE%\.libscript"
if exist "!_PC_LS_HOME!\bin" call :append_path_if_missing "!_PC_LS_HOME!\bin"

if exist "!LIBSCRIPT_ROOT_DIR!\_lib\languages\nodejs\env.cmd" (
    set "_PC_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\languages\nodejs\env.cmd" >nul 2>&1
    set "STACK=!_PC_SAVED_ST!"
)

where jq >nul 2>&1
if errorlevel 1 if exist "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" (
    set "_PC_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\utilities\jq\env.cmd" >nul 2>&1
    set "STACK=!_PC_SAVED_ST!"
)

set "_PC_SAVED_ST=!STACK!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\parallel.cmd" :detect_jobs
set "STACK=!_PC_SAVED_ST!"
if "!LIBSCRIPT_RESOLVED_JOBS!"=="" set "LIBSCRIPT_RESOLVED_JOBS=1"

echo Running pre-commit hooks ^(jobs=!LIBSCRIPT_RESOLVED_JOBS!^)...

set "AUDIT_MODE=--staged"
set "GIT_FILE_CMD=git diff --no-ext-diff --cached --name-only "--diff-filter=ACM""
if /I "%~1"=="--all" (
    set "AUDIT_MODE=--all"
    set "GIT_FILE_CMD=git ls-files --cached --others --exclude-standard"
)

set "_PC_BASE=%TEMP%"
if not "!_PC_BASE!"=="" if not exist "!_PC_BASE!" set "_PC_BASE="
if "!_PC_BASE!"=="" set "_PC_BASE=%TMP%"
if not "!_PC_BASE!"=="" if not exist "!_PC_BASE!" set "_PC_BASE="
if "!_PC_BASE!"=="" set "_PC_BASE=!LIBSCRIPT_ROOT_DIR!\tests_tmp"
if not exist "!_PC_BASE!" mkdir "!_PC_BASE!" >nul 2>&1
set "_PC_WORK=!_PC_BASE!\lsp_pc_!RANDOM!_!RANDOM!"
if not exist "!_PC_WORK!" mkdir "!_PC_WORK!"

set "_PC_STAGED=!_PC_WORK!\STAGED.TXT"
set "_PC_CHECK=!_PC_WORK!\CHECK.TXT"
type nul > "!_PC_STAGED!"
type nul > "!_PC_CHECK!"

git diff --no-ext-diff --cached --name-only "--diff-filter=ACM" > "!_PC_STAGED!" 2>nul
if /I "!AUDIT_MODE!"=="--all" (
    !GIT_FILE_CMD! > "!_PC_CHECK!" 2>nul
) else (
    for /f "usebackq delims=" %%F in ("!_PC_STAGED!") do (
        if exist "%%F" echo.%%F>> "!_PC_CHECK!"
    )
)

REM Wave 1: Batched Prettier normalization + idempotent toolchain bootstrap
if /I not "!AUDIT_MODE!"=="--all" (
    call :format_staged_batches
)

call :ensure_shellcheck_bootstrapped
if errorlevel 1 (
    rmdir /s /q "!_PC_WORK!" >nul 2>&1
    exit /b 1
)

set "SHELLCHECK_OPT_ARGS="
shellcheck --list-optional <nul 2>nul | findstr /C:"useless-use-of-cat" >nul 2>&1
if not errorlevel 1 set "SHELLCHECK_OPT_ARGS=-o useless-use-of-cat"

set "_PC_SC_LIST=!_PC_WORK!\SC.TXT"
set "_PC_WC_LIST=!_PC_WORK!\WC.TXT"
type nul > "!_PC_SC_LIST!"
type nul > "!_PC_WC_LIST!"
!GIT_FILE_CMD! -- "*.sh" ".githooks/pre-commit" > "!_PC_WORK!\RAW_SC.TXT" 2>nul
!GIT_FILE_CMD! -- "*.cmd" "*.bat" > "!_PC_WORK!\RAW_WC.TXT" 2>nul

set "_PC_HAS_DEL=0"
git ls-files --deleted > "!_PC_WORK!\DEL.TXT" 2>nul
for %%Z in ("!_PC_WORK!\DEL.TXT") do if not "%%~zZ"=="" if not "%%~zZ"=="0" set "_PC_HAS_DEL=1"

set "_PC_FAST_ALL=0"
if /I "!AUDIT_MODE!"=="--all" (
    if "!_PC_HAS_DEL!"=="0" set "_PC_FAST_ALL=1"
)
if "!_PC_FAST_ALL!"=="1" (
    findstr /V /I /R /C:"^node_modules[/\\]" /C:"[/\\]node_modules[/\\]" /C:"^\.git[/\\]" /C:"[/\\]\.git[/\\]" /C:"^tests_tmp[/\\]" /C:"[/\\]tests_tmp[/\\]" /C:"^cache[/\\]" /C:"[/\\]cache[/\\]" /C:"^build[/\\]" /C:"[/\\]build[/\\]" /C:"^gen[/\\]" /C:"[/\\]gen[/\\]" "!_PC_WORK!\RAW_SC.TXT" > "!_PC_SC_LIST!" 2>nul
    findstr /V /I /R /C:"^node_modules[/\\]" /C:"[/\\]node_modules[/\\]" /C:"^\.git[/\\]" /C:"[/\\]\.git[/\\]" /C:"^tests_tmp[/\\]" /C:"[/\\]tests_tmp[/\\]" /C:"^cache[/\\]" /C:"[/\\]cache[/\\]" /C:"^build[/\\]" /C:"[/\\]build[/\\]" /C:"^gen[/\\]" /C:"[/\\]gen[/\\]" "!_PC_WORK!\RAW_WC.TXT" > "!_PC_WC_LIST!" 2>nul
) else (
    for /f "usebackq delims=" %%S in ("!_PC_WORK!\RAW_SC.TXT") do (
        call :maybe_add_sc_file "%%S"
    )
    for /f "usebackq delims=" %%W in ("!_PC_WORK!\RAW_WC.TXT") do (
        call :maybe_add_wc_file "%%W"
    )
)

set "_HAS_WC=0"
for %%Z in ("!_PC_WC_LIST!") do if not "%%~zZ"=="0" set "_HAS_WC=1"
if "!_HAS_WC!"=="1" (
    call :ensure_wincheck_bootstrapped
    if errorlevel 1 (
        rmdir /s /q "!_PC_WORK!" >nul 2>&1
        exit /b 1
    )
)

REM Wave 2: Concurrent static audits & linters
set "_WAVE2=!_PC_WORK!\WAVE2.TXT"
type nul > "!_WAVE2!"

set "_HAS_CHK=0"
for %%Z in ("!_PC_CHECK!") do if not "%%~zZ"=="0" set "_HAS_CHK=1"
if "!_HAS_CHK!"=="1" (
    >>"!_WAVE2!" echo call "!THIS_FILE!" --cspell-worker "!_PC_CHECK!"
)
if exist "!HOOK_REPO_ROOT!\devtools\audit\audit_standards.cmd" (
    >>"!_WAVE2!" echo call "!HOOK_REPO_ROOT!\devtools\audit\audit_standards.cmd" !AUDIT_MODE!
)
if exist "!HOOK_REPO_ROOT!\devtools\audit\audit_posix.cmd" (
    >>"!_WAVE2!" echo call "!HOOK_REPO_ROOT!\devtools\audit\audit_posix.cmd" !AUDIT_MODE!
)
if exist "!HOOK_REPO_ROOT!\devtools\audit\audit_tiers.cmd" (
    >>"!_WAVE2!" echo call "!HOOK_REPO_ROOT!\devtools\audit\audit_tiers.cmd" !AUDIT_MODE!
)
if exist "!HOOK_REPO_ROOT!\devtools\audit\audit_version_manager.cmd" (
    set "_RUN_VM=0"
    if /I "!AUDIT_MODE!"=="--all" set "_RUN_VM=1"
    if "!_RUN_VM!"=="0" (
        findstr /R /C:"^_lib[/\\]" "!_PC_CHECK!" >nul 2>&1
        if not errorlevel 1 set "_RUN_VM=1"
    )
    if "!_RUN_VM!"=="1" (
        >>"!_WAVE2!" echo call "!HOOK_REPO_ROOT!\devtools\audit\audit_version_manager.cmd"
    )
)
if exist "!HOOK_REPO_ROOT!\devtools\audit\audit_schema_vars.cmd" (
    set "_RUN_SV=0"
    if /I "!AUDIT_MODE!"=="--all" set "_RUN_SV=1"
    if "!_RUN_SV!"=="0" (
        findstr /R /C:"^_lib[/\\]" /C:"\.schema\.json$" "!_PC_CHECK!" >nul 2>&1
        if not errorlevel 1 set "_RUN_SV=1"
    )
    if "!_RUN_SV!"=="1" (
        >>"!_WAVE2!" echo call "!HOOK_REPO_ROOT!\devtools\audit\audit_schema_vars.cmd" !AUDIT_MODE!
    )
)
if exist "!HOOK_REPO_ROOT!\devtools\audit\audit_stacks.cmd" (
    set "_RUN_ST=0"
    if /I "!AUDIT_MODE!"=="--all" set "_RUN_ST=1"
    if "!_RUN_ST!"=="0" (
        findstr /R /C:"^workloads[/\\]" "!_PC_CHECK!" >nul 2>&1
        if not errorlevel 1 set "_RUN_ST=1"
    )
    if "!_RUN_ST!"=="1" (
        >>"!_WAVE2!" echo call "!HOOK_REPO_ROOT!\devtools\audit\audit_stacks.cmd" --strict
    )
)

echo Running shellcheck...
set "_HAS_SC=0"
for %%Z in ("!_PC_SC_LIST!") do if not "%%~zZ"=="0" set "_HAS_SC=1"
if "!_HAS_SC!"=="1" (
    call :split_list_shards "!_PC_SC_LIST!" "!_PC_WORK!\SC_S" "!LIBSCRIPT_RESOLVED_JOBS!"
    for /L %%S in (1,1,!LIBSCRIPT_RESOLVED_JOBS!) do (
        if exist "!_PC_WORK!\SC_S%%S.TXT" (
            >>"!_WAVE2!" echo call "!THIS_FILE!" --sc-worker "!_PC_WORK!\SC_S%%S.TXT"
        )
    )
)
if "!_HAS_WC!"=="1" (
    echo Running wincheck...
    call :split_list_shards "!_PC_WC_LIST!" "!_PC_WORK!\WC_S" "!LIBSCRIPT_RESOLVED_JOBS!"
    for /L %%S in (1,1,!LIBSCRIPT_RESOLVED_JOBS!) do (
        if exist "!_PC_WORK!\WC_S%%S.TXT" (
            >>"!_WAVE2!" echo call "!THIS_FILE!" --wc-worker "!_PC_WORK!\WC_S%%S.TXT"
        )
    )
)
if exist "!HOOK_REPO_ROOT!\devtools\audit\doc_coverage.cmd" (
    if /I "!AUDIT_MODE!"=="--all" (
        >>"!_WAVE2!" echo call "!HOOK_REPO_ROOT!\devtools\audit\doc_coverage.cmd" --strict
    ) else (
        >>"!_WAVE2!" echo call "!HOOK_REPO_ROOT!\devtools\audit\doc_coverage.cmd" --strict --staged
    )
)

set "_PC_SAVED_ST=!STACK!"
set "STACK="
call "!LIBSCRIPT_ROOT_DIR!\engine\common\parallel.cmd" :run_tasks "!_WAVE2!"
set "_W2_RC=!ERRORLEVEL!"
set "STACK=!_PC_SAVED_ST!"
if not "!_W2_RC!"=="0" (
    echo [ERROR] One or more concurrent pre-commit audits failed. 1>&2
    rmdir /s /q "!_PC_WORK!" >nul 2>&1
    exit /b 1
)

REM Wave 3: Parallel + staged fast-path Markdown & README table synchronization
set "_NEED_GMD=0"
set "_NEED_UR=0"
if /I "!AUDIT_MODE!"=="--all" (
    set "_NEED_GMD=1"
    set "_NEED_UR=1"
) else if "!_HAS_CHK!"=="1" (
    findstr /I /R /C:"vars\.schema\.json$" /C:"schemas[/\\]vars[/\\]" /C:"devtools[/\\]docs-gen[/\\]" /C:"README\.md$" "!_PC_CHECK!" >nul 2>&1
    if not errorlevel 1 set "_NEED_GMD=1"
    findstr /I /R /C:"manifest\.json$" /C:"README\.md$" /C:"TODO_PLAN\.md$" /C:"TESTING_TODO_PLAN\.md$" /C:"update_results\." "!_PC_CHECK!" >nul 2>&1
    if not errorlevel 1 set "_NEED_UR=1"
)

set "_WAVE3=!_PC_WORK!\WAVE3.TXT"
type nul > "!_WAVE3!"
if "!_NEED_GMD!"=="1" if exist "!HOOK_REPO_ROOT!\devtools\docs-gen\generate_markdown_docs.cmd" (
    echo Regenerating markdown readme files interpolating the json...
    >>"!_WAVE3!" echo call "!HOOK_REPO_ROOT!\devtools\docs-gen\generate_markdown_docs.cmd"
)
if "!_NEED_UR!"=="1" if exist "!HOOK_REPO_ROOT!\tests\update_results.cmd" (
    echo Updating Supported Components in README.md...
    >>"!_WAVE3!" echo call "!HOOK_REPO_ROOT!\tests\update_results.cmd"
)

for %%Z in ("!_WAVE3!") do if not "%%~zZ"=="0" (
    set "_PC_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\parallel.cmd" :run_tasks "!_WAVE3!" 2
    set "_W3_RC=!ERRORLEVEL!"
    set "STACK=!_PC_SAVED_ST!"
    if not "!_W3_RC!"=="0" (
        rmdir /s /q "!_PC_WORK!" >nul 2>&1
        exit /b 1
    )
)

if "!_NEED_GMD!"=="1" (
    set "_FMT_LOGGED=0"
    for /f "delims=" %%F in ('git ls-files -m 2^>nul') do (
        if /I "%%~nxF"=="README.md" (
            if "!_FMT_LOGGED!"=="0" (
                echo Formatting modified README.md files...
                set "_FMT_LOGGED=1"
            )
            call :run_prettier_cmd "%%F"
            git add "%%F"
        )
    )
)

if exist "!HOOK_REPO_ROOT!\devtools\audit\doc_coverage.cmd" if exist "!HOOK_REPO_ROOT!\README.md" (
    findstr /C:"badge/doc%%20coverage-100%%25-brightgreen.svg" "!HOOK_REPO_ROOT!\README.md" >nul 2>&1
    if errorlevel 1 (
        echo Updating Doc Coverage shield in README.md...
        call "!HOOK_REPO_ROOT!\devtools\audit\doc_coverage.cmd" --update-readme
        if errorlevel 1 (
            rmdir /s /q "!_PC_WORK!" >nul 2>&1
            exit /b 1
        )
    )
)

if exist "README.md" (
    where git >nul 2>&1
    if not errorlevel 1 (
        git diff --quiet -- README.md >nul 2>&1
        if errorlevel 1 (
            echo Formatting README.md...
            call :run_prettier_cmd README.md
            git add README.md
        )
    )
)

rmdir /s /q "!_PC_WORK!" >nul 2>&1
echo Pre-commit hook completed successfully.
goto :_pc_exit_ok

REM ## run_prettier_cmd
REM Formats one or more files using local node_modules prettier, global prettier, or online npx fallback.
:run_prettier_cmd
if exist "!HOOK_REPO_ROOT!\node_modules\.bin\prettier.cmd" (
    call "!HOOK_REPO_ROOT!\node_modules\.bin\prettier.cmd" --write %* >nul 2>&1
    exit /b 0
)
where prettier >nul 2>&1
if not errorlevel 1 (
    call prettier --write %* >nul 2>&1
    exit /b 0
)
where npx >nul 2>&1
if not errorlevel 1 if not "%LIBSCRIPT_OFFLINE%"=="1" (
    call npx --yes prettier --write %* >nul 2>&1
)
exit /b 0

REM ## format_staged_batches
REM Formats staged JSON, YAML, and Markdown files in batches of 40 via Prettier and re-stages them.
:format_staged_batches
set "_FMT_B="
set /a "_FMT_N=0"
for /f "usebackq delims=" %%F in ("!_PC_STAGED!") do (
    if exist "%%F" (
        set "_EXT=%%~xF"
        set "_DO_FMT=0"
        if /I "!_EXT!"==".json" set "_DO_FMT=1"
        if /I "!_EXT!"==".yml" set "_DO_FMT=1"
        if /I "!_EXT!"==".yaml" set "_DO_FMT=1"
        if /I "!_EXT!"==".md" set "_DO_FMT=1"
        if "!_DO_FMT!"=="1" (
            set "_FMT_B=!_FMT_B! "%%F""
            set /a "_FMT_N+=1"
            if "!_FMT_N!"=="40" (
                call :run_prettier_cmd !_FMT_B!
                git add -- !_FMT_B! >nul 2>&1
                set "_FMT_B="
                set /a "_FMT_N=0"
            )
        )
    )
)
if not "!_FMT_N!"=="0" (
    call :run_prettier_cmd !_FMT_B!
    git add -- !_FMT_B! >nul 2>&1
)
exit /b 0

REM ## maybe_add_sc_file
REM Appends an existing non-excluded POSIX script path to _PC_SC_LIST.
:maybe_add_sc_file
set "_MSC_F=%~1"
set "_MSC_N=!_MSC_F:\=/!"
if /I "!_MSC_N:~0,13!"=="node_modules/" exit /b 0
if not "!_MSC_N:/node_modules/=!"=="!_MSC_N!" exit /b 0
if /I "!_MSC_N:~0,5!"==".git/" exit /b 0
if not "!_MSC_N:/.git/=!"=="!_MSC_N!" exit /b 0
if /I "!_MSC_N:~0,10!"=="tests_tmp/" exit /b 0
if not "!_MSC_N:/tests_tmp/=!"=="!_MSC_N!" exit /b 0
if /I "!_MSC_N:~0,6!"=="cache/" exit /b 0
if not "!_MSC_N:/cache/=!"=="!_MSC_N!" exit /b 0
if /I "!_MSC_N:~0,6!"=="build/" exit /b 0
if not "!_MSC_N:/build/=!"=="!_MSC_N!" exit /b 0
if /I "!_MSC_N:~0,4!"=="gen/" exit /b 0
if not "!_MSC_N:/gen/=!"=="!_MSC_N!" exit /b 0
if exist "!_MSC_F!" echo.!_MSC_N!>> "!_PC_SC_LIST!"
exit /b 0

REM ## maybe_add_wc_file
REM Appends an existing non-excluded Windows Batch script path to _PC_WC_LIST.
:maybe_add_wc_file
set "_MWC_F=%~1"
set "_MWC_N=!_MWC_F:\=/!"
if /I "!_MWC_N:~0,13!"=="node_modules/" exit /b 0
if not "!_MWC_N:/node_modules/=!"=="!_MWC_N!" exit /b 0
if /I "!_MWC_N:~0,5!"==".git/" exit /b 0
if not "!_MWC_N:/.git/=!"=="!_MWC_N!" exit /b 0
if /I "!_MWC_N:~0,10!"=="tests_tmp/" exit /b 0
if not "!_MWC_N:/tests_tmp/=!"=="!_MWC_N!" exit /b 0
if /I "!_MWC_N:~0,6!"=="cache/" exit /b 0
if not "!_MWC_N:/cache/=!"=="!_MWC_N!" exit /b 0
if /I "!_MWC_N:~0,6!"=="build/" exit /b 0
if not "!_MWC_N:/build/=!"=="!_MWC_N!" exit /b 0
if /I "!_MWC_N:~0,4!"=="gen/" exit /b 0
if not "!_MWC_N:/gen/=!"=="!_MWC_N!" exit /b 0
if exist "!_MWC_F!" echo.!_MWC_N!>> "!_PC_WC_LIST!"
exit /b 0

REM ## load_shellcheck_env
REM Loads the isolated ShellCheck version manager PATH while preserving STACK state.
:load_shellcheck_env
if exist "%LIBSCRIPT_ROOT_DIR%\_lib\toolchains\shellcheck\env.cmd" (
    set "_SC_SAVED_STACK=%STACK%"
    set "STACK="
    call "%LIBSCRIPT_ROOT_DIR%\_lib\toolchains\shellcheck\env.cmd" >nul 2>&1
    set "STACK=!_SC_SAVED_STACK!"
)
exit /b 0

REM ## ensure_shellcheck_bootstrapped
REM Ensures shellcheck is available on PATH on Windows, installing it via LibScript when nonexistent.
:ensure_shellcheck_bootstrapped
call :load_shellcheck_env
where shellcheck >nul 2>&1
if not errorlevel 1 (
    shellcheck --version <nul >nul 2>&1
    if not errorlevel 1 exit /b 0
)
echo [BOOTSTRAP] shellcheck not found on PATH; installing via LibScript version manager...
set "_SC_BOOT_VER=%SHELLCHECK_VERSION%"
if "!_SC_BOOT_VER!"=="" set "_SC_BOOT_VER=latest"
set "_PC_SAVED_STACK=%STACK%"
REM wincheck disable=CMD2013
set "LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB=1"
set "STACK="
call "%LIBSCRIPT_ROOT_DIR%\libscript.cmd" install shellcheck "!_SC_BOOT_VER!"
set "_SC_INST_RC=!errorlevel!"
set "STACK=!_PC_SAVED_STACK!"
if not "!_SC_INST_RC!"=="0" (
    echo [ERROR] Failed to bootstrap shellcheck via LibScript version manager. 1>&2
    exit /b 1
)
call :load_shellcheck_env
where shellcheck >nul 2>&1
if errorlevel 1 (
    echo [ERROR] shellcheck still not found on PATH after bootstrap. 1>&2
    exit /b 1
)
shellcheck --version <nul >nul 2>&1
if errorlevel 1 (
    echo [ERROR] shellcheck failed version check after bootstrap. 1>&2
    exit /b 1
)
exit /b 0

REM ## load_wincheck_env
REM Loads the isolated win-cmd-rs version manager PATH while preserving STACK state.
:load_wincheck_env
if exist "%LIBSCRIPT_ROOT_DIR%\_lib\toolchains\win-cmd-rs\env.cmd" (
    set "_WC_SAVED_STACK=%STACK%"
    set "STACK="
    call "%LIBSCRIPT_ROOT_DIR%\_lib\toolchains\win-cmd-rs\env.cmd" >nul 2>&1
    set "STACK=!_WC_SAVED_STACK!"
)
exit /b 0

REM ## ensure_wincheck_bootstrapped
REM Ensures wincheck is available on PATH on Windows, installing win-cmd-rs via LibScript when nonexistent.
:ensure_wincheck_bootstrapped
call :load_wincheck_env
set "_NEED_WC_BOOT=1"
where wincheck >nul 2>&1
if not errorlevel 1 (
    set "_WC_VER_STR="
    for /f "delims=" %%V in ('wincheck --version ^<nul 2^>nul') do set "_WC_VER_STR=%%V"
    if not "!_WC_VER_STR!"=="" (
        if "!_WC_VER_STR: 0.0.1=!"=="!_WC_VER_STR!" set "_NEED_WC_BOOT=0"
        if not "%WIN_CMD_RS_VERSION%"=="" set "_NEED_WC_BOOT=0"
        if "%LIBSCRIPT_OFFLINE%"=="1" set "_NEED_WC_BOOT=0"
        if "%LIBSCRIPT_FORCE_OFFLINE%"=="1" set "_NEED_WC_BOOT=0"
        if "!_NEED_WC_BOOT!"=="1" echo [BOOTSTRAP] Upgrading wincheck from 0.0.1 to latest via LibScript version manager...
    ) else (
        echo [BOOTSTRAP] wincheck not found on PATH; installing via LibScript version manager...
    )
) else (
    echo [BOOTSTRAP] wincheck not found on PATH; installing via LibScript version manager...
)
if "!_NEED_WC_BOOT!"=="0" exit /b 0
set "_WC_BOOT_VER=%WIN_CMD_RS_VERSION%"
if "!_WC_BOOT_VER!"=="" set "_WC_BOOT_VER=latest"
set "_PC_SAVED_STACK=%STACK%"
REM wincheck disable=CMD2013
set "LIBSCRIPT_NEVER_REFRESH_CHECKSUM_DB=1"
set "STACK="
call "%LIBSCRIPT_ROOT_DIR%\libscript.cmd" install win-cmd-rs "!_WC_BOOT_VER!"
set "_WC_INST_RC=!errorlevel!"
set "STACK=!_PC_SAVED_STACK!"
if not "!_WC_INST_RC!"=="0" (
    echo [ERROR] Failed to bootstrap win-cmd-rs ^(wincheck^) via LibScript version manager. 1>&2
    exit /b 1
)
call :load_wincheck_env
where wincheck >nul 2>&1
if errorlevel 1 (
    echo [ERROR] wincheck still not found on PATH after bootstrap. 1>&2
    exit /b 1
)
wincheck --version <nul >nul 2>&1
if errorlevel 1 (
    echo [ERROR] wincheck failed version check after bootstrap. 1>&2
    exit /b 1
)
exit /b 0

REM ## cspell_worker_entry
REM Runs cspell spellcheck against the candidate list file %~2 streamed via stdin from HOOK_REPO_ROOT.
:cspell_worker_entry
set "_CSW_LIST=%~2"
if "!_CSW_LIST!"=="" exit /b 0
if not exist "!_CSW_LIST!" exit /b 0
if "!HOOK_REPO_ROOT!"=="" (
    set "HOOK_REPO_ROOT=%CD%"
    if not exist "!HOOK_REPO_ROOT!\.git" if exist "!LIBSCRIPT_ROOT_DIR!\.git" set "HOOK_REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
    for /f "delims=" %%R in ('git rev-parse --show-toplevel 2^>nul') do (
        if exist "%%~fR" set "HOOK_REPO_ROOT=%%~fR"
    )
)
cd /d "!HOOK_REPO_ROOT!" 2>nul
set "_CSW_LS_HOME=%LIBSCRIPT_HOME%"
if "!_CSW_LS_HOME!"=="" set "_CSW_LS_HOME=%USERPROFILE%\.libscript"
if exist "!_CSW_LS_HOME!\bin" call :append_path_if_missing "!_CSW_LS_HOME!\bin"
if exist "!LIBSCRIPT_ROOT_DIR!\_lib\languages\nodejs\env.cmd" (
    set "_CSW_SAVED_ST=!STACK!"
    set "STACK="
    call "!LIBSCRIPT_ROOT_DIR!\_lib\languages\nodejs\env.cmd" >nul 2>&1
    set "STACK=!_CSW_SAVED_ST!"
)
if exist "!HOOK_REPO_ROOT!\node_modules\.bin\cspell.cmd" (
    echo Running spellcheck...
    call "!HOOK_REPO_ROOT!\node_modules\.bin\cspell.cmd" lint --no-progress --no-summary --no-must-find-files --file-list stdin < "!_CSW_LIST!"
    set "_CSW_RC=!ERRORLEVEL!"
    if not "!_CSW_RC!"=="0" (
        echo [ERROR] Spellcheck failed. Fix typos or add words to .cspell.json. 1>&2
        exit /b 1
    )
    exit /b 0
)
where cspell >nul 2>&1
if not errorlevel 1 (
    echo Running spellcheck...
    call cspell lint --no-progress --no-summary --no-must-find-files --file-list stdin < "!_CSW_LIST!"
    set "_CSW_RC=!ERRORLEVEL!"
    if not "!_CSW_RC!"=="0" (
        echo [ERROR] Spellcheck failed. Fix typos or add words to .cspell.json. 1>&2
        exit /b 1
    )
    exit /b 0
)
where npx >nul 2>&1
if not errorlevel 1 if not "%LIBSCRIPT_OFFLINE%"=="1" (
    echo Running spellcheck...
    call npx --yes --quiet cspell lint --no-progress --no-summary --no-must-find-files --file-list stdin < "!_CSW_LIST!"
    set "_CSW_RC=!ERRORLEVEL!"
    if not "!_CSW_RC!"=="0" (
        echo [ERROR] Spellcheck failed. Fix typos or add words to .cspell.json. 1>&2
        exit /b 1
    )
)
exit /b 0

REM ## split_list_shards
REM Partitions %~1 round-robin into %~2<1..%~3>.TXT via single-pass gawk or pure Batch fallback.
:split_list_shards
set "_SLS_IN=%~1"
set "_SLS_PFX=%~2"
set "_SLS_ARG=%~3"
if "!_SLS_ARG!"=="" set "_SLS_ARG=1"
set /a "_SLS_N=_SLS_ARG" 2>nul
REM wincheck disable=CMD2003
if !_SLS_N! lss 1 set "_SLS_N=1"
set "_SLS_DONE=0"
where gawk >nul 2>&1
if not errorlevel 1 (
    set "_SLS_AWK_F=!_PC_WORK!\sls_!RANDOM!_!RANDOM!.awk"
    set "_SLS_AWK_PFX=!_SLS_PFX:\=/!"
    set "_SLS_AWK_IN=!_SLS_IN:\=/!"
    >"!_SLS_AWK_F!" echo BEGIN { if ^(n ^< 1^) n = 1 }
    >>"!_SLS_AWK_F!" echo NF { c++; m = ^(^ ^(c - 1^) %%%% n^) + 1; f = pfx m ".TXT"; print $0 ^>^> f; close^(f^) }
    >>"!_SLS_AWK_F!" echo END { print c + 0 }
    for /f "usebackq tokens=1" %%C in (`gawk -v "n=!_SLS_N!" -v "pfx=!_SLS_AWK_PFX!" -f "!_SLS_AWK_F!" "!_SLS_AWK_IN!" 2^>nul`) do (
        set "_SLS_DONE=1"
    )
    del /f /q "!_SLS_AWK_F!" >nul 2>&1
)
if "!_SLS_DONE!"=="0" (
    set /a "_SLS_MOD=0"
    for /f "usebackq delims=" %%X in ("!_SLS_IN!") do (
        if not "%%X"=="" (
            set /a "_SLS_MOD+=1"
            REM wincheck disable=CMD2003
            if !_SLS_MOD! gtr !_SLS_N! set "_SLS_MOD=1"
            >>"!_SLS_PFX!!_SLS_MOD!.TXT" echo.%%X
        )
    )
)
exit /b 0

REM ## sc_worker_entry
REM Runs shellcheck in pure Batch batches of 100 across shard file %~2.
:sc_worker_entry
set "_SCW_SHARD=%~2"
if "!_SCW_SHARD!"=="" exit /b 0
if not exist "!_SCW_SHARD!" exit /b 0
if "!HOOK_REPO_ROOT!"=="" (
    set "HOOK_REPO_ROOT=%CD%"
    if not exist "!HOOK_REPO_ROOT!\.git" if exist "!LIBSCRIPT_ROOT_DIR!\.git" set "HOOK_REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
    for /f "delims=" %%R in ('git rev-parse --show-toplevel 2^>nul') do (
        if exist "%%~fR" set "HOOK_REPO_ROOT=%%~fR"
    )
)
cd /d "!HOOK_REPO_ROOT!" 2>nul
call :load_shellcheck_env
if not defined SHELLCHECK_OPT_ARGS (
    set "SHELLCHECK_OPT_ARGS="
    shellcheck --list-optional <nul 2>nul | findstr /C:"useless-use-of-cat" >nul 2>&1
    if not errorlevel 1 set "SHELLCHECK_OPT_ARGS=-o useless-use-of-cat"
)
set "_SCW_B="
set /a "_SCW_N=0"
set "_SCW_FAIL=0"
for /f "usebackq delims=" %%F in ("!_SCW_SHARD!") do (
    set "_SCW_B=!_SCW_B! "%%F""
    set /a "_SCW_N+=1"
    if "!_SCW_N!"=="100" (
        shellcheck -s sh !SHELLCHECK_OPT_ARGS! !_SCW_B! <nul
        if errorlevel 1 set "_SCW_FAIL=1"
        set "_SCW_B="
        set /a "_SCW_N=0"
    )
)
if not "!_SCW_N!"=="0" (
    shellcheck -s sh !SHELLCHECK_OPT_ARGS! !_SCW_B! <nul
    if errorlevel 1 set "_SCW_FAIL=1"
)
if "!_SCW_FAIL!"=="1" exit /b 1
exit /b 0

REM ## wc_worker_entry
REM Runs wincheck in pure Batch batches of 110 across shard file %~2.
:wc_worker_entry
set "_WCW_SHARD=%~2"
if "!_WCW_SHARD!"=="" exit /b 0
if not exist "!_WCW_SHARD!" exit /b 0
if "!HOOK_REPO_ROOT!"=="" (
    set "HOOK_REPO_ROOT=%CD%"
    if not exist "!HOOK_REPO_ROOT!\.git" if exist "!LIBSCRIPT_ROOT_DIR!\.git" set "HOOK_REPO_ROOT=!LIBSCRIPT_ROOT_DIR!"
    for /f "delims=" %%R in ('git rev-parse --show-toplevel 2^>nul') do (
        if exist "%%~fR" set "HOOK_REPO_ROOT=%%~fR"
    )
)
cd /d "!HOOK_REPO_ROOT!" 2>nul
call :load_wincheck_env
set "_WCW_SEV=%LIBSCRIPT_WINCHECK_SEVERITY%"
if "!_WCW_SEV!"=="" set "_WCW_SEV=style"
set "_WCW_DIA=%LIBSCRIPT_WINCHECK_DIALECT%"
if "!_WCW_DIA!"=="" set "_WCW_DIA=cmd"
set "_WCW_EXCL=%LIBSCRIPT_WINCHECK_EXCLUDE%"
set "_WCW_ARGS=--severity !_WCW_SEV! --dialect !_WCW_DIA!"
if not "!_WCW_EXCL!"=="" set "_WCW_ARGS=!_WCW_ARGS! --exclude "!_WCW_EXCL!""
set "_WCW_B="
set /a "_WCW_N=0"
set "_WCW_FAIL=0"
for /f "usebackq delims=" %%F in ("!_WCW_SHARD!") do (
    set "_WCW_B=!_WCW_B! "%%F""
    set /a "_WCW_N+=1"
    if "!_WCW_N!"=="110" (
        wincheck !_WCW_ARGS! !_WCW_B! <nul
        if errorlevel 1 set "_WCW_FAIL=1"
        set "_WCW_B="
        set /a "_WCW_N=0"
    )
)
if not "!_WCW_N!"=="0" (
    wincheck !_WCW_ARGS! !_WCW_B! <nul
    if errorlevel 1 set "_WCW_FAIL=1"
)
if "!_WCW_FAIL!"=="1" exit /b 1
exit /b 0

REM ## append_path_if_missing
REM Appends directory %~1 to PATH when not already present without delayed variables in a pipe.
:append_path_if_missing
if "%~1"=="" exit /b 0
echo ";%PATH%;" | findstr /I /C:";%~1;" >nul 2>&1
if errorlevel 1 set "PATH=%PATH%;%~1"
exit /b 0

REM ## _pc_exit_ok
REM Closes local environment scope and exits cleanly with status 0.
:_pc_exit_ok
endlocal
exit /b 0
