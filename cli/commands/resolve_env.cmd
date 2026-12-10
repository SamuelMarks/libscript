@echo off
:: # resolve_env.cmd
::
:: ## Overview
:: Resolves workspace-pinned tool versions by ascending from a directory for `.libscript-version`
:: (multi-tool `pkg=ver` or single-version) and `libscript.json`, emitting or writing a deterministic
:: Batch/PowerShell/POSIX/JSON environment activation script without `eval`.
::
:: ## Usage
:: resolve_env.cmd [--dir=<path>] [--format=cmd|ps1|sh|json] [--write=<file>]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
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

set "RESOLVE_DIR=%CD%"
set "RESOLVE_FMT=cmd"
set "RESOLVE_WRITE="
goto :parse_args

:: ## parse_args
:: Parses CLI flags for resolve_env.cmd.
:parse_args
if "%~1"=="" goto :args_done
set "_arg=%~1"
if /i "!_arg!"=="--help" goto :show_help
if /i "!_arg!"=="-h" goto :show_help
if /i "!_arg:~0,6!"=="--dir=" ( set "RESOLVE_DIR=!_arg:~6!" & shift & goto :parse_args )
if /i "!_arg!"=="--dir" ( set "RESOLVE_DIR=%~2" & shift & shift & goto :parse_args )
if /i "!_arg:~0,9!"=="--format=" ( set "RESOLVE_FMT=!_arg:~9!" & shift & goto :parse_args )
if /i "!_arg!"=="--format" ( set "RESOLVE_FMT=%~2" & shift & shift & goto :parse_args )
if /i "!_arg:~0,8!"=="--write=" ( set "RESOLVE_WRITE=!_arg:~8!" & shift & goto :parse_args )
if /i "!_arg!"=="--write" ( set "RESOLVE_WRITE=%~2" & shift & shift & goto :parse_args )
shift
goto :parse_args

:: ## show_help
:: Prints usage help for resolve_env.cmd.
:show_help
echo Usage: libscript.cmd resolve-env [--dir=^<path^>] [--format=cmd^|ps1^|sh^|fish^|json] [--write=^<file^>]
exit /b 0

:: ## args_done
:: Executes upward workspace pin resolution and emits activation statements.
:args_done
if "%LIBSCRIPT_HOME%"=="" (
    set "_RES_HOME=%USERPROFILE%\.libscript"
) else (
    set "_RES_HOME=%LIBSCRIPT_HOME%"
)
if "!RESOLVE_DIR:~-1!"=="\" set "RESOLVE_DIR=!RESOLVE_DIR:~0,-1!"
if /i "!RESOLVE_FMT!"=="powershell" set "RESOLVE_FMT=ps1"

set "_TMP_OUT=%TEMP%\libscript_resolve_env_%RANDOM%.tmp"
type nul > "!_TMP_OUT!"
if /i "!RESOLVE_FMT!"=="cmd" (
    echo @echo off>> "!_TMP_OUT!"
    call :emit_dedup_path "!_RES_HOME!\bin"
) else if /i "!RESOLVE_FMT!"=="ps1" (
    call :emit_dedup_path "!_RES_HOME!\bin"
) else if /i "!RESOLVE_FMT!"=="fish" (
    call :emit_dedup_path "!_RES_HOME!/bin"
) else if /i not "!RESOLVE_FMT!"=="json" (
    call :emit_dedup_path "!_RES_HOME!/bin"
)

set "_JSON_ITEMS="
set "_CUR_DIR=!RESOLVE_DIR!"
set "_SEEN= "
goto :ascend_loop

:: ## ascend_loop
:: Ascends directory tree collecting .libscript-version and libscript.json key=value pins.
:ascend_loop
if exist "!_CUR_DIR!\.libscript-version" (
    for /f "usebackq tokens=1,* delims==:" %%A in ("!_CUR_DIR!\.libscript-version") do (
        set "_K=%%A"
        set "_V=%%B"
        if not "!_K:~0,1!"=="#" if not "!_V!"=="" (
            for /f "tokens=* delims= " %%X in ("!_K!") do set "_K=%%X"
            for /f "tokens=* delims= " %%Y in ("!_V!") do set "_V=%%Y"
            echo.!_SEEN! | findstr /I /C:" !_K! " >nul 2>&1
            if errorlevel 1 (
                set "_SEEN=!_SEEN!!_K! "
                call :emit_pin "!_K!" "!_V!"
            )
        )
    )
)
if exist "!_CUR_DIR!\libscript.json" (
    where jq >nul 2>&1
    if not errorlevel 1 (
        for /f "usebackq tokens=1,* delims==" %%A in (`jq -r "((.deps // {}) + (.dependencies // {})) | to_entries[] | (.key | ascii_downcase) + \"=\" + (if (.value | type) == \"object\" then (.value.version // \"latest\") else (.value | tostring) end)" "!_CUR_DIR!\libscript.json" 2^>nul`) do (
            set "_JK=%%A"
            set "_JV=%%B"
            if not "!_JK!"=="" if not "!_JV!"=="" (
                echo.!_SEEN! | findstr /I /C:" !_JK! " >nul 2>&1
                if errorlevel 1 (
                    set "_SEEN=!_SEEN!!_JK! "
                    call :emit_pin "!_JK!" "!_JV!"
                )
            )
        )
    )
)
for %%P in ("!_CUR_DIR!") do set "_PAR=%%~dpP"
set "_NEXT=!_PAR:~0,-1!"
if "!_NEXT!"=="" goto :finish_emit
if /i "!_NEXT!"=="!_CUR_DIR!" goto :finish_emit
set "_CUR_DIR=!_NEXT!"
goto :ascend_loop

:: ## emit_dedup_path
:: Appends an idempotent deduplicated PATH prepend statement to _TMP_OUT for cmd, ps1, fish, or sh.
:emit_dedup_path
set "_EDP_BIN=%~1"
if "!_EDP_BIN!"=="" exit /b 0
if /i "!RESOLVE_FMT!"=="cmd" (
    echo echo ";%%PATH%%;" ^| findstr /i /c:";!_EDP_BIN!;" ^>nul ^|^| SET "PATH=!_EDP_BIN!;%%PATH%%">> "!_TMP_OUT!"
) else if /i "!RESOLVE_FMT!"=="ps1" (
    echo if ^(^(";" + $env:PATH + ";"^) -notlike "*;!_EDP_BIN!;*"^) { $env:PATH = "!_EDP_BIN!;" + $env:PATH }>> "!_TMP_OUT!"
) else if /i "!RESOLVE_FMT!"=="fish" (
    set "_EDP_FWD=!_EDP_BIN:\=/!"
    echo if not contains -- "!_EDP_FWD!" $PATH>> "!_TMP_OUT!"
    echo   set -gx PATH "!_EDP_FWD!" $PATH>> "!_TMP_OUT!"
    echo end>> "!_TMP_OUT!"
) else if /i not "!RESOLVE_FMT!"=="json" (
    set "_EDP_FWD=!_EDP_BIN:\=/!"
    echo case ":${PATH:-}:" in>> "!_TMP_OUT!"
    echo   *":!_EDP_FWD!:"*^) ;;>> "!_TMP_OUT!"
    echo   *^) export PATH="!_EDP_FWD!${PATH:+:${PATH}}" ;;>> "!_TMP_OUT!"
    echo esac>> "!_TMP_OUT!"
)
exit /b 0

:: ## emit_pin
:: Appends a single component version pin statement to the temporary output buffer.
:emit_pin
set "_PK=%~1"
set "_PV=%~2"
set "_UP=!_PK:-=_!"
for %%A in ("a=A" "b=B" "c=C" "d=D" "e=E" "f=F" "g=G" "h=H" "i=I" "j=J" "k=K" "l=L" "m=M" "n=N" "o=O" "p=P" "q=Q" "r=R" "s=S" "t=T" "u=U" "v=V" "w=W" "x=X" "y=Y" "z=Z") do set "_UP=!_UP:%%~A!"
set "_PKG_DIR=!_RES_HOME!\!_PK!\!_PV!"
if not exist "!_PKG_DIR!\bin" if exist "!_RES_HOME!\!_PK!\v!_PV!\bin" set "_PKG_DIR=!_RES_HOME!\!_PK!\v!_PV!"
if /i "!RESOLVE_FMT!"=="json" (
    set _J_PAIR=""
    set "_J_DQ=!_J_PAIR:~0,1!"
    set "_J_BIN=!_PKG_DIR!\bin"
    set "_J_BIN_ESC=!_J_BIN:\=\\!"
    set "_J_ENTRY=!_J_DQ!!_PK!!_J_DQ!:{!_J_DQ!version!_J_DQ!:!_J_DQ!!_PV!!_J_DQ!,!_J_DQ!bin!_J_DQ!:!_J_DQ!!_J_BIN_ESC!!_J_DQ!}"
    if "!_JSON_ITEMS!"=="" (
        set "_JSON_ITEMS=!_J_ENTRY!"
    ) else (
        set "_JSON_ITEMS=!_JSON_ITEMS!,!_J_ENTRY!"
    )
    exit /b 0
)
if /i "!RESOLVE_FMT!"=="cmd" (
    echo SET "!_UP!_VERSION=!_PV!">> "!_TMP_OUT!"
    call :emit_dedup_path "!_PKG_DIR!"
    call :emit_dedup_path "!_PKG_DIR!\bin"
) else if /i "!RESOLVE_FMT!"=="ps1" (
    echo $env:!_UP!_VERSION = "!_PV!">> "!_TMP_OUT!"
    call :emit_dedup_path "!_PKG_DIR!"
    call :emit_dedup_path "!_PKG_DIR!\bin"
) else if /i "!RESOLVE_FMT!"=="fish" (
    echo set -gx !_UP!_VERSION "!_PV!">> "!_TMP_OUT!"
    call :emit_dedup_path "!_PKG_DIR!/bin"
) else (
    echo export !_UP!_VERSION="!_PV!">> "!_TMP_OUT!"
    call :emit_dedup_path "!_PKG_DIR!/bin"
)
exit /b 0

:: ## finish_emit
:: Finalizes JSON output if requested and writes or prints the resolved activation file.
:finish_emit
if /i "!RESOLVE_FMT!"=="json" (
    set _J_PAIR=""
    set "_J_DQ=!_J_PAIR:~0,1!"
    set "_J_HOME_ESC=!_RES_HOME:\=\\!"
    set "_J_ACT_BIN=!_RES_HOME!\bin"
    set "_J_ACT_ESC=!_J_ACT_BIN:\=\\!"
    echo {!_J_DQ!libscript_home!_J_DQ!:!_J_DQ!!_J_HOME_ESC!!_J_DQ!,!_J_DQ!active_bin!_J_DQ!:!_J_DQ!!_J_ACT_ESC!!_J_DQ!,!_J_DQ!pins!_J_DQ!:{!_JSON_ITEMS!}}>> "!_TMP_OUT!"
)

if not "!RESOLVE_WRITE!"=="" (
    for %%F in ("!RESOLVE_WRITE!") do if not exist "%%~dpF" mkdir "%%~dpF"
    move /y "!_TMP_OUT!" "!RESOLVE_WRITE!" >nul 2>&1
) else (
    type "!_TMP_OUT!"
    del /f /q "!_TMP_OUT!" >nul 2>&1
)
exit /b 0
